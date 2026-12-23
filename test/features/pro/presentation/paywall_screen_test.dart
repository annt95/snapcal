import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/features/home/presentation/home_screen.dart';
import 'package:snapcal/features/pro/data/revenuecat_service.dart';
import 'package:snapcal/features/pro/domain/entitlement.dart';
import 'package:snapcal/features/pro/domain/paywall_source.dart';
import 'package:snapcal/features/pro/presentation/paywall_screen.dart';
import 'package:snapcal/features/pro/presentation/privacy_screen.dart';
import 'package:snapcal/features/pro/presentation/settings_screen.dart';

import '../../../helpers/fakes.dart';

/// Opens the paywall through the real router (Home -> Go Pro as free user).
Future<void> _openPaywall(
  WidgetTester tester, {
  FakeRevenueCatService? rc,
  FakeUrlOpener? urlOpener,
  SharedPreferences? prefs,
  double textScale = 1.0,
}) async {
  await pumpApp(
    tester,
    revenueCat: rc,
    prefs: prefs,
    urlOpener: urlOpener,
    textScale: textScale,
  );
  await tapHomeAction(tester, find.text('Go Pro'), 'Go Pro');
}

void main() {
  _paywallImpressionTests();
  _paywallPurchaseSourceTests();
  _paywallRestoreDialogTests();
  _paywallTrialLabelTests();

  testWidgets(
    'FR-PAY-01: shows weekly and yearly with Play prices, yearly preselected with 3-day trial, benefits and auto-renew note',
    (tester) async {
      final rc = FakeRevenueCatService(
        configured: true,
        offering: testOffering(),
      );
      await _openPaywall(tester, rc: rc);

      expect(find.byType(PaywallScreen), findsOneWidget);
      expect(
        find.text(
          'More AI meal scans: fair use of up to 8 a day and 150 a month',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('nlimited'), findsNothing);
      // The offering still has a lifetime package; it is not sold at launch.
      expect(find.text('Lifetime'), findsNothing);
      expect(
        find.text('A calorie estimate for every meal you snap'),
        findsOneWidget,
      );

      expect(find.text(r'$1.99/week'), findsOneWidget);
      expect(find.text(r'3-day free trial, then $19.99/year'), findsOneWidget);
      expect(find.text(r'$39.99 one-time'), findsNothing);

      // Yearly is preselected: tapping Continue buys 'yearly'.
      final continueBtn = find.widgetWithText(FilledButton, 'Continue');
      await tester.ensureVisible(continueBtn);
      await tester.tap(continueBtn);
      await tester.pumpAndSettle();
      expect(rc.purchasedIds, ['yearly']);
    },
  );

  testWidgets('an offering with only a lifetime package sells nothing', (
    tester,
  ) async {
    final rc = FakeRevenueCatService(
      configured: true,
      offering: const PaywallOffering([
        PaywallPackage(
          id: 'lifetime',
          kind: PlanKind.lifetime,
          priceString: r'$39.99',
        ),
      ]),
    );
    await _openPaywall(tester, rc: rc);

    expect(find.textContaining(r'$39.99'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Continue'), findsNothing);
    expect(rc.impressions, isEmpty);
    // A lifetime bought earlier can still be restored from here.
    expect(find.text('Restore purchases'), findsOneWidget);
  });

  testWidgets('lifetime listed first: weekly is preselected and bought', (
    tester,
  ) async {
    final rc = FakeRevenueCatService(
      configured: true,
      offering: const PaywallOffering([
        PaywallPackage(
          id: 'lifetime',
          kind: PlanKind.lifetime,
          priceString: r'$39.99',
        ),
        PaywallPackage(
          id: 'weekly',
          kind: PlanKind.weekly,
          priceString: r'$1.99',
        ),
      ]),
    );
    await _openPaywall(tester, rc: rc);

    expect(find.textContaining(r'$39.99'), findsNothing);
    final continueBtn = find.widgetWithText(FilledButton, 'Continue');
    await tester.ensureVisible(continueBtn);
    await tester.tap(continueBtn);
    await tester.pumpAndSettle();
    expect(rc.purchasedIds, ['weekly']);
  });

  testWidgets('unconfigured build shows unavailable message without crashing', (
    tester,
  ) async {
    await _openPaywall(tester, rc: FakeRevenueCatService(configured: false));
    expect(
      find.text("Purchases aren't available in this build."),
      findsOneWidget,
    );
    expect(find.widgetWithText(FilledButton, 'Continue'), findsNothing);
  });

  testWidgets(
    'FPX-04n: configured but no plans (offline / timeout) shows Retry that reloads',
    (tester) async {
      final rc = FakeRevenueCatService(configured: true);
      await _openPaywall(tester, rc: rc);
      expect(
        find.text(
          "Couldn't load the plans. Check your connection and try again.",
        ),
        findsOneWidget,
      );
      expect(
        find.text("Purchases aren't available in this build."),
        findsNothing,
      );
      expect(rc.offeringCalls, 1);

      rc.offering = testOffering();
      final retry = find.widgetWithText(OutlinedButton, 'Retry');
      await tester.ensureVisible(retry);
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(rc.offeringCalls, 2);
      expect(find.text(r'$1.99/week'), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Retry'), findsNothing);
    },
  );

  testWidgets(
    'FPX-04f: shows loading, not free-build text, while configuring, then '
    'renders plans',
    (tester) async {
      final gate = Completer<bool>();
      final rc = FakeRevenueCatService(
        configureGate: gate,
        offering: testOffering(),
      );
      await pumpApp(tester, revenueCat: rc);
      await tester.tap(find.text('Go Pro'));
      // The loading spinner never settles while configure is pending.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(PaywallScreen), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        find.text("Purchases aren't available in this build."),
        findsNothing,
      );
      expect(
        find.text(
          "Couldn't load the plans. Check your connection and try again.",
        ),
        findsNothing,
      );

      gate.complete(true);
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text(r'$1.99/week'), findsOneWidget);
      expect(
        find.text("Purchases aren't available in this build."),
        findsNothing,
      );
    },
  );

  testWidgets('FPX-04f: keyed build whose configure timed out shows Retry (not '
      'free-build text) and reloads after late configure', (tester) async {
    final gate = Completer<bool>();
    final rc = FakeRevenueCatService(
      configureGate: gate,
      offering: testOffering(),
    );
    await pumpApp(tester, revenueCat: rc);
    await tester.tap(find.text('Go Pro'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      find.text("Purchases aren't available in this build."),
      findsNothing,
    );

    gate.complete(false);
    await tester.pumpAndSettle();
    expect(
      find.text(
        "Couldn't load the plans. Check your connection and try again.",
      ),
      findsOneWidget,
    );
    expect(
      find.text("Purchases aren't available in this build."),
      findsNothing,
    );

    // Simulate the platform configure call finishing late.
    rc.configured = true;
    final retry = find.widgetWithText(OutlinedButton, 'Retry');
    await tester.ensureVisible(retry);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(find.text(r'$1.99/week'), findsOneWidget);
  });

  testWidgets('close X dismisses paywall back to Home', (tester) async {
    await _openPaywall(
      tester,
      rc: FakeRevenueCatService(configured: true, offering: testOffering()),
    );
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(PaywallScreen), findsNothing);
  });

  testWidgets('FR-PAY-03: purchase success activates Pro and closes paywall', (
    tester,
  ) async {
    final rc = FakeRevenueCatService(configured: true, offering: testOffering())
      ..purchaseResponse = PurchaseResponse(
        outcome: PurchaseOutcome.purchased,
        status: ProStatus(
          isPro: true,
          checkedAt: DateTime.utc(2026, 11, 28),
          planId: 'snapcal_yearly',
        ),
      );
    await _openPaywall(tester, rc: rc);

    final continueBtn = find.widgetWithText(FilledButton, 'Continue');
    await tester.ensureVisible(continueBtn);
    await tester.tap(continueBtn);
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(PaywallScreen), findsNothing);

    // Pro is now active in Settings.
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.text('SnapCal Pro active'), findsOneWidget);
  });

  testWidgets('FR-PAY-03: user cancel shows no error and stays on paywall', (
    tester,
  ) async {
    final rc = FakeRevenueCatService(configured: true, offering: testOffering())
      ..purchaseResponse = const PurchaseResponse(
        outcome: PurchaseOutcome.cancelled,
      );
    await _openPaywall(tester, rc: rc);

    final continueBtn = find.widgetWithText(FilledButton, 'Continue');
    await tester.ensureVisible(continueBtn);
    await tester.tap(continueBtn);
    await tester.pumpAndSettle();

    expect(find.byType(PaywallScreen), findsOneWidget);
    expect(find.text('Purchase pending'), findsNothing);
    expect(
      find.text("Couldn't complete the purchase. Try again."),
      findsNothing,
    );
  });

  testWidgets('FR-PAY-03: pending purchase shows "Purchase pending"', (
    tester,
  ) async {
    final rc = FakeRevenueCatService(configured: true, offering: testOffering())
      ..purchaseResponse = const PurchaseResponse(
        outcome: PurchaseOutcome.pending,
      );
    await _openPaywall(tester, rc: rc);

    final continueBtn = find.widgetWithText(FilledButton, 'Continue');
    await tester.ensureVisible(continueBtn);
    await tester.tap(continueBtn);
    await tester.pumpAndSettle();

    expect(find.text('Purchase pending'), findsOneWidget);
  });

  testWidgets(
    'FR-PAY-03: restore with nothing found shows "No purchases found"',
    (tester) async {
      final rc =
          FakeRevenueCatService(configured: true, offering: testOffering())
            ..restoreResponse = const RestoreResponse(
              outcome: RestoreOutcome.nothingFound,
            );
      await _openPaywall(tester, rc: rc);

      final restoreBtn = find.text('Restore purchases');
      await tester.scrollUntilVisible(restoreBtn, 200);
      await tester.tap(restoreBtn);
      await tester.pumpAndSettle();

      expect(rc.restoreCalls, 1);
      expect(find.text('No purchases found'), findsOneWidget);
    },
  );

  testWidgets('Privacy policy link opens bundled offline PrivacyScreen', (
    tester,
  ) async {
    await _openPaywall(
      tester,
      rc: FakeRevenueCatService(configured: true, offering: testOffering()),
    );

    final privacyBtn = find.text('Privacy policy');
    await tester.scrollUntilVisible(privacyBtn, 200);
    await tester.ensureVisible(privacyBtn);
    await tester.pumpAndSettle();
    await tester.tap(privacyBtn);
    await tester.pumpAndSettle();

    expect(find.byType(PrivacyScreen), findsOneWidget);
    expect(find.textContaining('SnapCal Privacy Policy'), findsOneWidget);
  });

  testWidgets(
    'Manage subscription opens Play URL and shows instructions when unavailable',
    (tester) async {
      final opener = FakeUrlOpener()..result = false;
      await _openPaywall(
        tester,
        rc: FakeRevenueCatService(configured: true, offering: testOffering()),
        urlOpener: opener,
      );

      final manageBtn = find.text('Manage subscription');
      await tester.scrollUntilVisible(manageBtn, 200);
      await tester.ensureVisible(manageBtn);
      await tester.pumpAndSettle();
      await tester.tap(manageBtn);
      await tester.pumpAndSettle();

      expect(opener.openedUrls, hasLength(1));
      expect(
        find.textContaining('Google Play Store → Payments & subscriptions'),
        findsOneWidget,
      );
    },
  );

  testWidgets('text scale 2.0 does not overflow paywall', (tester) async {
    await _openPaywall(
      tester,
      rc: FakeRevenueCatService(configured: true, offering: testOffering()),
      textScale: 2.0,
    );
    expect(find.byType(PaywallScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'QA: navigating back while a purchase finishes still persists Pro entitlement',
    (tester) async {
      final gate = Completer<PurchaseResponse>();
      final rc = _GatedPurchaseRevenueCat(gate);
      await _openPaywall(tester, rc: rc);

      final continueBtn = find.widgetWithText(FilledButton, 'Continue');
      await tester.ensureVisible(continueBtn);
      await tester.tap(continueBtn);
      await tester.pump();

      // Simulate Android hardware Back while Play Billing is still finishing.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);

      gate.complete(
        PurchaseResponse(
          outcome: PurchaseOutcome.purchased,
          status: ProStatus(
            isPro: true,
            checkedAt: DateTime.utc(2026, 11, 28),
            planId: 'snapcal_yearly',
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Settings must reflect the paid Pro status immediately.
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('SnapCal Pro active'), findsOneWidget);
    },
  );
}

FakeRevenueCatService _configuredRc() =>
    FakeRevenueCatService(configured: true, offering: testOffering());

void _paywallImpressionTests() {
  group('FR-TRK-02/05 paywall impression', () {
    testWidgets('AC1: one impression per display with the route source', (
      tester,
    ) async {
      final rc = _configuredRc()
        ..purchaseResponse = const PurchaseResponse(
          outcome: PurchaseOutcome.cancelled,
        );
      await _openPaywall(tester, rc: rc);
      expect(rc.impressions, [PaywallSource.home]);

      // Plan taps, a cancelled purchase and a rebuild never add another.
      await tester.tap(find.text(r'$1.99/week'));
      await tester.pump();
      final continueBtn = find.widgetWithText(FilledButton, 'Continue');
      await tester.ensureVisible(continueBtn);
      await tester.tap(continueBtn);
      await tester.pumpAndSettle();
      expect(rc.purchasedIds, ['weekly']);
      expect(rc.impressions, [PaywallSource.home]);
    });

    testWidgets('AC1: closing and reopening records a second impression', (
      tester,
    ) async {
      final rc = _configuredRc();
      await _openPaywall(tester, rc: rc);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Go Pro'));
      await tester.pumpAndSettle();
      expect(find.byType(PaywallScreen), findsOneWidget);
      expect(rc.impressions, [PaywallSource.home, PaywallSource.home]);
    });

    testWidgets(
      'AC2: failed load records nothing; successful Retry records one',
      (tester) async {
        final rc = FakeRevenueCatService(configured: true);
        await _openPaywall(tester, rc: rc);
        expect(rc.impressions, isEmpty);

        rc.offering = testOffering();
        final retry = find.widgetWithText(OutlinedButton, 'Retry');
        await tester.ensureVisible(retry);
        await tester.tap(retry);
        await tester.pumpAndSettle();
        expect(rc.impressions, [PaywallSource.home]);
      },
    );

    testWidgets('AC3: unconfigured build records nothing', (tester) async {
      final rc = FakeRevenueCatService(
        configured: false,
        offering: testOffering(),
      );
      await _openPaywall(tester, rc: rc);
      expect(rc.impressions, isEmpty);
    });

    testWidgets('AC4/NFR-TRK-03: a hanging impression does not delay plans', (
      tester,
    ) async {
      final rc = _configuredRc()..impressionGate = Completer<void>();
      await _openPaywall(tester, rc: rc);
      expect(rc.impressions, [PaywallSource.home]);
      expect(find.text(r'$1.99/week'), findsOneWidget);
      final continueBtn = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Continue'),
      );
      expect(continueBtn.onPressed, isNotNull);
    });

    testWidgets('closing while the offering is pending records nothing', (
      tester,
    ) async {
      final gate = Completer<PaywallOffering?>();
      final rc = _PendingOfferingRevenueCat(gate);
      // The loading spinner never settles, so pump by hand.
      await pumpApp(tester, revenueCat: rc);
      await tester.tap(find.text('Go Pro'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(PaywallScreen), findsOneWidget);
      expect(rc.offeringCalls, 1);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.byType(PaywallScreen), findsNothing);

      gate.complete(testOffering());
      await tester.pumpAndSettle();
      expect(rc.impressions, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('AC4: a throwing impression does not break the paywall', (
      tester,
    ) async {
      final rc = _configuredRc()..impressionError = StateError('native');
      await _openPaywall(tester, rc: rc);
      expect(rc.impressions, [PaywallSource.home]);
      expect(find.text(r'$1.99/week'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'FR-TRK-05 AC3: stored OFF suppresses the very first impression',
      (tester) async {
        // Review note 1: main() awaits SharedPreferences.getInstance() and
        // overrides sharedPreferencesProvider before runApp, so the stored
        // value is read synchronously, before the first load can finish.
        final rc = _configuredRc();
        final prefs = await freshPrefs({kPaywallStatsKey: false});
        await _openPaywall(tester, rc: rc, prefs: prefs);
        expect(find.byType(PaywallScreen), findsOneWidget);
        expect(find.text(r'$1.99/week'), findsOneWidget);
        expect(rc.impressions, isEmpty);
      },
    );

    testWidgets('security: a corrupt stored value sends nothing and does not '
        'break the paywall', (tester) async {
      final rc = _configuredRc();
      final prefs = await freshPrefs({kPaywallStatsKey: 7});
      await _openPaywall(tester, rc: rc, prefs: prefs);
      expect(find.text(r'$1.99/week'), findsOneWidget);
      expect(rc.impressions, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'FR-TRK-05 AC4: switch OFF does not affect purchase or restore',
      (tester) async {
        final rc = _configuredRc()
          ..restoreResponse = const RestoreResponse(
            outcome: RestoreOutcome.nothingFound,
          );
        final prefs = await freshPrefs({kPaywallStatsKey: false});
        await _openPaywall(tester, rc: rc, prefs: prefs);

        final restoreBtn = find.text('Restore purchases');
        await tester.scrollUntilVisible(restoreBtn, 200);
        await tester.tap(restoreBtn);
        await tester.pumpAndSettle();
        expect(rc.restoreCalls, 1);

        final continueBtn = find.widgetWithText(FilledButton, 'Continue');
        await tester.ensureVisible(continueBtn);
        await tester.tap(continueBtn);
        await tester.pumpAndSettle();
        expect(rc.purchasedIds, ['yearly']);
        expect(rc.impressions, isEmpty);
      },
    );
  });
}

void _paywallPurchaseSourceTests() {
  group('FR-TRK-04/05 purchase source', () {
    testWidgets('FR-TRK-04: purchase passes the route source', (tester) async {
      final rc = _configuredRc();
      await _openPaywall(tester, rc: rc);

      final continueBtn = find.widgetWithText(FilledButton, 'Continue');
      await tester.ensureVisible(continueBtn);
      await tester.tap(continueBtn);
      await tester.pumpAndSettle();
      expect(rc.purchasedIds, ['yearly']);
      expect(rc.purchaseSources, [PaywallSource.home]);
    });

    testWidgets('FR-TRK-05 AC3: switch OFF purchases with no source', (
      tester,
    ) async {
      final rc = _configuredRc();
      final prefs = await freshPrefs({kPaywallStatsKey: false});
      await _openPaywall(tester, rc: rc, prefs: prefs);

      final continueBtn = find.widgetWithText(FilledButton, 'Continue');
      await tester.ensureVisible(continueBtn);
      await tester.tap(continueBtn);
      await tester.pumpAndSettle();
      expect(rc.purchasedIds, ['yearly']);
      expect(rc.purchaseSources, [null]);
    });
  });
}

void _paywallTrialLabelTests() {
  group('FPX-04d trial label from store data', () {
    testWidgets('shows N-day trial label from store days', (tester) async {
      final rc = FakeRevenueCatService(
        configured: true,
        offering: const PaywallOffering([
          PaywallPackage(
            id: 'weekly',
            kind: PlanKind.weekly,
            priceString: r'$1.99',
            trialDays: 3,
          ),
          PaywallPackage(
            id: 'yearly',
            kind: PlanKind.yearly,
            priceString: r'$19.99',
            trialDays: 7,
          ),
          PaywallPackage(
            id: 'lifetime',
            kind: PlanKind.lifetime,
            priceString: r'$39.99',
          ),
        ]),
      );
      await _openPaywall(tester, rc: rc);

      expect(find.text(r'3-day free trial, then $1.99/week'), findsOneWidget);
      expect(find.text(r'7-day free trial, then $19.99/year'), findsOneWidget);
      expect(find.text(r'$39.99 one-time'), findsNothing);
      expect(find.text(r'3-day free trial, then $19.99/year'), findsNothing);
    });

    testWidgets('shows generic trial label when period is not in days', (
      tester,
    ) async {
      final rc = FakeRevenueCatService(
        configured: true,
        offering: const PaywallOffering([
          PaywallPackage(
            id: 'weekly',
            kind: PlanKind.weekly,
            priceString: r'$1.99',
            hasFreeTrial: true,
          ),
          PaywallPackage(
            id: 'yearly',
            kind: PlanKind.yearly,
            priceString: r'$19.99',
            hasFreeTrial: true,
          ),
          PaywallPackage(
            id: 'lifetime',
            kind: PlanKind.lifetime,
            priceString: r'$39.99',
          ),
        ]),
      );
      await _openPaywall(tester, rc: rc);

      expect(find.text(r'Free trial, then $1.99/week'), findsOneWidget);
      expect(find.text(r'Free trial, then $19.99/year'), findsOneWidget);
      expect(find.textContaining('-day'), findsNothing);
    });

    testWidgets(
      'shows plain price and promises no trial when store offers none',
      (tester) async {
        final rc = FakeRevenueCatService(
          configured: true,
          offering: const PaywallOffering([
            PaywallPackage(
              id: 'weekly',
              kind: PlanKind.weekly,
              priceString: r'$1.99',
            ),
            PaywallPackage(
              id: 'yearly',
              kind: PlanKind.yearly,
              priceString: r'$19.99',
            ),
            PaywallPackage(
              id: 'lifetime',
              kind: PlanKind.lifetime,
              priceString: r'$39.99',
            ),
          ]),
        );
        await _openPaywall(tester, rc: rc);

        expect(find.text(r'$1.99/week'), findsOneWidget);
        expect(find.text(r'$19.99/year'), findsOneWidget);
        expect(find.text(r'$39.99 one-time'), findsNothing);
        expect(
          find.textContaining(RegExp('trial', caseSensitive: false)),
          findsNothing,
        );
        expect(find.widgetWithText(FilledButton, 'Continue'), findsOneWidget);
      },
    );

    testWidgets('uses singular and plural day forms in es and pt', (
      tester,
    ) async {
      const offering = PaywallOffering([
        PaywallPackage(
          id: 'weekly',
          kind: PlanKind.weekly,
          priceString: r'$1.99',
          trialDays: 1,
        ),
        PaywallPackage(
          id: 'yearly',
          kind: PlanKind.yearly,
          priceString: r'$19.99',
          trialDays: 3,
        ),
      ]);

      await pumpScreen(
        tester,
        const PaywallScreen(),
        revenueCat: FakeRevenueCatService(configured: true, offering: offering),
        locale: const Locale('es'),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(r'Prueba gratis de 1 día y luego $1.99/semana'),
        findsOneWidget,
      );
      expect(
        find.text(r'Prueba gratis de 3 días y luego $19.99/año'),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox());
      await pumpScreen(
        tester,
        const PaywallScreen(),
        revenueCat: FakeRevenueCatService(configured: true, offering: offering),
        locale: const Locale('pt'),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(r'Teste grátis de 1 dia, depois $1.99/semana'),
        findsOneWidget,
      );
      expect(
        find.text(r'Teste grátis de 3 dias, depois $19.99/ano'),
        findsOneWidget,
      );
    });
  });
}

class _PendingOfferingRevenueCat extends FakeRevenueCatService {
  _PendingOfferingRevenueCat(this.gate) : super(configured: true);

  final Completer<PaywallOffering?> gate;

  @override
  Future<PaywallOffering?> currentOffering() {
    offeringCalls++;
    return gate.future;
  }
}

class _GatedPurchaseRevenueCat extends FakeRevenueCatService {
  _GatedPurchaseRevenueCat(this.gate)
    : super(configured: true, offering: testOffering());

  final Completer<PurchaseResponse> gate;

  @override
  Future<PurchaseResponse> purchase(String packageId, {PaywallSource? source}) {
    purchasedIds.add(packageId);
    purchaseSources.add(source);
    return gate.future;
  }
}

void _paywallRestoreDialogTests() {
  group('FPX-04e: alreadyOwned, noEntitlement and unconfirmed dialogs', () {
    testWidgets(
      'alreadyOwned shows restore dialog, never auto-restores, and Close leaves restore unused',
      (tester) async {
        final rc = _configuredRc()
          ..purchaseResponse = const PurchaseResponse(
            outcome: PurchaseOutcome.alreadyOwned,
          );
        await _openPaywall(tester, rc: rc);

        final continueBtn = find.widgetWithText(FilledButton, 'Continue');
        await tester.ensureVisible(continueBtn);
        await tester.tap(continueBtn);
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('Already owned'), findsOneWidget);
        expect(
          find.text(
            'Your Google Play account already owns this plan. '
            'Tap Restore purchases to activate SnapCal Pro.',
          ),
          findsOneWidget,
        );
        expect(
          find.text("Couldn't complete the purchase. Try again."),
          findsNothing,
        );
        expect(rc.restoreCalls, 0);

        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Close'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsNothing);
        expect(find.byType(PaywallScreen), findsOneWidget);
        expect(rc.restoreCalls, 0);
      },
    );

    testWidgets(
      'alreadyOwned dialog Restore purchases runs restore and activates Pro',
      (tester) async {
        final rc = _configuredRc()
          ..purchaseResponse = const PurchaseResponse(
            outcome: PurchaseOutcome.alreadyOwned,
          )
          ..restoreResponse = RestoreResponse(
            outcome: RestoreOutcome.restored,
            status: ProStatus(
              isPro: true,
              checkedAt: DateTime.utc(2026, 11, 28),
              planId: 'snapcal_lifetime',
            ),
          );
        await _openPaywall(tester, rc: rc);

        final continueBtn = find.widgetWithText(FilledButton, 'Continue');
        await tester.ensureVisible(continueBtn);
        await tester.tap(continueBtn);
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        expect(rc.restoreCalls, 0);

        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Restore purchases'),
          ),
        );
        await tester.pumpAndSettle();

        expect(rc.restoreCalls, 1);
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.byType(PaywallScreen), findsNothing);

        await tester.tap(find.byTooltip('Settings'));
        await tester.pumpAndSettle();
        expect(find.text('SnapCal Pro active'), findsOneWidget);
      },
    );

    testWidgets(
      'noEntitlement shows payment-received dialog without "try again", never auto-restores, and Close leaves CTA usable without re-purchasing',
      (tester) async {
        final rc = _configuredRc()
          ..purchaseResponse = const PurchaseResponse(
            outcome: PurchaseOutcome.noEntitlement,
          );
        await _openPaywall(tester, rc: rc);

        final continueBtn = find.widgetWithText(FilledButton, 'Continue');
        await tester.ensureVisible(continueBtn);
        await tester.tap(continueBtn);
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('Purchase received'), findsOneWidget);
        expect(
          find.text(
            "Your payment went through, but SnapCal Pro isn't active yet. "
            'Tap Restore purchases to check your access, or wait a moment '
            'and check Settings.',
          ),
          findsOneWidget,
        );
        expect(
          find.text("Couldn't complete the purchase. Try again."),
          findsNothing,
        );
        final dialogTexts = tester
            .widgetList<Text>(
              find.descendant(
                of: find.byType(AlertDialog),
                matching: find.byType(Text),
              ),
            )
            .map((t) => (t.data ?? '').toLowerCase())
            .join(' ');
        expect(dialogTexts, isNot(contains('try again')));
        expect(rc.restoreCalls, 0);

        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Close'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsNothing);
        expect(find.byType(PaywallScreen), findsOneWidget);
        expect(rc.restoreCalls, 0);
        expect(rc.purchasedIds, ['yearly']);

        final cta = tester.widget<FilledButton>(continueBtn);
        expect(cta.onPressed, isNotNull);

        rc.purchaseResponse = const PurchaseResponse(
          outcome: PurchaseOutcome.cancelled,
        );
        await tester.tap(continueBtn);
        await tester.pumpAndSettle();
        expect(rc.purchasedIds, ['yearly', 'yearly']);
      },
    );

    testWidgets(
      'unconfirmed shows restore dialog without "try again" and runs restore only on tap',
      (tester) async {
        final rc = _configuredRc()
          ..purchaseResponse = const PurchaseResponse(
            outcome: PurchaseOutcome.unconfirmed,
          )
          ..restoreResponse = RestoreResponse(
            outcome: RestoreOutcome.restored,
            status: ProStatus(
              isPro: true,
              checkedAt: DateTime.utc(2026, 11, 28),
              planId: 'snapcal_yearly',
            ),
          );
        await _openPaywall(tester, rc: rc);

        final continueBtn = find.widgetWithText(FilledButton, 'Continue');
        await tester.ensureVisible(continueBtn);
        await tester.tap(continueBtn);
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('Purchase not confirmed'), findsOneWidget);
        expect(
          find.text(
            "We couldn't confirm your purchase. If you were charged, "
            "tap Restore purchases; you don't need to buy again.",
          ),
          findsOneWidget,
        );
        expect(
          find.text("Couldn't complete the purchase. Try again."),
          findsNothing,
        );
        final dialogTexts = tester
            .widgetList<Text>(
              find.descendant(
                of: find.byType(AlertDialog),
                matching: find.byType(Text),
              ),
            )
            .map((t) => (t.data ?? '').toLowerCase())
            .join(' ');
        expect(dialogTexts, isNot(contains('try again')));
        expect(rc.restoreCalls, 0);

        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Restore purchases'),
          ),
        );
        await tester.pumpAndSettle();

        expect(rc.restoreCalls, 1);
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.byType(PaywallScreen), findsNothing);
      },
    );

    testWidgets(
      'dialog Restore returning nothingFound shows status message and re-enables CTA',
      (tester) async {
        final rc = _configuredRc()
          ..purchaseResponse = const PurchaseResponse(
            outcome: PurchaseOutcome.noEntitlement,
          )
          ..restoreResponse = const RestoreResponse(
            outcome: RestoreOutcome.nothingFound,
          );
        await _openPaywall(tester, rc: rc);

        final continueBtn = find.widgetWithText(FilledButton, 'Continue');
        await tester.ensureVisible(continueBtn);
        await tester.tap(continueBtn);
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        expect(rc.restoreCalls, 0);

        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Restore purchases'),
          ),
        );
        await tester.pumpAndSettle();

        expect(rc.restoreCalls, 1);
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.text('No purchases found'), findsOneWidget);
        expect(tester.widget<FilledButton>(continueBtn).onPressed, isNotNull);
      },
    );

    testWidgets(
      'dialog Restore returning failed shows status message and re-enables CTA',
      (tester) async {
        final rc = _configuredRc()
          ..purchaseResponse = const PurchaseResponse(
            outcome: PurchaseOutcome.alreadyOwned,
          )
          ..restoreResponse = const RestoreResponse(
            outcome: RestoreOutcome.failed,
          );
        await _openPaywall(tester, rc: rc);

        final continueBtn = find.widgetWithText(FilledButton, 'Continue');
        await tester.ensureVisible(continueBtn);
        await tester.tap(continueBtn);
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        expect(rc.restoreCalls, 0);

        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Restore purchases'),
          ),
        );
        await tester.pumpAndSettle();

        expect(rc.restoreCalls, 1);
        expect(find.byType(AlertDialog), findsNothing);
        expect(
          find.text(
            "Couldn't restore purchases. Check your connection and try again.",
          ),
          findsOneWidget,
        );
        expect(tester.widget<FilledButton>(continueBtn).onPressed, isNotNull);
      },
    );

    testWidgets(
      'dismissing restore dialog via barrier tap does not restore and re-enables CTA',
      (tester) async {
        final rc = _configuredRc()
          ..purchaseResponse = const PurchaseResponse(
            outcome: PurchaseOutcome.unconfirmed,
          );
        await _openPaywall(tester, rc: rc);

        final continueBtn = find.widgetWithText(FilledButton, 'Continue');
        await tester.ensureVisible(continueBtn);
        await tester.tap(continueBtn);
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        expect(rc.restoreCalls, 0);

        // Tap outside the centered AlertDialog on the modal barrier.
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsNothing);
        expect(find.byType(PaywallScreen), findsOneWidget);
        expect(rc.restoreCalls, 0);
        expect(tester.widget<FilledButton>(continueBtn).onPressed, isNotNull);
      },
    );

    testWidgets(
      'dismissing restore dialog via hardware Back does not restore and re-enables CTA',
      (tester) async {
        final rc = _configuredRc()
          ..purchaseResponse = const PurchaseResponse(
            outcome: PurchaseOutcome.alreadyOwned,
          );
        await _openPaywall(tester, rc: rc);

        final continueBtn = find.widgetWithText(FilledButton, 'Continue');
        await tester.ensureVisible(continueBtn);
        await tester.tap(continueBtn);
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        expect(rc.restoreCalls, 0);

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsNothing);
        expect(find.byType(PaywallScreen), findsOneWidget);
        expect(rc.restoreCalls, 0);
        expect(tester.widget<FilledButton>(continueBtn).onPressed, isNotNull);
      },
    );
  });
}
