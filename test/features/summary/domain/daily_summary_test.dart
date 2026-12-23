import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/estimate/domain/manual_entry.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/features/meal_log/domain/meal_entry.dart';
import 'package:snapcal/features/summary/domain/daily_summary.dart';

MealEntry entry(
  String id,
  String dateKey,
  NutrientRange kcal, {
  NutrientRange protein = const NutrientRange(10, 20),
}) => MealEntry(
  id: id,
  eatenAt: DateTime.utc(2026, 12, 20, 12),
  dateKey: dateKey,
  updatedAt: DateTime.utc(2026, 12, 20, 12),
  meal: MealEstimate(
    confidence: EstimateConfidence.medium,
    items: [
      EstimatedItem(
        name: 'item',
        grams: const NutrientRange(100, 200),
        kcal: kcal,
        protein: protein,
        carbs: const NutrientRange(5, 15),
        fat: const NutrientRange(1, 3),
      ),
    ],
  ),
);

void main() {
  const today = '2026-12-20';

  test('an empty day is zero meals and zero ranges', () {
    final s = summarise(const [], today);
    expect(s.mealCount, 0);
    expect(s.totals.kcal, NutrientRange.zero);
    expect(s.totals.protein, NutrientRange.zero);
    expect(s.totals.carbs, NutrientRange.zero);
    expect(s.totals.fat, NutrientRange.zero);
  });

  test('three meals sum exactly, range by range', () {
    final s = summarise([
      entry('a', today, const NutrientRange(400, 600)),
      entry('b', today, const NutrientRange(100, 140)),
      entry('c', today, const NutrientRange(250, 350)),
    ], today);
    expect(s.mealCount, 3);
    expect(s.totals.kcal, const NutrientRange(750, 1090));
    expect(s.totals.protein, const NutrientRange(30, 60));
    expect(s.totals.carbs, const NutrientRange(15, 45));
    expect(s.totals.fat, const NutrientRange(3, 9));
  });

  test('entries of other days, near midnight, are left out', () {
    final s = summarise([
      entry('late', '2026-12-19', const NutrientRange(400, 600)),
      entry('now', today, const NutrientRange(100, 200)),
      entry('early', '2026-12-21', const NutrientRange(800, 900)),
    ], today);
    expect(s.mealCount, 1);
    expect(s.totals.kcal, const NutrientRange(100, 200));
  });

  test('a day with only other days\' meals is empty', () {
    final s = summarise([
      entry('x', '2026-12-19', const NutrientRange(400, 600)),
    ], today);
    expect(s.mealCount, 0);
    expect(s.totals.kcal, NutrientRange.zero);
  });

  test('the sum keeps the ±20% width of its parts', () {
    // Items at exactly ±20% of their midpoint: the sum is too.
    final s = summarise([
      entry('a', today, const NutrientRange(400, 600)),
      entry('b', today, const NutrientRange(80, 120)),
    ], today);
    final k = s.totals.kcal;
    expect(k, const NutrientRange(480, 720));
    expect((k.high - k.low) / 2, greaterThanOrEqualTo(0.2 * k.mid));
  });

  test('meals carrying macros are counted: photo, typed 0, skipped', () {
    MealEntry manual(String id, {NutrientRange? fat}) {
      final meal = manualMeal(
        name: id,
        kcal: const NutrientRange(100, 200),
        fat: fat,
      );
      // Through JSON, so the flag is proven to survive the log.
      return MealEntry.fromJson(
        MealEntry(
          id: id,
          eatenAt: DateTime.utc(2026, 12, 20, 12),
          dateKey: today,
          updatedAt: DateTime.utc(2026, 12, 20, 12),
          meal: meal,
        ).toJson(),
      );
    }

    final s = summarise([
      entry('photo', today, const NutrientRange(400, 600)),
      manual('zero', fat: NutrientRange.zero),
      manual('skipped'),
    ], today);
    expect(s.mealCount, 3);
    expect(s.mealsWithMacros, 2);
  });
}
