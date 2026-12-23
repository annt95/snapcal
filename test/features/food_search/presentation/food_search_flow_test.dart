import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/features/food_search/domain/food_row.dart';
import 'package:snapcal/features/food_search/domain/food_search.dart';
import 'package:snapcal/features/food_search/presentation/food_search_providers.dart';
import 'package:snapcal/features/food_search/presentation/food_search_screen.dart';
import 'package:snapcal/features/home/presentation/home_screen.dart';
import 'package:snapcal/features/meal_log/presentation/manual_entry_screen.dart';

import '../../../helpers/fakes.dart';

// The real loader spawns an isolate, which never answers in a widget test's
// fake time; the loader has its own test.
final _table = [
  for (final line in [
    'u56205001\tRice, white, cooked\t\t\t\t\t129.0\t2.7\t0.3\t28.0'
        '\ttyp:122|cup:158',
    'u56205002\tRice, brown, cooked with a very long name that has to wrap\t'
        '\t\t\t\t123.0\t2.7\t1.0\t25.6\t',
  ])
    IndexedFood(parseFoodRow(line)),
];

Override _loads([List<IndexedFood>? foods]) =>
    foodTableProvider.overrideWith((ref) async => foods ?? _table);

Future<void> _openSearch(
  WidgetTester tester, [
  String label = 'Search foods',
]) async {
  await tester.scrollUntilVisible(find.text(label), 100);
  await tester.ensureVisible(find.text(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
  expect(find.byType(FoodSearchScreen), findsOneWidget);
}

Future<void> _search(WidgetTester tester, String query) async {
  await tester.enterText(find.byType(TextField), query);
  // The debounce.
  await tester.pump(const Duration(milliseconds: 200));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

String _grams(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField).last).controller!.text;

void main() {
  testWidgets('Home, search, chip, save: the meal is on Home as an estimate, '
      'and no scan is used', (tester) async {
    final store = FakeMealLogStore();
    final estimator = ScriptedMealEstimator();
    await pumpApp(
      tester,
      mealLog: store,
      estimator: estimator,
      overrides: [_loads()],
    );
    await _openSearch(tester);
    await _search(tester, 'rice whi');
    // No calories on a result row.
    expect(find.textContaining('kcal'), findsNothing);
    await _tap(tester, find.text('Rice, white, cooked'));

    expect(_grams(tester), '122');
    expect(find.text('USDA FNDDS 2021-2023'), findsOneWidget);
    expect(find.text('Estimate'), findsOneWidget);
    expect(find.text('120–190 kcal'), findsOneWidget);
    expect(find.text('Estimates only. Not medical advice.'), findsOneWidget);
    await _tap(tester, find.text('1 cup (158 g)'));
    expect(_grams(tester), '158');
    expect(find.text('160–250 kcal'), findsOneWidget);
    await _tap(tester, find.text('Save to log'));

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(FoodSearchScreen), findsNothing);
    final meal = store.entries.single.meal;
    expect(meal.source, MealSource.foodTable);
    expect(meal.items.single.name, 'Rice, white, cooked');
    expect(meal.items.single.kcal, const NutrientRange(160, 250));
    expect(find.text('Rice, white, cooked'), findsOneWidget);
    expect(find.text('2 free AI scans left today'), findsOneWidget);
    expect(estimator.photos, isEmpty);

    await _tap(tester, find.text('Rice, white, cooked'));
    expect(find.text('Estimate'), findsOneWidget);
    expect(find.text('Set grams'), findsOneWidget);
  });

  testWidgets('grams outside 1..max cannot be saved; a failed save says so', (
    tester,
  ) async {
    final store = FakeMealLogStore()..writeError = Exception('disk');
    await pumpApp(tester, mealLog: store, overrides: [_loads()]);
    await _openSearch(tester);
    await _search(tester, 'white');
    await _tap(tester, find.text('Rice, white, cooked'));

    for (final bad in ['', '0', '9999']) {
      await tester.enterText(find.byType(TextField).last, bad);
      await tester.pump();
      expect(find.text('Enter a number from 1 to 1,488.'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton).last).onPressed,
        isNull,
      );
    }
    await tester.enterText(find.byType(TextField).last, '100');
    await tester.pump();
    await _tap(tester, find.text('Save to log'));
    expect(find.text("Couldn't save. Try again."), findsOneWidget);
    expect(store.entries, isEmpty);
  });

  testWidgets('no result leads to manual entry, and saving returns to Home', (
    tester,
  ) async {
    final store = FakeMealLogStore();
    await pumpApp(tester, mealLog: store, overrides: [_loads()]);
    await _openSearch(tester);
    await _search(tester, 'zzz');
    expect(find.textContaining('No food found'), findsOneWidget);
    await _tap(tester, find.text('Add manually'));
    expect(find.byType(ManualEntryScreen), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'Soup');
    await tester.enterText(find.byType(TextField).at(1), '200');
    await _tap(tester, find.text('Save to log'));
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(store.entries, hasLength(1));
  });

  testWidgets('a load error leads to manual entry', (tester) async {
    await pumpApp(
      tester,
      overrides: [
        foodTableProvider.overrideWith(
          (ref) => Future.error(const FormatException('bad asset')),
        ),
      ],
    );
    await _openSearch(tester);
    expect(find.text("Couldn't load the food list."), findsOneWidget);
    await _tap(tester, find.text('Add manually'));
    expect(find.byType(ManualEntryScreen), findsOneWidget);
  });

  testWidgets('a long list ends with a hint to type more', (tester) async {
    final many = [
      for (var i = 100; i < 160; i++)
        IndexedFood(parseFoodRow('u$i\tRice $i\t\t\t\t\t1\t1\t1\t1\t')),
    ];
    await pumpApp(tester, overrides: [_loads(many)]);
    await _openSearch(tester);
    await _search(tester, 'rice');
    await tester.scrollUntilVisible(
      find.text('Type more to narrow the list.'),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Type more to narrow the list.'), findsOneWidget);
  });

  testWidgets('another UI language is told that most names are English', (
    tester,
  ) async {
    await pumpApp(tester, locale: const Locale('vi'), overrides: [_loads()]);
    await _openSearch(tester, 'Tìm món ăn');
    expect(find.textContaining('Phần lớn món ăn'), findsOneWidget);
    await _search(tester, 'white');
    expect(find.text('Tiếng Anh'), findsOneWidget);
  });

  testWidgets('hide numbers: no kcal and no gram amount, and saving works', (
    tester,
  ) async {
    final store = FakeMealLogStore();
    final prefs = await freshPrefs({kHideNumbersKey: true});
    await pumpApp(tester, prefs: prefs, mealLog: store, overrides: [_loads()]);
    final number = RegExp(r'\d+\s?(g|kcal)\b|\d+–\d+');
    await _openSearch(tester);
    await _search(tester, 'white');
    await _tap(tester, find.text('Rice, white, cooked'));
    expect(_grams(tester), isEmpty);
    expect(find.textContaining(number), findsNothing);
    expect(find.text('1 cup'), findsOneWidget);
    expect(find.text('Estimate'), findsOneWidget);
    // An empty field means the selected chip.
    await _tap(tester, find.text('1 cup'));
    await _tap(tester, find.text('Save to log'));
    expect(
      store.entries.single.meal.items.single.kcal,
      const NutrientRange(160, 250),
    );
    expect(find.textContaining(number), findsNothing);
  });

  testWidgets('large text on a narrow phone: Home, search and sheet fit', (
    tester,
  ) async {
    await pumpApp(tester, textScale: 2.0, overrides: [_loads()]);
    tester.view.physicalSize = const Size(320, 640);
    await tester.pumpAndSettle();
    await _openSearch(tester);
    await _search(tester, 'rice');
    await _tap(tester, find.textContaining('very long name'));
    await tester.ensureVisible(find.text('Save to log'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
