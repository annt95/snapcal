import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/features/meal_log/domain/meal_entry.dart';

/// One day's meals added up. The totals are sums of ranges, so the day keeps
/// the width of every estimate in it.
class DailySummary {
  const DailySummary({
    required this.mealCount,
    required this.mealsWithMacros,
    required this.totals,
  });

  final int mealCount;

  /// How many of the meals the macro totals cover; the kcal total covers all.
  final int mealsWithMacros;
  final NutrientTotals totals;
}

/// Adds up the entries whose [MealEntry.dateKey] is [dateKey]; others are
/// ignored. The one authority for daily totals.
DailySummary summarise(Iterable<MealEntry> entries, String dateKey) {
  var count = 0;
  var withMacros = 0;
  var kcal = NutrientRange.zero;
  var protein = NutrientRange.zero;
  var carbs = NutrientRange.zero;
  var fat = NutrientRange.zero;
  for (final entry in entries) {
    if (entry.dateKey != dateKey) continue;
    final t = entry.meal.totals;
    count++;
    if (entry.meal.hasMacros) withMacros++;
    kcal += t.kcal;
    protein += t.protein;
    carbs += t.carbs;
    fat += t.fat;
  }
  return DailySummary(
    mealCount: count,
    mealsWithMacros: withMacros,
    totals: NutrientTotals(
      kcal: kcal,
      protein: protein,
      carbs: carbs,
      fat: fat,
    ),
  );
}
