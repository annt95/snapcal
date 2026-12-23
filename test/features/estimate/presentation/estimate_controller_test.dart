import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/features/capture/domain/prepared_photo.dart';
import 'package:snapcal/core/killable_isolate.dart';
import 'package:snapcal/features/estimate/domain/estimate_failure.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/presentation/estimate_controller.dart';
import 'package:snapcal/features/estimate/presentation/estimate_providers.dart';
import 'package:snapcal/features/pro/domain/entitlement.dart';
import 'package:snapcal/features/pro/domain/free_limits.dart';
import 'package:snapcal/features/pro/presentation/pro_controller.dart';
import 'package:snapcal/features/pro/data/revenuecat_service.dart';

import '../../../helpers/fakes.dart';

final _now = DateTime(2026, 12, 20, 9);

PreparedPhoto newPhoto() => PreparedPhoto(jpeg: kTinyJpeg, width: 1, height: 1);

Future<ProviderContainer> makeContainer(
  ScriptedMealEstimator estimator, {
  int used = 0,
  bool isPro = false,
  List<Override> extraOverrides = const [],
}) async {
  final prefs = isPro
      ? await proPrefs({
          kScanCounterKey: ScanCounter(
            date: localDateKey(_now),
            count: used,
          ).toJsonString(),
        })
      : await freshPrefs({
          kScanCounterKey: ScanCounter(
            date: localDateKey(_now),
            count: used,
          ).toJsonString(),
        });
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      revenueCatServiceProvider.overrideWithValue(FakeRevenueCatService()),
      clockProvider.overrideWithValue(() => _now),
      mealEstimatorProvider.overrideWithValue(estimator),
      ...extraOverrides,
    ],
  );
  addTearDown(container.dispose);
  return container;
}

/// Keeps the auto-dispose controller for [photo] alive and returns it.
EstimateController controllerFor(ProviderContainer c, PreparedPhoto photo) {
  final provider = estimateControllerProvider(photo);
  c.listen(provider, (_, _) {});
  return c.read(provider.notifier);
}

int usedScans(ProviderContainer c) => c.read(scanCounterProvider).count;

void main() {
  test('success consumes exactly one scan', () async {
    final c = await makeContainer(ScriptedMealEstimator());
    final photo = newPhoto();
    final ctrl = controllerFor(c, photo);
    await ctrl.run(locale: 'en');
    expect(c.read(estimateControllerProvider(photo)), isA<EstimateReady>());
    expect(usedScans(c), 1);
    // The count is on disk before the result shows.
    expect(
      ScanCounter.tryFromJsonString(
        c.read(appPrefsProvider).scanCounterJson,
      )?.count,
      1,
    );
  });

  for (final kind in EstimateFailureKind.values) {
    test('failure $kind consumes no scan', () async {
      final estimator = ScriptedMealEstimator(failure: kind);
      final c = await makeContainer(estimator);
      final photo = newPhoto();
      await controllerFor(c, photo).run(locale: 'en');
      final state = c.read(estimateControllerProvider(photo));
      expect(state, isA<EstimateFailed>());
      expect((state as EstimateFailed).kind, kind);
      expect(usedScans(c), 0);
    });
  }

  test('retry after a failure, then success, consumes one', () async {
    final estimator = ScriptedMealEstimator(
      failure: EstimateFailureKind.network,
    );
    final c = await makeContainer(estimator);
    final photo = newPhoto();
    final ctrl = controllerFor(c, photo);
    await ctrl.run(locale: 'en');
    expect(usedScans(c), 0);
    estimator.failure = null;
    await ctrl.run(locale: 'en');
    expect(c.read(estimateControllerProvider(photo)), isA<EstimateReady>());
    expect(usedScans(c), 1);
    expect(estimator.photos, hasLength(2));
  });

  test('an unexpected error is a server failure and costs nothing', () async {
    final c = await makeContainer(_ThrowingEstimator());
    final photo = newPhoto();
    await controllerFor(c, photo).run(locale: 'en');
    final state = c.read(estimateControllerProvider(photo));
    expect((state as EstimateFailed).kind, EstimateFailureKind.server);
    expect(usedScans(c), 0);
  });

  test('Pro consumes none', () async {
    final c = await makeContainer(ScriptedMealEstimator(), isPro: true);
    final photo = newPhoto();
    await controllerFor(c, photo).run(locale: 'en');
    expect(c.read(estimateControllerProvider(photo)), isA<EstimateReady>());
    expect(usedScans(c), 0);
  });

  for (final (isPro, reason) in [
    (false, QuotaReason.freeRefused),
    (true, QuotaReason.proFairUse),
  ]) {
    test('server quota, isPro $isPro: $reason, no scan consumed', () async {
      final estimator = ScriptedMealEstimator(
        failure: EstimateFailureKind.quota,
      );
      // One of two free scans already used: the server refuses the last one.
      final c = await makeContainer(estimator, used: 1, isPro: isPro);
      final photo = newPhoto();
      await controllerFor(c, photo).run(locale: 'en');
      final state = c.read(estimateControllerProvider(photo)) as EstimateFailed;
      expect(state.quota, reason);
      expect(usedScans(c), 1);
    });
  }

  test('3 used before the limit became 2: blocked, count kept', () async {
    final estimator = ScriptedMealEstimator();
    final c = await makeContainer(estimator, used: 3);
    final photo = newPhoto();
    await controllerFor(c, photo).run(locale: 'en');
    final state = c.read(estimateControllerProvider(photo)) as EstimateFailed;
    expect(state.quota, QuotaReason.freeDayUsed);
    expect(estimator.photos, isEmpty);
    expect(usedScans(c), 3);
    expect(c.read(scanCounterProvider.notifier).remainingToday(), 0);
  });

  for (final (startsPro, reason) in [
    (false, QuotaReason.proFairUse),
    (true, QuotaReason.freeRefused),
  ]) {
    test('Pro flips from $startsPro mid-scan, then 429: $reason', () async {
      final estimator = ScriptedMealEstimator(
        failure: EstimateFailureKind.quota,
        gate: Completer<void>(),
      );
      final c = await makeContainer(estimator, isPro: startsPro);
      final photo = newPhoto();
      final run = controllerFor(c, photo).run(locale: 'en');
      await c
          .read(proProvider.notifier)
          .applyStatus(
            ProStatus(
              isPro: !startsPro,
              checkedAt: _now.toUtc().add(const Duration(hours: 1)),
            ),
          );
      expect(c.read(proProvider).isPro, !startsPro);
      estimator.gate!.complete();
      await run;
      final state = c.read(estimateControllerProvider(photo)) as EstimateFailed;
      expect(state.quota, reason);
      expect(usedScans(c), 0);
    });
  }

  test('buying Pro after a refusal keeps the label, retry works', () async {
    final estimator = ScriptedMealEstimator(failure: EstimateFailureKind.quota);
    final c = await makeContainer(estimator, used: 1);
    final photo = newPhoto();
    final ctrl = controllerFor(c, photo);
    await ctrl.run(locale: 'en');
    await c
        .read(proProvider.notifier)
        .applyStatus(ProStatus(isPro: true, checkedAt: _now.toUtc()));
    final state = c.read(estimateControllerProvider(photo));
    expect((state as EstimateFailed).quota, QuotaReason.freeRefused);
    estimator.failure = null;
    await ctrl.run(locale: 'en');
    final after = c.read(estimateControllerProvider(photo));
    expect(after, isA<EstimateReady>());
    expect(usedScans(c), 1);
  });

  test('no scans left: quota, estimator not called', () async {
    final estimator = ScriptedMealEstimator();
    final c = await makeContainer(estimator, used: kFreeScansPerDay);
    final photo = newPhoto();
    await controllerFor(c, photo).run(locale: 'en');
    final state = c.read(estimateControllerProvider(photo));
    expect((state as EstimateFailed).kind, EstimateFailureKind.quota);
    expect(state.quota, QuotaReason.freeDayUsed);
    expect(estimator.photos, isEmpty);
    expect(usedScans(c), kFreeScansPerDay);
  });

  test('two concurrent scans at 1 left: the second is stopped', () async {
    final gate = Completer<void>();
    final estimator = ScriptedMealEstimator(gate: gate);
    final c = await makeContainer(estimator, used: kFreeScansPerDay - 1);
    final first = newPhoto();
    final second = newPhoto();
    final a = controllerFor(c, first);
    final b = controllerFor(c, second);
    final runA = a.run(locale: 'en');
    final runB = b.run(locale: 'en');
    // The first holds the last scan while it is still in flight.
    expect(usedScans(c), kFreeScansPerDay);
    expect(
      (c.read(estimateControllerProvider(second)) as EstimateFailed).kind,
      EstimateFailureKind.quota,
    );
    gate.complete();
    await Future.wait([runA, runB]);
    expect(estimator.photos, hasLength(1));
    expect(c.read(estimateControllerProvider(first)), isA<EstimateReady>());
    expect(usedScans(c), kFreeScansPerDay);
  });

  test(
    'a scan in flight holds its reservation; failure gives it back',
    () async {
      final gate = Completer<void>();
      final estimator = ScriptedMealEstimator(
        gate: gate,
        failure: EstimateFailureKind.timeout,
      );
      final c = await makeContainer(estimator);
      final ctrl = controllerFor(c, newPhoto());
      final run = ctrl.run(locale: 'en');
      expect(usedScans(c), 1);
      gate.complete();
      await run;
      expect(usedScans(c), 0);
    },
  );

  test('disposing mid-call cancels it and gives the scan back', () async {
    final gate = Completer<void>();
    final estimator = ScriptedMealEstimator(gate: gate);
    final c = await makeContainer(estimator);
    final photo = newPhoto();
    final provider = estimateControllerProvider(photo);
    final sub = c.listen(provider, (_, _) {});
    final run = c.read(provider.notifier).run(locale: 'en');
    expect(usedScans(c), 1);
    sub.close();
    await Future<void>.delayed(Duration.zero);
    expect(usedScans(c), 0);
    gate.complete();
    await run;
    expect(usedScans(c), 0);
  });

  test('disposed right after the estimator completes: still counted', () async {
    final gate = Completer<void>();
    final estimator = ScriptedMealEstimator(gate: gate);
    final c = await makeContainer(estimator);
    final photo = newPhoto();
    final provider = estimateControllerProvider(photo);
    final sub = c.listen(provider, (_, _) {});
    final run = c.read(provider.notifier).run(locale: 'en');
    gate.complete();
    // Let the estimator return and the controller reach the persist wait,
    // then drop the screen before the state is set.
    await Future<void>.delayed(Duration.zero);
    sub.close();
    await run;
    expect(usedScans(c), 1);
  });

  test(
    'a failing persist still shows the estimate and keeps the count',
    () async {
      final c = await makeContainer(
        ScriptedMealEstimator(),
        extraOverrides: [
          scanCounterProvider.overrideWith(_PersistFailsCounter.new),
        ],
      );
      final photo = newPhoto();
      await controllerFor(c, photo).run(locale: 'en');
      expect(c.read(estimateControllerProvider(photo)), isA<EstimateReady>());
      expect(usedScans(c), 1);
    },
  );

  test('run is ignored once the estimate is ready', () async {
    final estimator = ScriptedMealEstimator();
    final c = await makeContainer(estimator);
    final photo = newPhoto();
    final ctrl = controllerFor(c, photo);
    await ctrl.run(locale: 'en');
    await ctrl.run(locale: 'en');
    expect(c.read(estimateControllerProvider(photo)), isA<EstimateReady>());
    expect(estimator.photos, hasLength(1));
    expect(usedScans(c), 1);
  });
}

class _ThrowingEstimator extends ScriptedMealEstimator {
  @override
  Future<MealEstimate> estimate(
    PreparedPhoto photo, {
    required String locale,
    CancelToken? cancel,
  }) async => throw StateError('boom');
}

class _PersistFailsCounter extends ScanCounterController {
  @override
  Future<void> whenPersisted() => Future<void>.error(StateError('disk full'));
}
