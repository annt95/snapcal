import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/features/estimate/presentation/meal_result_screen.dart';
import 'package:snapcal/features/history/presentation/history_screen.dart';
import 'package:snapcal/features/history/presentation/week_bar_chart.dart';
import 'package:snapcal/features/meal_log/domain/meal_entry.dart';
import 'package:snapcal/features/meal_log/presentation/meal_log_controller.dart';

import '../../../helpers/fakes.dart';

MealEntry entryOn(String id, String dateKey) => MealEntry(
  id: id,
  eatenAt: DateTime.utc(2026, 12, 20, 12),
  dateKey: dateKey,
  meal: ScriptedMealEstimator.meal(),
  updatedAt: DateTime.utc(2026, 12, 20, 12),
);

List<String> allText(WidgetTester tester) => [
  for (final t in tester.widgetList<Text>(find.byType(Text)))
    t.data ?? t.textSpan?.toPlainText() ?? '',
];

final _figure = RegExp(r'\d\s*(kcal|g)\b');

WeekChartPainter chartPainter(WidgetTester tester) {
  final paint = tester.widget<CustomPaint>(
    find.descendant(
      of: find.byType(WeekBarChart),
      matching: find.byType(CustomPaint),
    ),
  );
  return paint.painter! as WeekChartPainter;
}

void main() {
  late FakeMealLogStore store;
  late List<Override> clock;

  setUp(() {
    store = FakeMealLogStore();
    // Sunday 2026-12-20: its week is Mon 14 - Sun 20 December.
    clock = [
      mealLogClockProvider.overrideWithValue(() => DateTime(2026, 12, 20, 12)),
    ];
    store.entries.addAll([
      entryOn('a', '2026-12-20'),
      entryOn('b', '2026-12-18'),
      entryOn('c', '2026-12-18'),
      entryOn('old', '2026-12-10'),
    ]);
  });

  Future<void> openHistory(
    WidgetTester tester, {
    bool hidden = false,
    double textScale = 1.0,
    Brightness brightness = Brightness.light,
  }) async {
    final prefs = await freshPrefs({if (hidden) kHideNumbersKey: true});
    await pumpApp(
      tester,
      mealLog: store,
      prefs: prefs,
      overrides: clock,
      textScale: textScale,
      brightness: brightness,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('History'));
    await tester.pumpAndSettle();
  }

  testWidgets('Home opens History with the week, chart and day list', (
    tester,
  ) async {
    await openHistory(tester);
    expect(find.byType(HistoryScreen), findsOneWidget);
    expect(find.byType(WeekBarChart), findsOneWidget);
    expect(find.text('Estimate'), findsOneWidget);
    expect(find.text('Estimates by day'), findsOneWidget);
    // Days with meals show a range; an empty day says so.
    expect(find.textContaining('1,080–1,640 kcal'), findsOneWidget);
    expect(find.textContaining('540–820 kcal'), findsOneWidget);
    expect(find.textContaining('No meals yet'), findsWidgets);
    // Older week is not in this one.
    expect(find.textContaining('Dec 10'), findsNothing);
  });

  testWidgets('chart paints bars at the middle of each range', (tester) async {
    await openHistory(tester);
    final bars = chartPainter(tester).bars;
    expect(bars, hasLength(7));
    expect(bars.where((b) => b.hasData), hasLength(2));
    final fri = bars[4];
    expect(fri.mid, 1360);
    expect(fri.low, 1080);
    expect(fri.high, 1640);
    expect(tester.takeException(), isNull);
  });

  testWidgets('chart uses neutral, value-independent colours', (tester) async {
    await openHistory(tester);
    final p = chartPainter(tester);
    final scheme = Theme.of(
      tester.element(find.byType(WeekBarChart)),
    ).colorScheme;
    expect(p.barColor, scheme.secondaryContainer);
    expect(p.rangeColor, scheme.onSurface);
    expect(p.gridColor, scheme.outlineVariant);
  });

  testWidgets('screen reader labels carry the range and the estimate word', (
    tester,
  ) async {
    await openHistory(tester);
    final labels = chartPainter(tester)
        .semanticsBuilder(const Size(350, 140))
        .map((s) => s.properties.label!)
        .toList();
    expect(labels, hasLength(7));
    expect(labels[4], 'Friday: 1,080–1,640 kcal, estimate');
    expect(labels[0], 'Monday: no meals');
  });

  testWidgets('hidden numbers: no digit in chart labels, no figure on screen', (
    tester,
  ) async {
    await openHistory(tester, hidden: true);
    final labels = chartPainter(tester)
        .semanticsBuilder(const Size(350, 140))
        .map((s) => s.properties.label!)
        .toList();
    expect(labels[4], 'Friday: meals logged');
    expect(labels.any((s) => RegExp(r'\d').hasMatch(s)), isFalse);
    expect(allText(tester).where(_figure.hasMatch), isEmpty);
    // The chart is still there, and a day still opens.
    expect(find.byType(WeekBarChart), findsOneWidget);
    expect(find.text('2 meals'), findsOneWidget);
  });

  testWidgets('earlier week shows older days; later week is off at today', (
    tester,
  ) async {
    await openHistory(tester);
    final next = find.widgetWithIcon(IconButton, Icons.chevron_right);
    expect(tester.widget<IconButton>(next).onPressed, isNull);
    await tester.tap(find.byTooltip('Earlier week'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Dec 7'), findsWidgets);
    expect(find.textContaining('Thu, Dec 10'), findsOneWidget);
    expect(find.textContaining('540–820 kcal'), findsOneWidget);
    expect(tester.widget<IconButton>(next).onPressed, isNotNull);
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.textContaining('Thu, Dec 10'), findsNothing);
  });

  testWidgets('a day opens its meals, and a meal can be deleted', (
    tester,
  ) async {
    await openHistory(tester);
    await tester.tap(find.textContaining('Fri, Dec 18'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Phở bò'), findsNWidgets(2));
    await tester.tap(find.textContaining('Phở bò').first);
    await tester.pumpAndSettle();
    expect(find.byType(MealEntryScreen), findsOneWidget);
    tester.view.physicalSize = const Size(360, 2400);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(store.entries.where((e) => e.dateKey == '2026-12-18'), hasLength(1));
    // Back on the day, with one meal left.
    expect(find.byType(MealEntryScreen), findsNothing);
    expect(find.textContaining('Phở bò'), findsOneWidget);
  });

  testWidgets('an older meal opens from a past week and can be edited', (
    tester,
  ) async {
    await openHistory(tester);
    await tester.tap(find.byTooltip('Earlier week'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Thu, Dec 10'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Phở bò').first);
    await tester.pumpAndSettle();
    expect(find.byType(MealEntryScreen), findsOneWidget);
    expect(find.text('Total (estimate)'), findsOneWidget);
  });

  testWidgets('text scale 2.0 and dark theme lay out without overflow', (
    tester,
  ) async {
    await openHistory(tester, textScale: 2.0, brightness: Brightness.dark);
    tester.view.physicalSize = const Size(360, 2400);
    await tester.pumpAndSettle();
    expect(find.byType(WeekBarChart), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a read failure says so, with no chart', (tester) async {
    final prefs = await freshPrefs();
    await pumpApp(tester, mealLog: store, prefs: prefs, overrides: clock);
    await tester.pumpAndSettle();
    store.failNextRead = true;
    await tester.tap(find.byTooltip('History'));
    await tester.pumpAndSettle();
    expect(find.text("Couldn't load your log."), findsWidgets);
    expect(find.byType(WeekBarChart), findsNothing);
  });
}
