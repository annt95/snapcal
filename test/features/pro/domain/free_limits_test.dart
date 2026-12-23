import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/features/pro/data/revenuecat_service.dart';
import 'package:snapcal/features/pro/domain/entitlement.dart';
import 'package:snapcal/features/pro/domain/free_limits.dart';
import 'package:snapcal/features/pro/presentation/pro_controller.dart';

import '../../../helpers/fakes.dart';

void main() {
  group('isAllowed (FR-LIM-01)', () {
    test('denies every ProFeature for free users and allows all for Pro', () {
      for (final feature in ProFeature.values) {
        expect(isAllowed(feature, isPro: false), isFalse, reason: '$feature');
        expect(isAllowed(feature, isPro: true), isTrue, reason: '$feature');
      }
    });

    test('the free tier is 2 AI scans a day, Pro fair use 8 and 150', () {
      expect(kFreeScansPerDay, 2);
      expect(kProScansPerDay, 8);
      expect(kProScansPerMonth, 150);
    });

    test('a count of 3 saved under the old limit stays spent', () {
      final now = DateTime(2026, 12, 23, 9);
      const stored = ScanCounter(date: '2026-12-23', count: 3);
      for (final at in [now, now.subtract(const Duration(days: 1))]) {
        expect(stored.remaining(at), 0, reason: '$at');
        expect(stored.canScan(at, isPro: false), isFalse, reason: '$at');
      }
      expect(stored.canScan(now, isPro: false, alreadyCounted: true), isTrue);
      expect(stored.remaining(now.add(const Duration(days: 1))), 2);
    });
  });

  group('ScanCounter domain math (FR-LIM-03)', () {
    final day1 = DateTime(2026, 11, 28, 10, 0);
    final day2 = DateTime(2026, 11, 29, 0, 1);
    final yesterday = DateTime(2026, 11, 27, 23, 59);

    test('resets on next day and keeps count on a short clock rollback', () {
      final full = ScanCounter(
        date: localDateKey(day1),
        count: kFreeScansPerDay,
      );
      expect(full.canScan(day1, isPro: false), isFalse);
      expect(full.remaining(day1), 0);

      // Midnight rollover -> reset, remembering previousCount.
      final rolled = full.normalised(day2);
      expect(rolled.count, 0);
      expect(rolled.previousCount, kFreeScansPerDay);
      expect(full.canScan(day2, isPro: false), isTrue);
      expect(full.remaining(day2), kFreeScansPerDay);

      // Clock moved backwards by 1 day -> keeps high-water date and count.
      final back = full.normalised(yesterday);
      expect(back.date, localDateKey(day1));
      expect(back.count, kFreeScansPerDay);
      expect(full.canScan(yesterday, isPro: false), isFalse);
    });

    test('canScan honours Pro, alreadyCounted and the limit param', () {
      final now = DateTime(2026, 11, 28, 10, 0);
      final one = ScanCounter(date: localDateKey(now), count: 1);
      expect(one.canScan(now, isPro: false), isTrue);
      expect(one.canScan(now, isPro: false, limit: 1), isFalse);
      expect(
        one.canScan(now, isPro: false, alreadyCounted: true, limit: 1),
        isTrue,
      );
      expect(one.canScan(now, isPro: true, limit: 1), isTrue);
      expect(one.remaining(now), kFreeScansPerDay - 1);
      expect(one.remaining(now, limit: 1), 0);
    });

    test('JSON round-trip and malformed input', () {
      const c = ScanCounter(date: '2026-11-28', count: 2);
      expect(ScanCounter.tryFromJsonString(c.toJsonString()), c);
      expect(ScanCounter.tryFromJsonString('bad'), isNull);
      expect(
        ScanCounter.tryFromJsonString('{"date":"2026-11-28","count":-1}'),
        isNull,
      );
    });
  });

  group('ScanCounterController (FR-LIM-02..04)', () {
    test('counts each scan id once, then blocks the next new one', () async {
      var now = DateTime(2026, 11, 28, 9, 0);
      final prefs = await freshPrefs();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          revenueCatServiceProvider.overrideWithValue(FakeRevenueCatService()),
          clockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(container.dispose);

      final ctrl = container.read(scanCounterProvider.notifier);
      expect(ctrl.remainingToday(), kFreeScansPerDay);

      expect(ctrl.canScan('s1'), isTrue);
      expect(ctrl.tryConsume('s1'), isTrue);
      // A retry of the same scan is not counted twice.
      expect(ctrl.tryConsume('s1'), isFalse);
      expect(ctrl.remainingToday(), kFreeScansPerDay - 1);

      for (var i = 2; i <= kFreeScansPerDay; i++) {
        expect(ctrl.tryConsume('s$i'), isTrue);
      }
      expect(ctrl.remainingToday(), 0);
      await ctrl.whenPersisted();
      expect(prefs.getString(kScanCounterKey), isNotNull);

      // The already-counted scan stays allowed; the next new one is blocked.
      expect(ctrl.canScan('s$kFreeScansPerDay'), isTrue);
      expect(ctrl.canScan('s${kFreeScansPerDay + 1}'), isFalse);

      // Next day resets cleanly.
      now = DateTime(2026, 11, 29, 8, 0);
      expect(ctrl.canScan('s${kFreeScansPerDay + 1}'), isTrue);
      expect(ctrl.remainingToday(), kFreeScansPerDay);
    });

    test('release gives back a failed scan, once', () async {
      final now = DateTime(2026, 11, 28, 9, 0);
      final prefs = await freshPrefs();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          revenueCatServiceProvider.overrideWithValue(FakeRevenueCatService()),
          clockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(container.dispose);

      final ctrl = container.read(scanCounterProvider.notifier);
      expect(ctrl.tryConsume('s1'), isTrue);
      ctrl.release('s1');
      expect(ctrl.remainingToday(), kFreeScansPerDay);
      ctrl.release('s1');
      expect(container.read(scanCounterProvider).count, 0);
    });

    test('Pro scans are never counted and never blocked', () async {
      final now = DateTime(2026, 11, 28, 9, 0);
      final proJson = ProStatus(
        isPro: true,
        checkedAt: now.toUtc(),
      ).toJsonString();
      final prefs = await freshPrefs({kProStatusKey: proJson});
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          revenueCatServiceProvider.overrideWithValue(FakeRevenueCatService()),
          clockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(container.dispose);

      final ctrl = container.read(scanCounterProvider.notifier);
      for (var i = 0; i < 10; i++) {
        expect(ctrl.canScan('s$i'), isTrue);
        expect(ctrl.tryConsume('s$i'), isFalse);
      }
      expect(container.read(scanCounterProvider).count, 0);
    });
  });
}
