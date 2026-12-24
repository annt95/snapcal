import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/food_search/data/food_table_loader.dart';
import 'package:snapcal/features/food_search/domain/food_meal.dart';
import 'package:snapcal/features/food_search/domain/food_row.dart';
import 'package:snapcal/features/food_search/domain/food_search.dart';
import 'package:snapcal/features/food_search/domain/food_source.dart';
import 'package:snapcal/features/food_search/presentation/food_search_providers.dart';
import 'package:snapcal/features/meal_log/domain/meal_log_csv.dart';

import '../../../helpers/fakes.dart';

/// What the app ships: the real assets through the real loader, and the review
/// sheet the dishes were approved on.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Loaded here, outside a widget test's fake time: the loader uses an isolate.
  late final List<IndexedFood> table;
  setUpAll(() async => table = await loadFoodTable(rootBundle));

  List<FoodRow> dishes() => [
    for (final f in table)
      if (f.row.id.startsWith(kDishSource.prefix)) f.row,
  ];

  test('exactly the 50 reviewed dishes ship', () {
    expect(dishes().map((d) => d.id), [
      for (var i = 1; i <= 50; i++) 'c${'$i'.padLeft(3, '0')}',
    ]);
  });

  test('each shows the serving and energy the reviewer approved', () {
    final sheet = File(
      'docs/foods/dish-review.md',
    ).readAsStringSync().replaceAll('\r\n', '\n');
    final sections = {
      for (final section in sheet.split('\n### ').skip(1))
        section.substring(0, 4): section,
    };
    for (final dish in dishes()) {
      final section = sections[dish.id]!;
      final grams = RegExp(r'Một suất: ([\d.]+) g').firstMatch(section)![1]!;
      final kcal = RegExp(
        r'Năng lượng: \*\*([\d.]+)–([\d.]+) kcal',
      ).firstMatch(section)!;
      double number(String text) => double.parse(text.replaceAll('.', ''));
      final typ = dish.portions.singleWhere((p) => p.unit == FoodUnit.typ);
      expect(typ.grams, number(grams), reason: dish.id);
      expect(maxGramsFor(dish), greaterThanOrEqualTo(typ.grams));
      final shown = foodMeal(dish, typ.grams, name: 'x').totals.kcal;
      expect(
        (shown.low, shown.high),
        (number(kcal[1]!), number(kcal[2]!)),
        reason: dish.id,
      );
    }
  });

  test('plain rice still comes first', () {
    for (final (query, language, id) in [
      ('cơm', 'vi', 'u56205001'),
      ('com', 'vi', 'u56205001'),
      ('nasi', 'id', 'u56205001'),
      ('arroz', 'es', 'u56205001'),
      ('arroz', 'pt', 'u56205001'),
      // "Rice, fried" led in English before there were any dishes.
      ('rice', 'en', 'u58150310'),
    ]) {
      expect(
        searchFoods(table, query, language).foods.first.id,
        id,
        reason: '$language $query',
      );
    }
  });

  for (final (locale, open, save, note, query, shown) in [
    (
      const Locale('vi'),
      'Tìm món ăn',
      'Lưu vào nhật ký',
      'Tính từ công thức thông thường',
      'bún chả',
      'Bún chả',
    ),
    (
      const Locale('en'),
      'Search foods',
      'Save to log',
      'Calculated from a typical recipe',
      'beef rendang',
      'Beef rendang, without rice',
    ),
  ]) {
    testWidgets('${locale.languageCode}: a shipped dish is searched, saved as '
        'a range and exported as food_table', (tester) async {
      final store = FakeMealLogStore();
      await pumpApp(
        tester,
        locale: locale,
        mealLog: store,
        overrides: [foodTableProvider.overrideWith((ref) async => table)],
      );
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tester.scrollUntilVisible(find.text(open), 100);
      await tap(find.text(open));
      await tester.enterText(find.byType(TextField), query);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      await tap(find.widgetWithText(ListTile, shown).first);
      expect(find.text(note), findsOneWidget);
      await tap(find.text(save));

      final meal = store.entries.single.meal;
      expect(meal.source, MealSource.foodTable);
      expect(meal.items.single.name, shown);
      expect(meal.items.single.kcal.low, lessThan(meal.items.single.kcal.high));
      expect(encodeMealLogCsv(store.entries), contains(',food_table,'));
    });
  }

  testWidgets('Settings lists the calculated dishes with the two tables', (
    tester,
  ) async {
    await pumpApp(
      tester,
      overrides: [foodTableProvider.overrideWith((ref) async => table)],
    );
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Food data sources'), 200);
    await tester.tap(find.text('Food data sources'));
    await tester.pumpAndSettle();
    for (final source in kFoodSources) {
      expect(
        find.text(source.citation ?? 'Calculated from a typical recipe'),
        findsOneWidget,
      );
    }
  });
}
