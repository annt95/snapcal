import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snapcal/core/killable_isolate.dart';
import 'package:snapcal/features/capture/domain/prepared_photo.dart';
import 'package:snapcal/features/estimate/domain/estimate_failure.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/presentation/estimate_providers.dart';
import 'package:snapcal/features/pro/presentation/pro_controller.dart';

sealed class EstimateState {
  const EstimateState();
}

class EstimateLoading extends EstimateState {
  const EstimateLoading();
}

class EstimateReady extends EstimateState {
  const EstimateReady(this.estimate);
  final MealEstimate estimate;
}

class EstimateFailed extends EstimateState {
  const EstimateFailed(this.kind);
  final EstimateFailureKind kind;
}

String _newScanId() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

/// Runs one photo through the estimator and is the only caller of
/// `ScanCounterController.tryConsume`. A free scan is reserved before the call
/// and given back on any failure or cancel, so only successful scans count.
class EstimateController
    extends AutoDisposeFamilyNotifier<EstimateState, PreparedPhoto> {
  /// One id per controller, so retries of the same photo never count twice.
  final String _scanId = _newScanId();
  late ScanCounterController _counter;
  CancelToken? _token;
  bool _running = false;
  bool _reserved = false;
  bool _disposed = false;

  @override
  EstimateState build(PreparedPhoto arg) {
    _counter = ref.read(scanCounterProvider.notifier);
    ref.onDispose(() {
      _disposed = true;
      _token?.cancel();
      _releaseReservation();
    });
    return const EstimateLoading();
  }

  void _releaseReservation() {
    if (!_reserved) return;
    _reserved = false;
    _counter.release(_scanId);
  }

  /// Starts (or retries) the estimate. Ignored while one is already running.
  Future<void> run({required String locale}) async {
    if (_running || _disposed || state is EstimateReady) return;
    _running = true;
    state = const EstimateLoading();
    // Check and reserve in one synchronous block: Dart cannot interleave a
    // second scan between them, so two scans at 1 left cannot both pass.
    if (!_counter.canScan(_scanId)) {
      _running = false;
      state = const EstimateFailed(EstimateFailureKind.quota);
      return;
    }
    _counter.tryConsume(_scanId);
    _reserved = true;
    final token = _token = CancelToken();
    try {
      final estimate = await ref
          .read(mealEstimatorProvider)
          .estimate(arg, locale: locale, cancel: token);
      // Counted from here on, even if the screen is already gone: the call
      // succeeded, so the reservation must not be given back on dispose.
      _reserved = false;
      if (_disposed) return;
      try {
        await _counter.whenPersisted();
      } catch (_) {
        // The scan is counted in memory; showing the estimate beats a false
        // "server" error for a scan that was already used.
      }
      if (_disposed) return;
      state = EstimateReady(estimate);
    } on EstimateFailure catch (e) {
      _releaseReservation();
      if (!_disposed) state = EstimateFailed(e.kind);
    } on CancelledException {
      _releaseReservation();
    } catch (_) {
      _releaseReservation();
      if (!_disposed) state = const EstimateFailed(EstimateFailureKind.server);
    } finally {
      _running = false;
    }
  }

  /// Stops the call in flight; the screen leaves right after.
  void cancel() => _token?.cancel();
}

final estimateControllerProvider = NotifierProvider.autoDispose
    .family<EstimateController, EstimateState, PreparedPhoto>(
      EstimateController.new,
    );
