import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/features/estimate/presentation/meal_result_screen.dart';
import 'package:snapcal/features/meal_log/domain/meal_entry.dart';
import 'package:snapcal/features/meal_log/presentation/meal_log_controller.dart';
import 'package:snapcal/features/summary/domain/daily_summary.dart';
import 'package:snapcal/features/summary/presentation/today_card.dart';

import '../../../helpers/fakes.dart';

MealEntry entryOn(String id, String dateKey) => MealEntry(
  id: id,
  eatenAt: DateTime.utc(2026, 12, 20, 12),
  dateKey: dateKey,
  meal: ScriptedMealEstimator.meal(),
  updatedAt: DateTime.utc(2026, 12, 20, 12),
);

/// Every visible string on screen.
List<String> allText(WidgetTester tester) => [
  for (final t in tester.widgetList<Text>(find.byType(Text)))
    t.data ?? t.textSpan?.toPlainText() ?? '',
];

/// A calorie or macro figure: a digit followed by kcal or g.
final _figure = RegExp(r'\d\s*(kcal|g)\b');

/// A full trip to the background and back, in the order Android reports it.
void backgroundAndBack(WidgetTester tester) {
  for (final s in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(s);
  }
}

void main() {
  late FakeMealLogStore store;
  late DateTime now;
  late List<Override> clock;

  setUp(() {
    store = FakeMealLogStore();
    now = DateTime(2026, 12, 20, 12);
    clock = [mealLogClockProvider.overrideWithValue(() => now)];
  });

  testWidgets('Home shows today\'s totals as ranges with the estimate label', (
    tester,
  ) async {
    store.entries.addAll([
      entryOn('a', '2026-12-20'),
      entryOn('b', '2026-12-20'),
      entryOn('old', '2026-12-19'),
    ]);
    await pumpApp(tester, mealLog: store, overrides: clock);
    await tester.pumpAndSettle();
    expect(find.text('Today (estimate)'), findsOneWidget);
    expect(find.text('Estimate'), findsOneWidget);
    expect(find.text('2 meals'), findsOneWidget);
    // Twice the 540-820 kcal meal, as a range and never a single number.
    expect(find.text('1,080–1,640 kcal'), findsOneWidget);
    expect(find.textContaining('Protein'), findsOneWidget);
    expect(find.text('No meals yet'), findsNothing);
  });

  testWidgets('an empty day says so and shows no calorie figure', (
    tester,
  ) async {
    await pumpApp(tester, mealLog: store, overrides: clock);
    await tester.pumpAndSettle();
    expect(find.text('Today (estimate)'), findsOneWidget);
    expect(find.text('No meals yet'), findsOneWidget);
    expect(allText(tester).where(_figure.hasMatch), isEmpty);
  });

  testWidgets('Settings switch hides numbers on Home and survives restart', (
    tester,
  ) async {
    store.entries.add(entryOn('a', '2026-12-20'));
    final prefs = await freshPrefs();
    await pumpApp(tester, mealLog: store, prefs: prefs, overrides: clock);
    await tester.pumpAndSettle();
    expect(allText(tester).where(_figure.hasMatch), isNotEmpty);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Your log'), findsOneWidget);
    await tester.tap(find.text('Hide calorie numbers'));
    await tester.pumpAndSettle();
    expect(prefs.getBool(kHideNumbersKey), isTrue);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('1 meal'), findsOneWidget);
    expect(allText(tester).where(_figure.hasMatch), isEmpty);
    expect(find.textContaining('Phở bò'), findsOneWidget);

    // A fresh start with the same stored value is still hidden.
    await tester.pumpWidget(const SizedBox());
    await pumpApp(tester, mealLog: store, prefs: prefs, overrides: clock);
    await tester.pumpAndSettle();
    expect(allText(tester).where(_figure.hasMatch), isEmpty);
  });

  testWidgets('hidden mode shows no figure on Home, the log or a meal', (
    tester,
  ) async {
    store.entries.addAll([
      entryOn('a', '2026-12-20'),
      entryOn('b', '2026-12-20'),
    ]);
    final prefs = await freshPrefs({kHideNumbersKey: true});
    await pumpApp(tester, mealLog: store, prefs: prefs, overrides: clock);
    tester.view.physicalSize = const Size(360, 2400);
    await tester.pumpAndSettle();
    expect(find.text('2 meals'), findsOneWidget);
    expect(allText(tester).where(_figure.hasMatch), isEmpty);
    expect(find.textContaining('Protein'), findsNothing);

    await tester.tap(find.textContaining('Phở bò').first);
    await tester.pumpAndSettle();
    expect(find.byType(MealEntryScreen), findsOneWidget);
    expect(find.text('Estimate'), findsWidgets);
    expect(find.textContaining('Phở bò'), findsWidgets);
    expect(allText(tester).where(_figure.hasMatch), isEmpty);
    expect(find.textContaining('Protein'), findsNothing);
  });

  testWidgets('a new estimate\'s result screen hides figures too', (
    tester,
  ) async {
    final prefs = await freshPrefs({kHideNumbersKey: true});
    final picker = FakePickerService()..result = '/cache/meal.jpg';
    await pumpApp(tester, picker: picker, prefs: prefs, overrides: clock);
    tester.view.physicalSize = const Size(360, 2400);
    await tester.tap(find.text('Snap a meal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose from gallery'));
    await tester.pumpAndSettle();
    expect(find.byType(MealResultScreen), findsOneWidget);
    expect(find.text('Total (estimate)'), findsOneWidget);
    expect(allText(tester).where(_figure.hasMatch), isEmpty);
  });

  group('TodayCard style', () {
    Future<TextStyle?> targetStyle(
      WidgetTester tester,
      int target,
      int kcalHigh,
    ) async {
      final summary = summarise([entryOn('a', '2026-12-20')], '2026-12-20');
      expect(kcalHigh, greaterThan(0));
      await pumpScreen(
        tester,
        Scaffold(
          body: TodayCard(summary: summary, targetKcal: target),
        ),
      );
      final text = tester.widget<Text>(find.textContaining('Your target:'));
      return text.style;
    }

    testWidgets('a target above or below the range looks the same, neutral', (
      tester,
    ) async {
      // The day's range is 540-820 kcal: 500 is below it, 2000 is far above.
      final below = await targetStyle(tester, 500, 820);
      final onSurface = Theme.of(
        tester.element(find.byType(TodayCard)),
      ).colorScheme.onSurface;
      expect(below?.color, onSurface);
      final above = await targetStyle(tester, 2000, 820);
      expect(above?.color, onSurface);
      expect(above?.fontWeight, below?.fontWeight);
      final total = tester.widget<Text>(find.text('540–820 kcal'));
      expect(total.style?.color, onSurface);
    });

    testWidgets('no target means no target line', (tester) async {
      await pumpScreen(
        tester,
        Scaffold(
          body: TodayCard(
            summary: summarise([entryOn('a', '2026-12-20')], '2026-12-20'),
          ),
        ),
      );
      expect(find.textContaining('Your target'), findsNothing);
    });

    testWidgets('hidden mode hides the target number as well', (tester) async {
      final prefs = await freshPrefs({kHideNumbersKey: true});
      await pumpScreen(
        tester,
        const Scaffold(
          body: TodayCard(
            summary: DailySummary(
              mealCount: 0,
              mealsWithMacros: 0,
              totals: NutrientTotals(
                kcal: NutrientRange.zero,
                protein: NutrientRange.zero,
                carbs: NutrientRange.zero,
                fat: NutrientRange.zero,
              ),
            ),
            targetKcal: 1800,
          ),
        ),
        prefs: prefs,
      );
      expect(find.textContaining('Your target'), findsNothing);
      expect(find.textContaining('1,800'), findsNothing);
    });
  });

  group('the day on screen follows the device date', () {
    testWidgets('returning to the app after midnight starts the new day', (
      tester,
    ) async {
      store.entries.add(entryOn('a', '2026-12-20'));
      await pumpApp(tester, mealLog: store, overrides: clock);
      await tester.pumpAndSettle();
      expect(find.text('1 meal'), findsOneWidget);

      now = DateTime(2026, 12, 21, 7);
      backgroundAndBack(tester);
      await tester.pumpAndSettle();
      expect(find.text('No meals yet'), findsOneWidget);
      expect(find.textContaining('Phở bò'), findsNothing);
    });

    testWidgets('midnight passing while the app is open starts the new day', (
      tester,
    ) async {
      now = DateTime(2026, 12, 20, 23, 59, 30);
      store.entries.add(entryOn('a', '2026-12-20'));
      await pumpApp(tester, mealLog: store, overrides: clock);
      await tester.pumpAndSettle();
      expect(find.text('1 meal'), findsOneWidget);

      now = DateTime(2026, 12, 21, 0, 0, 5);
      await tester.pump(const Duration(seconds: 36));
      await tester.pumpAndSettle();
      expect(find.text('No meals yet'), findsOneWidget);
    });

    testWidgets('resuming on the same day changes nothing', (tester) async {
      store.entries.add(entryOn('a', '2026-12-20'));
      await pumpApp(tester, mealLog: store, overrides: clock);
      await tester.pumpAndSettle();
      backgroundAndBack(tester);
      await tester.pumpAndSettle();
      expect(find.text('1 meal'), findsOneWidget);
    });
  });
}
