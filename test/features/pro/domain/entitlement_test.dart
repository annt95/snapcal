import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/features/pro/data/revenuecat_service.dart';
import 'package:snapcal/features/pro/domain/entitlement.dart';
import 'package:snapcal/features/pro/presentation/pro_controller.dart';

import '../../../helpers/fakes.dart';

void main() {
  final base = DateTime.utc(2026, 11, 28, 12, 0, 0);

  group('isProOffline (FR-ENT-02)', () {
    test('no cache treats the user as free', () {
      expect(isProOffline(null, base), isFalse);
    });

    test('cached free status is free', () {
      final cached = ProStatus(isPro: false, checkedAt: base);
      expect(isProOffline(cached, base), isFalse);
    });

    test('lifetime Pro (expiresAt == null) stays Pro indefinitely offline', () {
      final cached = ProStatus(isPro: true, checkedAt: base);
      expect(
        isProOffline(cached, base.add(const Duration(days: 3650))),
        isTrue,
      );
    });

    test('subscription Pro honours the exact 72 h offline grace boundary', () {
      final expires = base.add(const Duration(days: 7));
      final cached = ProStatus(
        isPro: true,
        expiresAt: expires,
        checkedAt: base,
      );

      expect(isProOffline(cached, expires), isTrue);
      expect(
        isProOffline(
          cached,
          expires.add(const Duration(hours: 71, minutes: 59, seconds: 59)),
        ),
        isTrue,
      );
      expect(
        isProOffline(cached, expires.add(const Duration(hours: 72))),
        isFalse,
        reason: 'now < expiresAt + 72h is strict',
      );
      expect(
        isProOffline(
          cached,
          expires.add(const Duration(hours: 72, seconds: 1)),
        ),
        isFalse,
      );
    });

    test('JSON round-trip preserves fields and rejects malformed input', () {
      final original = ProStatus(
        isPro: true,
        expiresAt: base.add(const Duration(days: 30)),
        checkedAt: base,
        planId: 'snapcal_yearly',
        willRenew: true,
      );
      final restored = ProStatus.tryFromJsonString(original.toJsonString());
      expect(restored, original);

      expect(ProStatus.tryFromJsonString(null), isNull);
      expect(ProStatus.tryFromJsonString(''), isNull);
      expect(ProStatus.tryFromJsonString('not-json'), isNull);
      expect(ProStatus.tryFromJsonString('{}'), isNull);
      expect(ProStatus.tryFromJsonString('{"isPro":"yes"}'), isNull);
    });
  });

  group('ProController offline cache & online override', () {
    test('reads cached Pro synchronously before online refresh runs', () async {
      final cached = ProStatus(
        isPro: true,
        expiresAt: base.add(const Duration(days: 1)),
        checkedAt: base,
        planId: 'snapcal_yearly',
      );
      final prefs = await freshPrefs({kProStatusKey: cached.toJsonString()});
      final rc = FakeRevenueCatService(configured: true, statusSnapshot: null);
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          revenueCatServiceProvider.overrideWithValue(rc),
          clockProvider.overrideWithValue(() => base),
        ],
      );
      addTearDown(container.dispose);

      // Synchronous read at launch: immediately Pro.
      expect(container.read(proProvider).isPro, isTrue);

      // Offline refresh returns null -> cached Pro stays intact.
      await container.read(proProvider.notifier).refresh();
      expect(container.read(proProvider).isPro, isTrue);
    });

    test('online fetch always overrides cached entitlement', () async {
      final cached = ProStatus(
        isPro: true,
        expiresAt: base.add(const Duration(days: 1)),
        checkedAt: base,
      );
      final prefs = await freshPrefs({kProStatusKey: cached.toJsonString()});
      final rc = FakeRevenueCatService(
        configured: true,
        statusSnapshot: StatusSnapshot(
          status: ProStatus(
            isPro: false,
            checkedAt: base.add(const Duration(seconds: 1)),
          ),
        ),
      );
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          revenueCatServiceProvider.overrideWithValue(rc),
          clockProvider.overrideWithValue(() => base),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(proProvider).isPro, isTrue);
      await container.read(proProvider.notifier).refresh();
      expect(container.read(proProvider).isPro, isFalse);
      final saved = ProStatus.tryFromJsonString(prefs.getString(kProStatusKey));
      expect(saved?.isPro, isFalse);
    });

    test(
      'FPX-04f: startup refresh waits for ensureConfigured before fetching',
      () async {
        final gate = Completer<bool>();
        final prefs = await freshPrefs();
        final rc = FakeRevenueCatService(
          configureGate: gate,
          statusSnapshot: StatusSnapshot(
            status: ProStatus(isPro: true, checkedAt: base),
          ),
        );
        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            revenueCatServiceProvider.overrideWithValue(rc),
            clockProvider.overrideWithValue(() => base),
          ],
        );
        addTearDown(container.dispose);

        expect(container.read(proProvider).isPro, isFalse);
        await Future<void>.delayed(Duration.zero);
        expect(rc.ensureConfiguredCalls, 1);
        expect(rc.fetchCalls, 0);
        expect(container.read(proProvider).isPro, isFalse);

        gate.complete(true);
        await Future<void>.delayed(Duration.zero);
        expect(rc.fetchCalls, 1);
        expect(container.read(proProvider).isPro, isTrue);
      },
    );

    test('FPX-04f: startup refresh stops cleanly when configure fails or times '
        'out', () async {
      final gate = Completer<bool>();
      final cached = ProStatus(
        isPro: true,
        expiresAt: base.add(const Duration(days: 1)),
        checkedAt: base,
      );
      final prefs = await freshPrefs({kProStatusKey: cached.toJsonString()});
      final rc = FakeRevenueCatService(
        configureGate: gate,
        statusSnapshot: StatusSnapshot(
          status: ProStatus(isPro: false, checkedAt: base),
        ),
      );
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          revenueCatServiceProvider.overrideWithValue(rc),
          clockProvider.overrideWithValue(() => base),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(proProvider).isPro, isTrue);
      gate.complete(false);
      await Future<void>.delayed(Duration.zero);
      expect(rc.fetchCalls, 0);
      expect(container.read(proProvider).isPro, isTrue);
      expect(prefs.getString(kProStatusKey), cached.toJsonString());
    });

    test(
      'FPX-04f: disposing controller while configure is pending does not throw',
      () async {
        final gate = Completer<bool>();
        final prefs = await freshPrefs();
        final rc = FakeRevenueCatService(
          configureGate: gate,
          statusSnapshot: StatusSnapshot(
            status: ProStatus(isPro: true, checkedAt: base),
          ),
        );
        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            revenueCatServiceProvider.overrideWithValue(rc),
            clockProvider.overrideWithValue(() => base),
          ],
        );

        container.read(proProvider);
        await Future<void>.delayed(Duration.zero);
        container.dispose();
        gate.complete(true);
        await Future<void>.delayed(Duration.zero);
        expect(rc.fetchCalls, 0);
      },
    );

    test(
      'FPX-04f: late configure after timeout triggers one refresh',
      () async {
        final gate = Completer<bool>();
        final prefs = await freshPrefs();
        final rc = FakeRevenueCatService(
          configureGate: gate,
          statusSnapshot: StatusSnapshot(
            status: ProStatus(isPro: true, checkedAt: base),
          ),
        );
        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            revenueCatServiceProvider.overrideWithValue(rc),
            clockProvider.overrideWithValue(() => base),
          ],
        );
        addTearDown(container.dispose);

        expect(container.read(proProvider).isPro, isFalse);
        gate.complete(false);
        await Future<void>.delayed(Duration.zero);
        expect(rc.fetchCalls, 0);
        expect(container.read(proProvider).isPro, isFalse);

        // A second unconfigured refresh must not register a duplicate callback.
        await container.read(proProvider.notifier).refresh();
        expect(rc.fetchCalls, 0);

        rc.markConfiguredLate();
        await Future<void>.delayed(Duration.zero);
        expect(rc.fetchCalls, 1);
        expect(container.read(proProvider).isPro, isTrue);
      },
    );

    test('FPX-04f: late configure after controller dispose does not refresh or '
        'throw', () async {
      final gate = Completer<bool>();
      final prefs = await freshPrefs();
      final rc = FakeRevenueCatService(
        configureGate: gate,
        statusSnapshot: StatusSnapshot(
          status: ProStatus(isPro: true, checkedAt: base),
        ),
      );
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          revenueCatServiceProvider.overrideWithValue(rc),
          clockProvider.overrideWithValue(() => base),
        ],
      );

      container.read(proProvider);
      gate.complete(false);
      await Future<void>.delayed(Duration.zero);
      container.dispose();

      rc.markConfiguredLate();
      await Future<void>.delayed(Duration.zero);
      expect(rc.fetchCalls, 0);
    });

    test('FPX-04f: refresh when unconfigured re-applies the offline rule after '
        'grace passes', () async {
      final expires = base.add(const Duration(days: 1));
      final cached = ProStatus(
        isPro: true,
        expiresAt: expires,
        checkedAt: base,
      );

      // Empty-key unconfigured build.
      var now = base;
      final prefs1 = await freshPrefs({kProStatusKey: cached.toJsonString()});
      final c1 = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs1),
          revenueCatServiceProvider.overrideWithValue(FakeRevenueCatService()),
          clockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(c1.dispose);
      expect(c1.read(proProvider).isPro, isTrue);
      now = expires.add(const Duration(hours: 73));
      await c1.read(proProvider.notifier).refresh();
      expect(c1.read(proProvider).isPro, isFalse);
      expect(c1.read(proProvider).refreshing, isFalse);
      // The cached entitlement is kept; only the high-water seenAt advances
      // (FPX-04k).
      expect(
        prefs1.getString(kProStatusKey),
        cached.withSeenAt(now).toJsonString(),
      );

      // Keyed build whose configure timed out / failed.
      var now2 = base;
      final gate = Completer<bool>();
      final prefs2 = await freshPrefs({kProStatusKey: cached.toJsonString()});
      final rc2 = FakeRevenueCatService(configureGate: gate);
      final c2 = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs2),
          revenueCatServiceProvider.overrideWithValue(rc2),
          clockProvider.overrideWithValue(() => now2),
        ],
      );
      addTearDown(c2.dispose);
      expect(c2.read(proProvider).isPro, isTrue);
      now2 = expires.add(const Duration(hours: 73));
      gate.complete(false);
      await Future<void>.delayed(Duration.zero);
      expect(rc2.fetchCalls, 0);
      expect(c2.read(proProvider).isPro, isFalse);
      expect(c2.read(proProvider).refreshing, isFalse);
      // The cached entitlement is kept; only the high-water seenAt advances
      // (FPX-04k).
      expect(
        prefs2.getString(kProStatusKey),
        cached.withSeenAt(now2).toJsonString(),
      );
    });
  });
}
