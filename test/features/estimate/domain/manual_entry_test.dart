import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/estimate/domain/estimate_bounds.dart';
import 'package:snapcal/features/estimate/domain/manual_entry.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/features/estimate/domain/portion.dart';

ManualAmount kcal(String a, [String b = '']) =>
    parseManualAmount(a, b, max: kMaxKcalPerItem, step: kKcalRoundStep);

ManualAmount grams(String a, [String b = '']) =>
    parseManualAmount(a, b, max: kMaxMacroGramsPerItem, step: kMacroRoundStep);

void main() {
  test('a single value is widened to a range', () {
    expect(kcal('500').range, const NutrientRange(400, 600));
    expect(kcal('', '500').range, const NutrientRange(400, 600));
    expect(kcal(' 455 ').range, const NutrientRange(360, 550));
  });

  test('a range is kept, reversed is swapped, narrow is widened', () {
    expect(kcal('300', '600').range, const NutrientRange(300, 600));
    expect(kcal('600', '300').range, const NutrientRange(300, 600));
    expect(kcal('495', '505').range, const NutrientRange(400, 600));
  });

  test('"," and "." are both decimal marks', () {
    expect(grams('12,5').range, grams('12.5').range);
    expect(grams('12.5').range, const NutrientRange(10, 15));
  });

  test('empty is not an error', () {
    expect(kcal(' ', ''), (range: null, error: null));
  });

  test('not a number, including thousands separators', () {
    for (final s in [
      'abc',
      '-5',
      '1e3',
      '1.200',
      '1,200',
      '1 200',
      '.',
      '5.',
    ]) {
      expect(kcal(s).error, ManualAmountError.notNumber, reason: s);
    }
    expect(kcal('100', 'x').error, ManualAmountError.notNumber);
  });

  test('bounds', () {
    expect(kcal('0').range, NutrientRange.zero);
    expect(kcal('5001').error, ManualAmountError.outOfRange);
    expect(grams('500,5').error, ManualAmountError.outOfRange);
    // At the maximum the range stays storable and still at least +-20%.
    for (final r in [kcal('5000').range!, grams('500').range!]) {
      expect(r.high, anyOf(kMaxKcalPerItem, kMaxMacroGramsPerItem));
      expect((r.high - r.low) / 2, greaterThanOrEqualTo(0.2 * r.mid));
    }
  });

  group('manual meal JSON', () {
    final meal = manualMeal(name: ' Soup\u202E ', kcal: kcal('5000').range!);

    test('round-trips with its source and a cleaned name', () {
      final back = MealEstimate.fromJson(
        jsonDecode(jsonEncode(meal.toJson())) as Map<String, dynamic>,
      );
      expect(back.source, MealSource.manual);
      expect(back.items.single.name, 'Soup');
      expect(back.items.single.kcal, meal.items.single.kcal);
      expect(back.items.single.protein, NutrientRange.zero);
    });

    test('photo meals write no source; old JSON reads as photo', () {
      final json = meal.toJson()..remove('source');
      expect(MealEstimate.fromJson(json).source, MealSource.photo);
      expect(
        MealEstimate.fromJson(json).toJson().containsKey('source'),
        isFalse,
      );
    });

    test('an unknown source keeps the meal and reads as photo', () {
      final back = MealEstimate.fromJson(meal.toJson()..['source'] = 'barcode');
      expect(back.source, MealSource.photo);
      expect(back.items.single.kcal, meal.items.single.kcal);
    });

    test('edits keep the source', () {
      expect(renameItem(meal, 0, 'Stew').source, MealSource.manual);
    });
  });
}
