import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:snapcal/core/router.dart';
import 'package:snapcal/features/history/presentation/history_day_screen.dart';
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
    await tapHomeAction(tester, find.byTooltip('History'), 'History');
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

  GoRouter router(WidgetTester tester) => ProviderScope.containerOf(
    tester.element(find.byType(MaterialApp)),
  ).read(routerProvider);

  testWidgets('QA: bad or hostile day keys go to History, not a crash', (
    tester,
  ) async {
    await openHistory(tester);
    for (final path in [
      '/history/day/2026-02-30',
      '/history/day/2026-13-01',
      '/history/day/2026-12',
      '/history/day/..%2F..%2Fsecret',
      '/history/day/%2E%2E%5Cshared_prefs',
      '/history/day/2026-12-18%0A',
      '/history/day/%00',
    ]) {
      router(tester).go(path);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: path);
      expect(find.byType(HistoryDayScreen), findsNothing, reason: path);
      expect(find.byType(HistoryScreen), findsOneWidget, reason: path);
    }
  });

  testWidgets('QA: a bad ?d= or an unknown entry leaves the meal screen', (
    tester,
  ) async {
    await openHistory(tester);
    for (final path in [
      '/meal/entry/old?d=..%2F..%2Fx',
      '/meal/entry/old?d=2026-02-30',
      '/meal/entry/old?d=2026-12-11',
      '/meal/entry/nope?d=2026-12-10',
      '/meal/entry/old?d=9999-12-31',
    ]) {
      router(tester).go(path);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: path);
      expect(find.byType(MealEntryScreen), findsNothing, reason: path);
    }
  });

  testWidgets('QA: saving an older meal refreshes the day and the week', (
    tester,
  ) async {
    await openHistory(tester);
    await tester.tap(find.byTooltip('Earlier week'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Thu, Dec 10'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Phở bò').first);
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(360, 2400);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Large').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    final saved = store.entries.singleWhere((e) => e.id == 'old');
    expect(saved.dateKey, '2026-12-10');
    expect(saved.meal.totals.kcal.high, greaterThan(820));
    expect(find.byType(MealEntryScreen), findsNothing);
    expect(find.textContaining('540–820 kcal'), findsNothing);
    router(tester).pop();
    await tester.pumpAndSettle();
    // The week view is rebuilt from the re-read month.
    expect(find.textContaining('540–820 kcal'), findsNothing);
  });

  testWidgets('QA: hidden numbers, no figure on the day screen either', (
    tester,
  ) async {
    await openHistory(tester, hidden: true);
    await tester.tap(find.textContaining('Fri, Dec 18'));
    await tester.pumpAndSettle();
    expect(find.byType(HistoryDayScreen), findsOneWidget);
    expect(allText(tester).where(_figure.hasMatch), isEmpty);
    expect(find.bySemanticsLabel(RegExp(r'kcal|\d\s*g\b')), findsNothing);
  });

  for (final code in ['vi', 'id', 'es', 'pt']) {
    testWidgets('QA: $code day screen at text scale 2.0 does not overflow', (
      tester,
    ) async {
      await pumpApp(
        tester,
        mealLog: store,
        overrides: clock,
        locale: Locale(code),
        textScale: 2.0,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      router(tester).go('/history/day/2026-12-18');
      await tester.pumpAndSettle();
      expect(find.byType(HistoryDayScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a failed read is retried on the next visit', (tester) async {
    final prefs = await freshPrefs();
    await pumpApp(tester, mealLog: store, prefs: prefs, overrides: clock);
    await tester.pumpAndSettle();
    store.failNextRead = true;
    await tester.tap(find.byTooltip('History'));
    await tester.pumpAndSettle();
    expect(find.byType(WeekBarChart), findsNothing);
    router(tester).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('History'));
    await tester.pumpAndSettle();
    expect(find.byType(WeekBarChart), findsOneWidget);
    expect(find.text("Couldn't load your log."), findsNothing);
  });

  testWidgets('future days are not called empty, and are not listed', (
    tester,
  ) async {
    // Wednesday: Thursday to Sunday are still to come.
    clock = [
      mealLogClockProvider.overrideWithValue(() => DateTime(2026, 12, 16, 12)),
    ];
    store.entries.clear();
    await openHistory(tester);
    final labels = chartPainter(tester)
        .semanticsBuilder(const Size(350, 140))
        .map((s) => s.properties.label!)
        .toList();
    expect(labels[2], 'Wednesday: no meals');
    expect(labels.sublist(3), ['Thursday', 'Friday', 'Saturday', 'Sunday']);
    tester.view.physicalSize = const Size(360, 2400);
    await tester.pumpAndSettle();
    expect(find.textContaining('Wed, Dec 16'), findsOneWidget);
    expect(find.textContaining('Thu, Dec 17'), findsNothing);
  });

  testWidgets('a future-dated meal that is charted is also listed', (
    tester,
  ) async {
    // Logged on the 18th, then the device moved back to the 16th.
    clock = [
      mealLogClockProvider.overrideWithValue(() => DateTime(2026, 12, 16, 12)),
    ];
    await openHistory(tester);
    expect(chartPainter(tester).bars[4].hasData, isTrue);
    tester.view.physicalSize = const Size(360, 2400);
    await tester.pumpAndSettle();
    expect(find.textContaining('Thu, Dec 17'), findsNothing);
    await tester.tap(find.textContaining('Fri, Dec 18'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Phở bò'), findsNWidgets(2));
  });

  for (final width in [320.0, 360.0]) {
    for (final code in ['en', 'vi', 'id', 'es', 'pt']) {
      testWidgets(
        '$code History, ${width.toInt()} px, scale 2.0: no overflow',
        (tester) async {
          await pumpApp(
            tester,
            mealLog: store,
            overrides: clock,
            locale: Locale(code),
            textScale: 2.0,
          );
          tester.view.physicalSize = Size(width, 640);
          await tester.pumpAndSettle();
          router(tester).go('/history');
          await tester.pumpAndSettle();
          expect(find.byType(WeekBarChart), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.drag(find.byType(ListView), const Offset(0, -3000));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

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
