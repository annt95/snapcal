import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/features/pro/data/revenuecat_service.dart';
import 'package:snapcal/features/pro/domain/entitlement.dart';
import 'package:snapcal/features/pro/domain/free_limits.dart';

/// Minimum interval after a completed refresh or a failed configure attempt
/// before resuming to foreground triggers another refresh (FPX-04c).
const kResumeRefreshThrottle = Duration(seconds: 60);

/// Injectable wall clock so entitlement grace periods and midnight resets are
/// deterministic in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

class ProState {
  const ProState({
    required this.isPro,
    this.status,
    this.managementUrl,
    this.refreshing = false,
  });

  final bool isPro;
  final ProStatus? status;
  final String? managementUrl;
  final bool refreshing;

  ProState copyWith({
    bool? isPro,
    ProStatus? status,
    String? managementUrl,
    bool? refreshing,
  }) => ProState(
    isPro: isPro ?? this.isPro,
    status: status ?? this.status,
    managementUrl: managementUrl ?? this.managementUrl,
    refreshing: refreshing ?? this.refreshing,
  );
}

/// Manages Pro entitlement with synchronous offline cache read at startup,
/// background online refresh, live CustomerInfo updates, and throttled refresh
/// on resume (FR-ENT-02, FPX-04c, FPX-04f).
class ProController extends Notifier<ProState> {
  bool _disposed = false;
  DateTime? _persistedSeenAt;
  int _generation = 0;
  bool _waitingForConfigure = false;
  Future<void>? _inFlightRefresh;
  DateTime? _lastRefreshAt;
  DateTime? _lastFailedConfigureAt;
  RevenueCatService? _subscribedService;
  void Function(StatusSnapshot)? _statusListener;
  AppLifecycleListener? _lifecycleListener;

  @override
  ProState build() {
    _disposed = false;
    _waitingForConfigure = false;
    _inFlightRefresh = null;
    _lastRefreshAt = null;
    _lastFailedConfigureAt = null;
    _subscribedService = null;
    _statusListener = null;
    _lifecycleListener = null;
    final generation = ++_generation;
    _lifecycleListener = _createLifecycleListener(generation);
    ref.onDispose(() {
      _disposed = true;
      _generation++;
      _inFlightRefresh = null;
      _lifecycleListener?.dispose();
      _lifecycleListener = null;
      final service = _subscribedService;
      final listener = _statusListener;
      _subscribedService = null;
      _statusListener = null;
      if (service != null && listener != null) {
        service.removeStatusListener(listener);
      }
    });
    final prefs = ref.watch(appPrefsProvider);
    final now = ref.read(clockProvider)();
    final cached = ProStatus.tryFromJsonString(prefs.proStatusJson);
    _persistedSeenAt = cached?.seenAt.toUtc();
    final isPro = isProOffline(cached, now);
    var status = cached;
    if (cached != null) {
      final updated = _withAdvancedSeenAt(cached, now);
      status = updated;
      if (_shouldPersistSeenAt(updated.seenAt)) {
        _persistedSeenAt = updated.seenAt.toUtc();
        unawaited(
          prefs
              .setProStatusJson(updated.toJsonString())
              .catchError((Object _) {}),
        );
      }
    }

    // Background refresh never blocks startup (FR-ENT-02).
    Future.microtask(() {
      if (!_disposed && _generation == generation) {
        unawaited(refresh().catchError((Object _) {}));
      }
    });

    return ProState(isPro: isPro, status: status);
  }

  AppLifecycleListener? _createLifecycleListener(int generation) {
    try {
      // Use onStateChange rather than onResume so any transition into
      // AppLifecycleState.resumed (even if a platform or test skips inactive)
      // triggers a check.
      return AppLifecycleListener(
        onStateChange: (lifecycleState) {
          if (lifecycleState == AppLifecycleState.resumed) {
            _onResume(generation);
          }
        },
      );
    } on FlutterError {
      // Pure unit tests using ProviderContainer without a WidgetsBinding have
      // no app lifecycle to observe.
      return null;
    }
  }

  void _onResume(int generation) {
    if (_disposed || _generation != generation) return;
    if (_inFlightRefresh != null) return;
    final now = ref.read(clockProvider)();
    if (_isResumeThrottled(now)) return;
    unawaited(refresh().catchError((Object _) {}));
  }

  bool _isResumeThrottled(DateTime now) =>
      _withinThrottle(_lastRefreshAt, now) ||
      _withinThrottle(_lastFailedConfigureAt, now);

  bool _withinThrottle(DateTime? since, DateTime now) {
    if (since == null) return false;
    final elapsed = now.difference(since);
    return !elapsed.isNegative && elapsed < kResumeRefreshThrottle;
  }

  /// Refreshes entitlement from RevenueCat, after waiting for configure
  /// (FPX-04f). A snapshot counts as an online
  /// answer only when there is no cached status or its `checkedAt` (server
  /// `requestDate`) is strictly later than the cached `checkedAt`; it then
  /// commits directly with `seenAt = max(checkedAt, now)`. Any older or equal
  /// snapshot (an SDK cache replay while offline) or failed fetch falls back
  /// to the offline rule and advances `seenAt` (FPX-04l, FPX-04k).
  Future<void> refresh() {
    if (_disposed) return Future<void>.value();
    final existing = _inFlightRefresh;
    if (existing != null) return existing;
    final generation = _generation;
    late final Future<void> run;
    run = _runRefresh(generation).whenComplete(() {
      if (identical(_inFlightRefresh, run)) {
        _inFlightRefresh = null;
      }
    });
    _inFlightRefresh = run;
    return run;
  }

  Future<void> _runRefresh(int generation) async {
    final rc = ref.read(revenueCatServiceProvider);
    await rc.ensureConfigured();
    if (_disposed || _generation != generation) return;
    if (!rc.isConfigured) {
      if (rc.hasApiKey) {
        _lastFailedConfigureAt = ref.read(clockProvider)();
      }
      await _applyOfflineFallback(ref.read(clockProvider)());
      _refreshWhenConfigured(rc, generation);
      return;
    }
    _lastFailedConfigureAt = null;
    _waitingForConfigure = false;
    _subscribeIfConfigured(rc, generation);
    state = state.copyWith(refreshing: true);
    final snapshot = await rc.fetchStatus();
    if (_disposed || _generation != generation) return;
    final now = ref.read(clockProvider)();
    _lastRefreshAt = now;
    if (snapshot == null) {
      await _applyOfflineFallback(now);
      return;
    }
    await _applySnapshot(snapshot, now);
  }

  void _subscribeIfConfigured(RevenueCatService rc, int generation) {
    if (_disposed || _generation != generation || !rc.isConfigured) return;
    if (_subscribedService != null) return;
    void listener(StatusSnapshot snapshot) {
      if (_disposed || _generation != generation) return;
      unawaited(
        _applySnapshot(
          snapshot,
          ref.read(clockProvider)(),
        ).catchError((Object _) {}),
      );
    }

    _subscribedService = rc;
    _statusListener = listener;
    rc.addStatusListener(listener);
  }

  /// Runs one [refresh] if a timed-out or retried configure succeeds later
  /// (FPX-04f). Dispose-safe.
  void _refreshWhenConfigured(RevenueCatService rc, int generation) {
    if (_waitingForConfigure || !rc.hasApiKey) return;
    _waitingForConfigure = true;
    unawaited(
      rc.whenConfigured
          .then((_) {
            if (_disposed || _generation != generation) return;
            _waitingForConfigure = false;
            unawaited(refresh().catchError((Object _) {}));
          })
          .catchError((Object _) {}),
    );
  }

  /// Applies a verified status from a purchase or restore through the same
  /// strictly-newer rule as [refresh] and the CustomerInfo listener, while
  /// preserving the high-water [ProStatus.seenAt] so a store call never lowers
  /// it (FR-ENT-02, FPX-04k, FPX-04c).
  Future<void> applyStatus(ProStatus status, {String? managementUrl}) async {
    if (_disposed) return;
    final now = ref.read(clockProvider)();
    await _applySnapshot(
      StatusSnapshot(status: status, managementUrl: managementUrl),
      now,
      preserveSeenAt: true,
    );
  }

  /// Applies [snapshot] using the strictly-newer rule shared by [refresh], the
  /// CustomerInfo listener, and [applyStatus] (FR-ENT-02, FPX-04k, FPX-04c):
  /// commits only when there is no cached status or `checkedAt` is strictly
  /// later than the cached `checkedAt`; any older or equal snapshot falls back
  /// to the offline rule.
  Future<void> _applySnapshot(
    StatusSnapshot snapshot,
    DateTime now, {
    bool preserveSeenAt = false,
  }) async {
    final cached = state.status;
    final checkedUtc = snapshot.status.checkedAt.toUtc();
    final isNewer =
        cached == null || checkedUtc.isAfter(cached.checkedAt.toUtc());
    if (!isNewer) {
      await _applyOfflineFallback(now);
      return;
    }
    var seenAt = _maxUtc(checkedUtc, now);
    if (preserveSeenAt) {
      seenAt = _maxUtc(cached?.seenAt, seenAt);
    }
    final updated = snapshot.status.withSeenAt(seenAt);
    await _commit(updated, managementUrl: snapshot.managementUrl);
  }

  Future<void> _applyOfflineFallback(DateTime now) async {
    final current = state.status;
    final updated = current == null ? null : _withAdvancedSeenAt(current, now);
    state = state.copyWith(
      isPro: isProOffline(updated, now),
      status: updated,
      refreshing: false,
    );
    if (updated != null && _shouldPersistSeenAt(updated.seenAt)) {
      _persistedSeenAt = updated.seenAt.toUtc();
      await ref
          .read(appPrefsProvider)
          .setProStatusJson(updated.toJsonString())
          .catchError((Object _) {});
    }
  }

  Future<void> _commit(ProStatus status, {String? managementUrl}) async {
    state = ProState(
      isPro: status.isPro,
      status: status,
      managementUrl: managementUrl ?? state.managementUrl,
      refreshing: false,
    );
    _persistedSeenAt = status.seenAt.toUtc();
    await ref.read(appPrefsProvider).setProStatusJson(status.toJsonString());
  }

  DateTime _maxUtc(DateTime? a, DateTime b) {
    final bUtc = b.toUtc();
    if (a == null) return bUtc;
    final aUtc = a.toUtc();
    return aUtc.isAfter(bUtc) ? aUtc : bUtc;
  }

  ProStatus _withAdvancedSeenAt(ProStatus status, DateTime now) {
    final nowUtc = now.toUtc();
    final prevSeen = status.seenAt.toUtc();
    return nowUtc.isAfter(prevSeen) ? status.withSeenAt(nowUtc) : status;
  }

  bool _shouldPersistSeenAt(DateTime seenAt) {
    final persisted = _persistedSeenAt;
    return persisted == null ||
        seenAt.toUtc().difference(persisted) > kSeenAtPersistThreshold;
  }
}

final proProvider = NotifierProvider<ProController, ProState>(
  ProController.new,
);

/// Single authority for daily free-tier AI scan counting (FR-LIM-02..04).
/// Counts once per scan id: `EstimateController` reserves a scan before the
/// estimate call and releases it on failure, so only a successful estimate
/// stays counted. Never counts Pro scans,
/// and resets only when the local calendar date advances (clock rollbacks
/// keep the count, FR-LIM-03).
class ScanCounterController extends Notifier<ScanCounter> {
  final Set<String> _countedScanIds = {};
  bool _disposed = false;

  /// The latest counter write, so a caller that must not lose the increment to
  /// a process kill can wait for it.
  Future<void> _lastWrite = Future<void>.value();

  /// Free scans per local day.
  int get limit => kFreeScansPerDay;

  @override
  ScanCounter build() {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    final prefs = ref.watch(appPrefsProvider);
    final now = ref.read(clockProvider)();
    final stored = ScanCounter.tryFromJsonString(prefs.scanCounterJson);
    return (stored ?? ScanCounter.empty(now)).normalised(now);
  }

  ScanCounter _current() {
    final now = ref.read(clockProvider)();
    final norm = state.normalised(now);
    if (norm != state) {
      if (norm.date != state.date) {
        _countedScanIds.clear();
      }
      state = norm;
      _persist(norm);
    }
    return norm;
  }

  /// Writes [counter] without waiting. A failed write is swallowed here (the
  /// in-memory counter already holds it), so nobody has to await it to avoid
  /// an unhandled async error.
  void _persist(ScanCounter counter) {
    final prefs = ref.read(appPrefsProvider);
    final write = prefs.setScanCounterJson(counter.toJsonString());
    _lastWrite = write.catchError((Object _) {});
  }

  /// Whether scanning [scanId] is permitted right now (FR-LIM-04).
  bool canScan(String scanId) {
    if (_disposed) return false;
    final now = ref.read(clockProvider)();
    final isPro = ref.read(proProvider).isPro;
    return _current().canScan(
      now,
      isPro: isPro,
      alreadyCounted: _countedScanIds.contains(scanId),
      limit: limit,
    );
  }

  /// Free scans left today for display on Home (FR-LIM-03).
  int remainingToday() {
    if (_disposed) return 0;
    final now = ref.read(clockProvider)();
    return state.normalised(now).remaining(now, limit: limit);
  }

  /// Records a scan for [scanId]. Returns `true` if the counter was
  /// incremented, or `false` if Pro or already counted for [scanId].
  bool tryConsume(String scanId) {
    if (_disposed) return false;
    final isPro = ref.read(proProvider).isPro;
    if (isAllowed(ProFeature.unlimitedScans, isPro: isPro)) return false;
    final current = _current();
    if (_countedScanIds.contains(scanId)) return false;
    _countedScanIds.add(scanId);
    final next = current.incremented(ref.read(clockProvider)());
    state = next;
    _persist(next);
    return true;
  }

  /// Takes back a [tryConsume] of [scanId] whose scan then failed, so the
  /// failure does not cost the user a free scan. Does nothing for an id that
  /// was not counted today (a midnight rollover has already cleared it).
  void release(String scanId) {
    if (_disposed) return;
    final current = _current();
    if (!_countedScanIds.remove(scanId) || current.count <= 0) return;
    final next = ScanCounter(
      date: current.date,
      count: current.count - 1,
      previousCount: current.previousCount,
    );
    state = next;
    _persist(next);
  }

  /// Completes when the latest counter write has finished. A failed write is
  /// not an error here: the in-memory counter already holds the increment.
  Future<void> whenPersisted() => _lastWrite;
}

final scanCounterProvider =
    NotifierProvider<ScanCounterController, ScanCounter>(
      ScanCounterController.new,
    );
