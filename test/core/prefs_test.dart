import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snapcal/core/prefs.dart';

import '../helpers/fakes.dart';

void main() {
  ProviderContainer containerWith(SharedPreferences prefs) {
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    return container;
  }

  test(
    'an under-18 answer is sticky, in the session and after a restart',
    () async {
      final prefs = await freshPrefs();
      final container = containerWith(prefs);
      final notifier = container.read(onboardingProvider.notifier);
      await notifier.answerAge(adult: false);
      await notifier.answerAge(adult: true);
      expect(container.read(onboardingProvider).ageGate, AgeGate.under18);
      expect(prefs.getString(kAgeGateKey), kAgeGateUnder18);

      final restarted = containerWith(prefs);
      expect(restarted.read(onboardingProvider).blocked, isTrue);
      await restarted.read(onboardingProvider.notifier).answerAge(adult: true);
      expect(restarted.read(onboardingProvider).ageGate, AgeGate.under18);
      expect(prefs.getString(kAgeGateKey), kAgeGateUnder18);
    },
  );

  test(
    'a stored target outside 500-10,000 or damaged reads as no target',
    () async {
      for (final bad in [0, 499, 10001, -5]) {
        final prefs = await freshPrefs({kDailyTargetKey: bad});
        expect(AppPrefs(prefs).dailyTarget, isNull, reason: '$bad');
      }
      final damaged = await freshPrefs({kDailyTargetKey: 'abc'});
      expect(AppPrefs(damaged).dailyTarget, isNull);
      for (final ok in [500, 1800, 10000]) {
        final prefs = await freshPrefs({kDailyTargetKey: ok});
        expect(AppPrefs(prefs).dailyTarget, ok);
      }
    },
  );

  test('the scan counter and Pro status round-trip as JSON strings', () async {
    final prefs = await freshPrefs();
    final app = AppPrefs(prefs);
    expect(app.scanCounterJson, isNull);
    expect(app.proStatusJson, isNull);

    await app.setScanCounterJson('{"date":"2026-12-19","count":1}');
    await app.setProStatusJson('{"isPro":false}');
    expect(prefs.getString(kScanCounterKey), '{"date":"2026-12-19","count":1}');
    expect(AppPrefs(prefs).proStatusJson, '{"isPro":false}');
  });

  test('FR-TRK-05 AC2: paywallStats defaults ON and round-trips', () async {
    final prefs = await freshPrefs();
    final container = containerWith(prefs);
    expect(container.read(paywallStatsProvider), isTrue);

    await container.read(paywallStatsProvider.notifier).set(false);
    expect(container.read(paywallStatsProvider), isFalse);
    expect(prefs.getBool(kPaywallStatsKey), isFalse);

    final restarted = containerWith(await SharedPreferences.getInstance());
    expect(restarted.read(paywallStatsProvider), isFalse);
    await restarted.read(paywallStatsProvider.notifier).set(true);
    expect(prefs.getBool(kPaywallStatsKey), isTrue);
  });

  test(
    'security: a corrupt stored value fails closed (OFF), never throws',
    () async {
      for (final bad in <Object>[5, 'true', 1.5]) {
        final prefs = await freshPrefs({kPaywallStatsKey: bad});
        expect(AppPrefs(prefs).paywallStats, isFalse, reason: '$bad');
        expect(containerWith(prefs).read(paywallStatsProvider), isFalse);
      }
    },
  );

  // Each race test below fails against the earlier logic (optimistic
  // "previous" capture, then the token guard without serialization).
  Future<void> finish(_ControlledWritePrefs prefs, int i, bool ok) async {
    while (prefs.writes.length <= i) {
      await Future<void>.delayed(Duration.zero);
    }
    prefs.writes[i].complete(ok);
    await pumpEventQueue();
  }

  test('race (a): an older failure while a newer write is in flight does not '
      'roll back', () async {
    final prefs = _ControlledWritePrefs(await freshPrefs());
    final container = containerWith(prefs);
    final notifier = container.read(paywallStatsProvider.notifier);

    final older = notifier.set(true); // fails; would roll back to ON
    final newer = notifier.set(false); // still in flight
    // Serialized: the newer write is not issued before the older finished.
    await pumpEventQueue();
    expect(prefs.writes, hasLength(1));
    await finish(prefs, 0, false);
    expect(container.read(paywallStatsProvider), isFalse);
    await finish(prefs, 1, true);
    await Future.wait([older, newer]);
    expect(container.read(paywallStatsProvider), isFalse);
  });

  test('race (b): overlapping writes that both fail end at the persisted '
      'value', () async {
    final prefs = _ControlledWritePrefs(await freshPrefs());
    final container = containerWith(prefs);
    final notifier = container.read(paywallStatsProvider.notifier);

    final first = notifier.set(false);
    final second = notifier.set(true);
    await finish(prefs, 0, false);
    await finish(prefs, 1, false);
    await Future.wait([first, second]);
    // Nothing was stored, so the persisted (default) value is ON.
    expect(container.read(paywallStatsProvider), isTrue);
  });

  test(
    'race (c): a failure before a newer success leaves the newer value',
    () async {
      final prefs = _ControlledWritePrefs(await freshPrefs());
      final container = containerWith(prefs);
      final notifier = container.read(paywallStatsProvider.notifier);

      final older = notifier.set(true);
      final newer = notifier.set(false);
      await finish(prefs, 0, false);
      await finish(prefs, 1, true);
      await Future.wait([older, newer]);
      expect(container.read(paywallStatsProvider), isFalse);

      // The success became the rollback target for later failures.
      final later = notifier.set(true);
      await finish(prefs, 2, false);
      await later;
      expect(container.read(paywallStatsProvider), isFalse);
    },
  );

  test('security: a failed write rolls the switch back', () async {
    for (final throws in [false, true]) {
      final real = await freshPrefs();
      final container = containerWith(_FailingWritePrefs(real, throws: throws));
      expect(container.read(paywallStatsProvider), isTrue);
      await container.read(paywallStatsProvider.notifier).set(false);
      // The UI must not show OFF while nothing was persisted.
      expect(container.read(paywallStatsProvider), isTrue);
      expect(real.getBool(kPaywallStatsKey), isNull);
    }
  });

  test(
    'hide numbers defaults OFF, round-trips and survives a restart',
    () async {
      final prefs = await freshPrefs();
      final container = containerWith(prefs);
      expect(container.read(hideNumbersProvider), isFalse);

      expect(
        await container.read(hideNumbersProvider.notifier).set(true),
        isTrue,
      );
      expect(container.read(hideNumbersProvider), isTrue);
      expect(prefs.getBool(kHideNumbersKey), isTrue);

      final restarted = containerWith(await SharedPreferences.getInstance());
      expect(restarted.read(hideNumbersProvider), isTrue);
    },
  );

  test('a corrupt hide-numbers value fails closed (numbers hidden)', () async {
    for (final bad in <Object>[5, 'false', 0.5]) {
      final prefs = await freshPrefs({kHideNumbersKey: bad});
      expect(AppPrefs(prefs).hideNumbers, isTrue, reason: '$bad');
      expect(containerWith(prefs).read(hideNumbersProvider), isTrue);
    }
  });

  test('a failed hide-numbers write rolls back to the stored value', () async {
    for (final throws in [false, true]) {
      final real = await freshPrefs();
      final container = containerWith(_FailingWritePrefs(real, throws: throws));
      expect(container.read(hideNumbersProvider), isFalse);
      final saved = await container
          .read(hideNumbersProvider.notifier)
          .set(true);
      expect(container.read(hideNumbersProvider), isFalse);
      expect(saved, isFalse);
    }
  });
}

/// Reads go to [_real]; each write waits on a completer the test resolves.
class _ControlledWritePrefs implements SharedPreferences {
  _ControlledWritePrefs(this._real);

  final SharedPreferences _real;
  final writes = <Completer<bool>>[];

  @override
  bool? getBool(String key) => _real.getBool(key);

  @override
  Future<bool> setBool(String key, bool value) {
    final c = Completer<bool>();
    writes.add(c);
    return c.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Reads go to [_real]; every write fails (returns false or throws).
class _FailingWritePrefs implements SharedPreferences {
  _FailingWritePrefs(this._real, {required this.throws});

  final SharedPreferences _real;
  final bool throws;

  @override
  bool? getBool(String key) => _real.getBool(key);

  @override
  Future<bool> setBool(String key, bool value) async {
    if (throws) throw StateError('disk full');
    return false;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
