import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';

EstimatedItem item(String name, double kcalLow, double kcalHigh) =>
    EstimatedItem(
      name: name,
      grams: const NutrientRange(100, 200),
      kcal: NutrientRange(kcalLow, kcalHigh),
      protein: const NutrientRange(1, 2),
      carbs: const NutrientRange(10, 20),
      fat: const NutrientRange(0, 1),
    );

void main() {
  test('totals are the sum of the item ranges', () {
    final m = MealEstimate(
      items: [item('a', 100, 200), item('b', 50, 70)],
      confidence: EstimateConfidence.high,
    );
    expect(m.totals.kcal, const NutrientRange(150, 270));
    expect(m.totals.protein, const NutrientRange(2, 4));
    expect(m.totals.carbs, const NutrientRange(20, 40));
    expect(m.totals.fat, const NutrientRange(0, 2));
  });

  test('no items sum to zero', () {
    const m = MealEstimate(items: [], confidence: EstimateConfidence.low);
    expect(m.totals.kcal, NutrientRange.zero);
  });

  test('JSON round-trip keeps everything, including the portion', () {
    final m = MealEstimate(
      items: [item('a', 100, 200).copyWith(portion: 1.5), item('b', 5, 9)],
      confidence: EstimateConfidence.medium,
    );
    final back = MealEstimate.fromJson(
      jsonDecode(jsonEncode(m.toJson())) as Map<String, dynamic>,
    );
    expect(back.confidence, EstimateConfidence.medium);
    expect(back.items.map((i) => i.name), ['a', 'b']);
    expect(back.items[0].portion, 1.5);
    expect(back.items[0].kcal, const NutrientRange(100, 200));
    expect(back.totals.kcal, m.totals.kcal);
  });

  test('copyWith changes only what it is given', () {
    final a = item('a', 1, 2);
    final b = a.copyWith(name: 'b');
    expect(b.name, 'b');
    expect(b.kcal, a.kcal);
    expect(b.portion, 1.0);
  });
}
