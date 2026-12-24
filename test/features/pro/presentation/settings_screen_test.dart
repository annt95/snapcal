import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/features/food_search/domain/food_row.dart';
import 'package:snapcal/features/food_search/domain/food_search.dart';
import 'package:snapcal/features/food_search/domain/food_source.dart';
import 'package:snapcal/features/food_search/presentation/food_search_providers.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/features/pro/data/revenuecat_service.dart';
import 'package:snapcal/features/pro/domain/entitlement.dart';
import 'package:snapcal/features/pro/domain/paywall_source.dart';
import 'package:snapcal/features/pro/presentation/paywall_screen.dart';
import 'package:snapcal/features/pro/presentation/privacy_screen.dart';
import 'package:snapcal/features/pro/presentation/settings_screen.dart';

import '../../../helpers/fakes.dart';

void main() {
  testWidgets(
    'FR-SET-01: free user sees Free plan, Upgrade opens paywall, version shown',
    (tester) async {
      await pumpApp(tester);
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();

      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(find.text('Free plan'), findsOneWidget);
      expect(find.text('Upgrade to SnapCal Pro'), findsOneWidget);
      // The statistics switch pushes the About rows below the first screen.
      await tester.scrollUntilVisible(find.text('Version'), 200);
      expect(find.text('Version'), findsOneWidget);
      expect(find.text(kAppVersion), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Upgrade to SnapCal Pro'),
        -200,
      );
      await tester.tap(find.text('Upgrade to SnapCal Pro'));
      await tester.pumpAndSettle();
      expect(find.byType(PaywallScreen), findsOneWidget);
      expectPaywallFrom(tester, PaywallSource.settings);
    },
  );

  testWidgets('FR-SET-01: Pro subscriber sees plan and renewal date', (
    tester,
  ) async {
    final status = ProStatus(
      isPro: true,
      expiresAt: DateTime.utc(2027, 6, 15),
      checkedAt: DateTime.utc(2026, 11, 28),
      planId: 'snapcal_yearly',
      willRenew: true,
    );
    final prefs = await freshPrefs({kProStatusKey: status.toJsonString()});
    await pumpApp(tester, prefs: prefs);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('SnapCal Pro active'), findsOneWidget);
    expect(find.text('Plan: snapcal_yearly'), findsOneWidget);
    expect(find.textContaining('Renews on'), findsOneWidget);
    expect(find.text('Upgrade to SnapCal Pro'), findsNothing);
  });

  testWidgets('FR-SET-01: lifetime Pro shows Lifetime access', (tester) async {
    final status = ProStatus(
      isPro: true,
      checkedAt: DateTime.utc(2026, 11, 28),
      planId: 'snapcal_lifetime',
    );
    final prefs = await freshPrefs({kProStatusKey: status.toJsonString()});
    await pumpApp(tester, prefs: prefs);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('SnapCal Pro active'), findsOneWidget);
    expect(find.text('Lifetime access'), findsOneWidget);
  });

  testWidgets('Settings: Privacy policy and Restore purchases work', (
    tester,
  ) async {
    final rc = FakeRevenueCatService(configured: true)
      ..restoreResponse = const RestoreResponse(
        outcome: RestoreOutcome.nothingFound,
      );
    await pumpApp(tester, revenueCat: rc);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Restore purchases'));
    await tester.pumpAndSettle();
    expect(find.text('No purchases found'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Privacy policy'), 200);
    // Clear the "No purchases found" snackbar that covers the bottom edge.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -150));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Privacy policy'));
    await tester.pumpAndSettle();
    expect(find.byType(PrivacyScreen), findsOneWidget);
  });

  testWidgets('a failed hide-numbers write reverts and tells the user', (
    tester,
  ) async {
    final prefs = await freshPrefs();
    await pumpApp(
      tester,
      prefs: prefs,
      overrides: [appPrefsProvider.overrideWithValue(_FailingHidePrefs(prefs))],
    );
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    final hide = find.widgetWithText(SwitchListTile, 'Hide calorie numbers');
    await tester.scrollUntilVisible(hide, 200);
    await tester.tap(hide);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(hide).value, isFalse);
    expect(find.text('Could not save the setting. Try again.'), findsOneWidget);
  });

  testWidgets('text scale 2.0 does not overflow settings', (tester) async {
    await pumpApp(tester, textScale: 2.0);
    await tapHomeAction(tester, find.byTooltip('Settings'), 'Settings');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'FR-TRK-05 AC1: switch shows above Privacy policy with the explanation, ON by default',
    (tester) async {
      await pumpApp(tester);
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();

      final title = find.text('Pro screen statistics');
      await tester.scrollUntilVisible(find.text('Privacy policy'), 200);
      expect(title, findsOneWidget);
      expect(
        find.textContaining('Tells RevenueCat when the Pro screen'),
        findsOneWidget,
      );
      expect(tester.widget<SwitchListTile>(_statsSwitch).value, isTrue);
      expect(
        tester.getTopLeft(title).dy,
        lessThan(tester.getTopLeft(find.text('Privacy policy')).dy),
      );
    },
  );

  testWidgets('FR-TRK-05 AC2: toggling persists to prefs', (tester) async {
    final prefs = await freshPrefs();
    await pumpApp(tester, prefs: prefs);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(_statsSwitch, 200);
    // The SNC-11 rows above it push the switch to the very edge of the view.
    await tester.ensureVisible(_statsSwitch);
    await tester.pumpAndSettle();
    await tester.tap(_statsSwitch);
    await tester.pumpAndSettle();
    expect(prefs.getBool(kPaywallStatsKey), isFalse);
    expect(tester.widget<SwitchListTile>(_statsSwitch).value, isFalse);

    // Same stored value, fresh app: the switch is still off.
    await tester.pumpWidget(const SizedBox());
    await pumpApp(tester, prefs: prefs);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(_statsSwitch, 200);
    expect(tester.widget<SwitchListTile>(_statsSwitch).value, isFalse);
  });

  testWidgets('security: a corrupt stored switch value still renders, as OFF', (
    tester,
  ) async {
    final prefs = await freshPrefs({kPaywallStatsKey: 'yes'});
    await pumpApp(tester, prefs: prefs);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(_statsSwitch, 200);
    expect(tester.widget<SwitchListTile>(_statsSwitch).value, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('food data sources cites exactly the sources that have rows', (
    tester,
  ) async {
    IndexedFood row(FoodSource source) => IndexedFood(
      FoodRow(
        id: '${source.prefix}1',
        names: const {'en': 'x'},
        kcal: NutrientRange.zero,
        protein: NutrientRange.zero,
        fat: NutrientRange.zero,
        carbs: NutrientRange.zero,
      ),
    );
    for (final foods in [
      [for (final source in kFoodSources) row(source)],
      <IndexedFood>[],
      // No approved dish yet: the two tables only.
      [row(kUsdaSource), row(kTacoSource)],
    ]) {
      await pumpApp(
        tester,
        overrides: [foodTableProvider.overrideWith((ref) async => foods)],
      );
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Food data sources'), 200);
      await tester.tap(find.text('Food data sources'));
      await tester.pumpAndSettle();
      for (final source in kFoodSources) {
        expect(
          find.text(source.citation ?? 'Calculated from a typical recipe'),
          foods.any((f) => f.row.id.startsWith(source.prefix))
              ? findsOneWidget
              : findsNothing,
        );
      }
      expect(find.textContaining('do not endorse'), findsOneWidget);
      // A fresh app for the next round.
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}

/// The paywall-statistics switch; Settings also has the hide-numbers switch.
final _statsSwitch = find.widgetWithText(
  SwitchListTile,
  'Pro screen statistics',
);

class _FailingHidePrefs extends AppPrefs {
  const _FailingHidePrefs(super.prefs);

  @override
  Future<bool> setHideNumbers(bool value) async => false;
}
