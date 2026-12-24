import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/features/food_search/domain/food_meal.dart';
import 'package:snapcal/features/food_search/domain/food_row.dart';
import 'package:snapcal/features/food_search/domain/food_source.dart';

void main() {
  test('a worked example: ranges of +-20%, rounded outward', () {
    final rice = parseFoodRow(
      'u56205001\tRice\t\t\t\t\t129.0\t2.7\t0.3\t28.0\ttyp:122',
    );
    final meal = foodMeal(rice, 122, name: 'Rice');
    final item = meal.items.single;
    expect(item.grams, const NutrientRange(95, 150));
    expect(item.kcal, const NutrientRange(120, 190));
    expect(item.protein, const NutrientRange(2, 4));
    expect(item.carbs, const NutrientRange(27, 41));
    expect(item.fat, const NutrientRange(0, 1));
    expect(meal.source, MealSource.foodTable);
    expect(meal.confidence, EstimateConfidence.medium);
  });

  test('the largest amount keeps the widest value storable', () {
    final oil = parseFoodRow(
      'u82101000\tOil\t\t\t\t\t900.0\t0.0\t100.0\t0.0\t',
    );
    // 500 g of fat / 1.2 is the tightest limit.
    expect(maxGramsFor(oil), 416);
    final water = parseFoodRow('u1\tWater\t\t\t\t\t0\t0\t0\t0\t');
    expect(maxGramsFor(water), 2500);
  });

  test('every asset row at 1 g, 100 g and the maximum is at least +-20% '
      'wide, storable and unchanged by a reload', () {
    var rows = 0;
    for (final source in kFoodSources) {
      final table = parseFoodTable(
        File('assets/foods/${source.file}').readAsStringSync(),
      );
      for (final row in table.rows) {
        rows++;
        final max = maxGramsFor(row);
        for (final grams in {1, if (100 <= max) 100, max}) {
          final meal = foodMeal(
            row,
            grams.toDouble(),
            name: row.names.values.first,
          );
          final item = meal.items.single;
          for (final r in [
            item.grams,
            item.kcal,
            item.protein,
            item.carbs,
            item.fat,
          ]) {
            if (r.high > 0 && (r.high - r.low) / 2 < 0.2 * r.mid - 1e-9) {
              fail('${row.id} at $grams g: $r is too narrow');
            }
          }
          // fromJson refuses anything outside the stored bounds.
          final json = jsonEncode(meal.toJson());
          final back = MealEstimate.fromJson(
            jsonDecode(json) as Map<String, dynamic>,
          );
          if (jsonEncode(back.toJson()) != json) {
            fail('${row.id} at $grams g changed on reload');
          }
        }
      }
    }
    // Approved dishes come on top; dish_compiler_test.dart covers the rest.
    expect(rows, greaterThanOrEqualTo(5212 + 592));
  });
}
