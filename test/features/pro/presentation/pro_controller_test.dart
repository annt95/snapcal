import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/features/pro/data/revenuecat_service.dart';
import 'package:snapcal/features/pro/domain/entitlement.dart';
import 'package:snapcal/features/pro/presentation/pro_controller.dart';
import 'package:snapcal/features/pro/presentation/settings_screen.dart';

import '../../../helpers/fakes.dart';

ProviderContainer _container(
  SharedPreferences prefs, {
  required DateTime Function() clock,
  required FakeRevenueCatService rc,
  bool autoDispose = true,
}) {
  final c = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      revenueCatServiceProvider.overrideWithValue(rc),
      clockProvider.overrideWithValue(clock),
    ],
  );
  if (autoDispose) addTearDown(c.dispose);
  return c;
}

Future<void> _resumeApp(WidgetTester tester) async {
  for (final state in const [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await tester.pump();
}

void main() {
  final base = DateTime.utc(2026, 12, 2, 12, 0, 0);

  group('ProController CustomerInfo listener (FPX-04c)', () {
    testWidgets('listener update flips Pro on and off and persists to prefs', (
      tester,
    ) async {
      final prefs = await freshPrefs();
      final rc = FakeRevenueCatService(
        configured: true,
        statusSnapshot: StatusSnapshot(
          status: ProStatus(isPro: false, checkedAt: base),
        ),
      );
      final c = _container(prefs, clock: () => base, rc: rc);

      expect(c.read(proProvider).isPro, isFalse);
      await tester.pump();
      expect(rc.statusListenerCount, 1);

      final proStatus = ProStatus(
        isPro: true,
        expiresAt: base.add(const Duration(days: 365)),
        checkedAt: base.add(const Duration(minutes: 1)),
        planId: 'snapcal_yearly',
        willRenew: true,
      );
      rc.emitStatus(
        StatusSnapshot(
          status: proStatus,
          managementUrl: 'https://play.google.com/store/account/subscriptions',
        ),
      );
      await tester.pump();

      expect(c.read(proProvider).isPro, isTrue);
      expect(c.read(proProvider).status, proStatus);
      expect(
        c.read(proProvider).managementUrl,
        'https://play.google.com/store/account/subscriptions',
      );
      expect(
        ProStatus.tryFromJsonString(prefs.getString(kProStatusKey)),
        proStatus,
      );

      final freeStatus = ProStatus(
        isPro: false,
        checkedAt: base.add(const Duration(minutes: 2)),
      );
      rc.emitStatus(StatusSnapshot(status: freeStatus));
      await tester.pump();

      expect(c.read(proProvider).isPro, isFalse);
      expect(c.read(proProvider).status, freeStatus);
      expect(
        ProStatus.tryFromJsonString(prefs.getString(kProStatusKey)),
        freeStatus,
      );
    });

    testWidgets(
      'listener update with an older or equal checkedAt does not change isPro',
      (tester) async {
        final currentPro = ProStatus(
          isPro: true,
          expiresAt: base.add(const Duration(days: 365)),
          checkedAt: base,
          planId: 'snapcal_yearly',
          willRenew: true,
        );
        final prefs = await freshPrefs({
          kProStatusKey: currentPro.toJsonString(),
        });
        final rc = FakeRevenueCatService(configured: true);
        final c = _container(prefs, clock: () => base, rc: rc);

        expect(c.read(proProvider).isPro, isTrue);
        await tester.pump();
        expect(rc.statusListenerCount, 1);

        final olderReplay = ProStatus(
          isPro: false,
          checkedAt: base.subtract(const Duration(minutes: 5)),
        );
        rc.emitStatus(StatusSnapshot(status: olderReplay));
        await tester.pump();

        expect(c.read(proProvider).isPro, isTrue);
        expect(c.read(proProvider).status, currentPro);
        expect(
          ProStatus.tryFromJsonString(prefs.getString(kProStatusKey)),
          currentPro,
        );

        final equalReplay = ProStatus(isPro: false, checkedAt: base);
        rc.emitStatus(StatusSnapshot(status: equalReplay));
        await tester.pump();

        expect(c.read(proProvider).isPro, isTrue);
        expect(c.read(proProvider).status, currentPro);
        expect(
          ProStatus.tryFromJsonString(prefs.getString(kProStatusKey)),
          currentPro,
        );
      },
    );

    testWidgets(
      'listener update with a newer free snapshot (refund) turns Pro off '
      'and persists',
      (tester) async {
        final currentPro = ProStatus(
          isPro: true,
          expiresAt: base.add(const Duration(days: 365)),
          checkedAt: base,
          planId: 'snapcal_yearly',
          willRenew: true,
        );
        final prefs = await freshPrefs({
          kProStatusKey: currentPro.toJsonString(),
        });
        final rc = FakeRevenueCatService(configured: true);
        final now = base.add(const Duration(minutes: 2));
        final c = _container(prefs, clock: () => now, rc: rc);

        expect(c.read(proProvider).isPro, isTrue);
        await tester.pump();
        expect(rc.statusListenerCount, 1);

        final refund = ProStatus(
          isPro: false,
          checkedAt: base.add(const Duration(minutes: 1)),
        );
        rc.emitStatus(StatusSnapshot(status: refund));
        await tester.pump();

        final expected = refund.withSeenAt(now);
        expect(c.read(proProvider).isPro, isFalse);
        expect(c.read(proProvider).status, expected);
        expect(
          ProStatus.tryFromJsonString(prefs.getString(kProStatusKey)),
          expected,
        );
      },
    );

    testWidgets(
      'subscribes once per build after configure and removes listener on '
      'dispose',
      (tester) async {
        final gate = Completer<bool>();
        final prefs = await freshPrefs();
        final rc = FakeRevenueCatService(
          configureGate: gate,
          statusSnapshot: StatusSnapshot(
            status: ProStatus(isPro: false, checkedAt: base),
          ),
        );
        final c = _container(
          prefs,
          clock: () => base,
          rc: rc,
          autoDispose: false,
        );

        c.read(proProvider);
        await tester.pump();
        expect(rc.statusListenerCount, 0);
        expect(rc.addListenerCalls, 0);

        gate.complete(true);
        await tester.pump();
        expect(rc.statusListenerCount, 1);
        expect(rc.addListenerCalls, 1);

        // Further refreshes never subscribe a second time.
        await c.read(proProvider.notifier).refresh();
        expect(rc.statusListenerCount, 1);
        expect(rc.addListenerCalls, 1);

        c.dispose();
        expect(rc.statusListenerCount, 0);
        expect(rc.removeListenerCalls, 1);

        // Emitting after dispose is a no-op and does not throw.
        rc.emitStatus(
          StatusSnapshot(status: ProStatus(isPro: true, checkedAt: base)),
        );
        await tester.pump();
      },
    );
  });

  group('ProController refresh on resume (FPX-04c)', () {
    test('the resume throttle constant is 60 seconds', () {
      expect(kResumeRefreshThrottle, const Duration(seconds: 60));
    });

    testWidgets(
      'resume triggers one refresh, throttled for 60 s after a successful '
      'refresh, and stops after dispose',
      (tester) async {
        var now = base;
        final prefs = await freshPrefs();
        final rc = FakeRevenueCatService(
          configured: true,
          statusSnapshot: StatusSnapshot(
            status: ProStatus(isPro: false, checkedAt: base),
          ),
        );
        final c = _container(
          prefs,
          clock: () => now,
          rc: rc,
          autoDispose: false,
        );

        expect(c.read(proProvider).isPro, isFalse);
        await tester.pump();
        expect(rc.fetchCalls, 1);

        // Under 60 s since last successful refresh -> skipped.
        now = base.add(const Duration(seconds: 59));
        await _resumeApp(tester);
        expect(rc.fetchCalls, 1);

        // At 60 s -> triggers exactly one refresh.
        now = base.add(const Duration(seconds: 60));
        rc.statusSnapshot = StatusSnapshot(
          status: ProStatus(isPro: true, checkedAt: now),
        );
        await _resumeApp(tester);
        expect(rc.fetchCalls, 2);
        expect(c.read(proProvider).isPro, isTrue);

        // Immediately resuming again is throttled.
        now = base.add(const Duration(seconds: 61));
        await _resumeApp(tester);
        expect(rc.fetchCalls, 2);

        // After dispose, resume no longer calls refresh.
        c.dispose();
        now = base.add(const Duration(seconds: 200));
        await _resumeApp(tester);
        expect(rc.fetchCalls, 2);
      },
    );

    testWidgets('resume skips when a refresh is already in flight', (
      tester,
    ) async {
      var now = base;
      final fetchGate = Completer<StatusSnapshot?>();
      final prefs = await freshPrefs();
      final rc = FakeRevenueCatService(configured: true)..fetchGate = fetchGate;
      final c = _container(prefs, clock: () => now, rc: rc);

      c.read(proProvider);
      await tester.pump();
      expect(rc.fetchCalls, 1);

      // Even well past the 60 s throttle, an in-flight refresh is not doubled.
      now = base.add(const Duration(minutes: 5));
      await _resumeApp(tester);
      expect(rc.fetchCalls, 1);

      fetchGate.complete(
        StatusSnapshot(status: ProStatus(isPro: true, checkedAt: now)),
      );
      await tester.pump();
      expect(c.read(proProvider).isPro, isTrue);
    });

    testWidgets(
      'resume is throttled for 60 s after an offline (null) fetch too',
      (tester) async {
        var now = base;
        final prefs = await freshPrefs();
        final rc = FakeRevenueCatService(configured: true);
        final c = _container(prefs, clock: () => now, rc: rc);

        expect(c.read(proProvider).isPro, isFalse);
        await tester.pump();
        expect(rc.fetchCalls, 1);

        // Under 60 s after an offline null fetch -> throttled.
        now = base.add(const Duration(seconds: 59));
        rc.statusSnapshot = StatusSnapshot(
          status: ProStatus(isPro: true, checkedAt: now),
        );
        await _resumeApp(tester);
        expect(rc.fetchCalls, 1);
        expect(c.read(proProvider).isPro, isFalse);

        // At 60 s -> triggers one refresh and picks up the new status.
        now = base.add(const Duration(seconds: 60));
        rc.statusSnapshot = StatusSnapshot(
          status: ProStatus(isPro: true, checkedAt: now),
        );
        await _resumeApp(tester);
        expect(rc.fetchCalls, 2);
        expect(c.read(proProvider).isPro, isTrue);
      },
    );

    testWidgets(
      'resume throttles a failing configure so it is not retried more than '
      'once per 60 s',
      (tester) async {
        var now = base;
        final gate1 = Completer<bool>();
        final prefs = await freshPrefs();
        final rc = FakeRevenueCatService(
          configureGate: gate1,
          statusSnapshot: StatusSnapshot(
            status: ProStatus(isPro: true, checkedAt: base),
          ),
        );
        final c = _container(prefs, clock: () => now, rc: rc);

        expect(c.read(proProvider).isPro, isFalse);
        await tester.pump();
        expect(rc.ensureConfiguredCalls, 1);

        gate1.complete(false);
        await tester.pump();
        expect(rc.isConfigured, isFalse);
        expect(rc.statusListenerCount, 0);

        // Under 60 s: resume must not retry the failing configure.
        now = base.add(const Duration(seconds: 10));
        await _resumeApp(tester);
        expect(rc.ensureConfiguredCalls, 1);

        now = base.add(const Duration(seconds: 59));
        await _resumeApp(tester);
        expect(rc.ensureConfiguredCalls, 1);

        // At 60 s: retries once; a second failure throttles another 60 s.
        final gate2 = Completer<bool>();
        rc.configureGate = gate2;
        now = base.add(const Duration(seconds: 60));
        await _resumeApp(tester);
        expect(rc.ensureConfiguredCalls, 2);

        gate2.complete(false);
        await tester.pump();

        now = base.add(const Duration(seconds: 119));
        await _resumeApp(tester);
        expect(rc.ensureConfiguredCalls, 2);

        // At 120 s: retry succeeds -> subscribes listener and fetches status.
        final gate3 = Completer<bool>();
        rc.configureGate = gate3;
        now = base.add(const Duration(seconds: 120));
        await _resumeApp(tester);
        expect(rc.ensureConfiguredCalls, 3);

        gate3.complete(true);
        await tester.pump();
        expect(rc.isConfigured, isTrue);
        expect(rc.statusListenerCount, 1);
        expect(rc.fetchCalls, 1);
        expect(c.read(proProvider).isPro, isTrue);
      },
    );
  });

  group('Pending purchase becomes Pro without restart (FPX-04c)', () {
    testWidgets(
      'pending purchase unlocks Pro immediately when CustomerInfo listener '
      'delivers the entitlement',
      (tester) async {
        final rc =
            FakeRevenueCatService(configured: true, offering: testOffering())
              ..statusSnapshot = StatusSnapshot(
                status: ProStatus(isPro: false, checkedAt: base),
              )
              ..purchaseResponse = const PurchaseResponse(
                outcome: PurchaseOutcome.pending,
              );
        final prefs = await freshPrefs();
        await pumpApp(
          tester,
          revenueCat: rc,
          prefs: prefs,
          overrides: [clockProvider.overrideWithValue(() => base)],
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Go Pro'));
        await tester.pumpAndSettle();

        final continueBtn = find.widgetWithText(FilledButton, 'Continue');
        await tester.ensureVisible(continueBtn);
        await tester.tap(continueBtn);
        await tester.pumpAndSettle();
        expect(find.text('Purchase pending'), findsOneWidget);

        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Settings'));
        await tester.pumpAndSettle();
        expect(find.byType(SettingsScreen), findsOneWidget);
        expect(find.text('Free plan'), findsOneWidget);

        rc.emitStatus(
          StatusSnapshot(
            status: ProStatus(
              isPro: true,
              checkedAt: base.add(const Duration(minutes: 2)),
              planId: 'snapcal_yearly',
              willRenew: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('SnapCal Pro active'), findsOneWidget);
        expect(find.text('Free plan'), findsNothing);
        expect(
          ProStatus.tryFromJsonString(prefs.getString(kProStatusKey))?.isPro,
          isTrue,
        );
      },
    );

    testWidgets(
      'pending purchase unlocks Pro when a resume refresh reports the '
      'entitlement',
      (tester) async {
        var now = base;
        final rc =
            FakeRevenueCatService(configured: true, offering: testOffering())
              ..statusSnapshot = StatusSnapshot(
                status: ProStatus(isPro: false, checkedAt: base),
              )
              ..purchaseResponse = const PurchaseResponse(
                outcome: PurchaseOutcome.pending,
              );
        final prefs = await freshPrefs();
        await pumpApp(
          tester,
          revenueCat: rc,
          prefs: prefs,
          overrides: [clockProvider.overrideWithValue(() => now)],
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Go Pro'));
        await tester.pumpAndSettle();

        final continueBtn = find.widgetWithText(FilledButton, 'Continue');
        await tester.ensureVisible(continueBtn);
        await tester.tap(continueBtn);
        await tester.pumpAndSettle();
        expect(find.text('Purchase pending'), findsOneWidget);

        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Settings'));
        await tester.pumpAndSettle();
        expect(find.text('Free plan'), findsOneWidget);

        now = base.add(const Duration(seconds: 60));
        rc.statusSnapshot = StatusSnapshot(
          status: ProStatus(
            isPro: true,
            checkedAt: now,
            planId: 'snapcal_yearly',
            willRenew: true,
          ),
        );
        await _resumeApp(tester);
        await tester.pumpAndSettle();

        expect(find.text('SnapCal Pro active'), findsOneWidget);
        expect(find.text('Free plan'), findsNothing);
        expect(
          ProStatus.tryFromJsonString(prefs.getString(kProStatusKey))?.isPro,
          isTrue,
        );
      },
    );
  });

  group('ProController snapshot ordering and error safety (FPX-04c)', () {
    testWidgets(
      'in-flight refresh completing with an older free snapshot does not '
      'overwrite a newer applyStatus purchase',
      (tester) async {
        final fetchGate = Completer<StatusSnapshot?>();
        final prefs = await freshPrefs();
        final rc = FakeRevenueCatService(configured: true)
          ..fetchGate = fetchGate;
        final purchaseTime = base.add(const Duration(minutes: 1));
        var now = base;
        final c = _container(prefs, clock: () => now, rc: rc);

        c.read(proProvider);
        await tester.pump();
        expect(rc.fetchCalls, 1);
        expect(c.read(proProvider).refreshing, isTrue);

        now = purchaseTime;
        final purchased = ProStatus(
          isPro: true,
          expiresAt: purchaseTime.add(const Duration(days: 365)),
          checkedAt: purchaseTime,
          planId: 'snapcal_yearly',
          willRenew: true,
        );
        await c.read(proProvider.notifier).applyStatus(purchased);
        expect(c.read(proProvider).isPro, isTrue);
        expect(c.read(proProvider).status, purchased);

        // The refresh started before the purchase now finishes with an older
        // free snapshot.
        fetchGate.complete(
          StatusSnapshot(status: ProStatus(isPro: false, checkedAt: base)),
        );
        await tester.pump();

        expect(c.read(proProvider).isPro, isTrue);
        expect(c.read(proProvider).status, purchased);
        expect(
          ProStatus.tryFromJsonString(prefs.getString(kProStatusKey)),
          purchased,
        );
      },
    );

    testWidgets(
      'applyStatus ignores a status whose checkedAt is not strictly newer',
      (tester) async {
        final current = ProStatus(
          isPro: true,
          expiresAt: base.add(const Duration(days: 365)),
          checkedAt: base,
          planId: 'snapcal_yearly',
          willRenew: true,
        );
        final prefs = await freshPrefs({kProStatusKey: current.toJsonString()});
        final rc = FakeRevenueCatService(configured: true);
        final c = _container(prefs, clock: () => base, rc: rc);
        expect(c.read(proProvider).isPro, isTrue);
        await tester.pump();

        await c
            .read(proProvider.notifier)
            .applyStatus(
              ProStatus(
                isPro: false,
                checkedAt: base.subtract(const Duration(seconds: 1)),
              ),
            );
        expect(c.read(proProvider).isPro, isTrue);
        expect(c.read(proProvider).status, current);

        await c
            .read(proProvider.notifier)
            .applyStatus(ProStatus(isPro: false, checkedAt: base));
        expect(c.read(proProvider).isPro, isTrue);
        expect(c.read(proProvider).status, current);
      },
    );

    testWidgets(
      'background refreshes from build, resume and late configure swallow '
      'async errors without unhandled exceptions',
      (tester) async {
        var now = base;
        final fetchGate1 = Completer<StatusSnapshot?>();
        final prefs1 = await freshPrefs();
        final rc1 = FakeRevenueCatService(configured: true)
          ..fetchGate = fetchGate1;
        final c1 = _container(prefs1, clock: () => now, rc: rc1);

        c1.read(proProvider);
        await tester.pump();
        expect(rc1.fetchCalls, 1);

        fetchGate1.completeError(StateError('startup fetch failed'));
        await tester.pump();
        expect(tester.takeException(), isNull);

        final fetchGate2 = Completer<StatusSnapshot?>();
        rc1.fetchGate = fetchGate2;
        now = base.add(const Duration(seconds: 60));
        await _resumeApp(tester);
        expect(rc1.fetchCalls, 2);

        fetchGate2.completeError(StateError('resume fetch failed'));
        await tester.pump();
        expect(tester.takeException(), isNull);

        // Late configure triggers a refresh whose error is also swallowed.
        final configGate = Completer<bool>();
        final fetchGate3 = Completer<StatusSnapshot?>();
        final prefs2 = await freshPrefs();
        final rc2 = FakeRevenueCatService(configureGate: configGate)
          ..fetchGate = fetchGate3;
        final c2 = _container(prefs2, clock: () => now, rc: rc2);

        c2.read(proProvider);
        await tester.pump();
        configGate.complete(false);
        await tester.pump();
        expect(rc2.fetchCalls, 0);

        rc2.markConfiguredLate();
        await tester.pump();
        expect(rc2.fetchCalls, 1);

        fetchGate3.completeError(StateError('late configure fetch failed'));
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );
  });
}
