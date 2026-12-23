/// A food and an amount become an ordinary meal made of ranges. No estimator
/// and no scan counter are involved.
library;

import 'dart:math' as math;

import 'package:snapcal/features/estimate/domain/estimate_bounds.dart';
import 'package:snapcal/features/estimate/domain/estimate_name.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/features/food_search/domain/food_row.dart';

/// The largest whole gram at which every widened value of [food] is still
/// storable. Without it, capping a huge amount would quietly understate it.
int maxGramsFor(FoodRow food) {
  var limit = double.infinity;
  for (final (per100, max) in [
    (const NutrientRange(100, 100), kMaxGramsPerItem),
    (food.kcal, kMaxKcalPerItem),
    (food.protein, kMaxMacroGramsPerItem),
    (food.carbs, kMaxMacroGramsPerItem),
    (food.fat, kMaxMacroGramsPerItem),
  ]) {
    final high = per100.widened().high;
    if (high > 0) limit = math.min(limit, max / high * 100);
  }
  return (limit + 1e-9).floor();
}

/// A one-item meal of [grams] of [food], shown as [name].
MealEstimate foodMeal(FoodRow food, double grams, {required String name}) {
  NutrientRange amount(NutrientRange value, double max, double step) =>
      value.widened().cappedAt(max).roundedOutward(step);
  NutrientRange portion(NutrientRange per100, double max, double step) =>
      amount(per100.scaled(grams / 100), max, step);
  return MealEstimate(
    items: [
      EstimatedItem(
        name: cleanItemName(name),
        grams: amount(
          NutrientRange(grams, grams),
          kMaxGramsPerItem,
          kGramsRoundStep,
        ),
        kcal: portion(food.kcal, kMaxKcalPerItem, kKcalRoundStep),
        protein: portion(food.protein, kMaxMacroGramsPerItem, kMacroRoundStep),
        carbs: portion(food.carbs, kMaxMacroGramsPerItem, kMacroRoundStep),
        fat: portion(food.fat, kMaxMacroGramsPerItem, kMacroRoundStep),
      ),
    ],
    // Not asked of anyone here; the stored format requires the field.
    confidence: EstimateConfidence.medium,
    source: MealSource.foodTable,
  );
}
