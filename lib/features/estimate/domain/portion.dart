import 'dart:math';

import 'package:snapcal/features/estimate/domain/estimate_bounds.dart';
import 'package:snapcal/features/estimate/domain/estimate_name.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';

/// Smallest and largest portion factor an edit may produce.
const double kMinPortionFactor = 0.1;
const double kMaxPortionFactor = 5.0;

/// The three portion choices. Fixed steps, not a slider: a slider is imprecise
/// on a phone and invites fiddling a meal down to a "target".
enum PortionSize {
  small(0.75),
  regular(1.0),
  large(1.25);

  const PortionSize(this.factor);

  final double factor;
}

NutrientRange _scale(
  NutrientRange base,
  double factor,
  double step,
  double max,
) {
  final r = base.scaled(factor).roundedOutward(step);
  // A stored item must stay inside the bounds `EstimatedItem.fromJson` accepts
  // (every bound is a multiple of its step), or saving the meal would fail.
  final high = min(r.high, max);
  return NutrientRange(min(r.low, high), high);
}

/// Largest factor that keeps `base.high * factor` within [max].
double _maxFactor(NutrientRange base, double max) =>
    base.high <= 0 ? double.infinity : max / base.high;

/// [base] scaled to [factor]. Always computed from the original item, never
/// from an already-scaled one, so S then L equals L. Only the amounts change:
/// scaling keeps the relative width of a range and rounding is outward, so the
/// +-20% minimum survives (the minimum itself is `NutrientRange.widened`).
EstimatedItem scaleItem(EstimatedItem base, double factor) {
  final requested = factor.isFinite
      ? factor.clamp(kMinPortionFactor, kMaxPortionFactor).toDouble()
      : 1.0;
  // Cutting only `high` at a bound would narrow the range below +-20%, so the
  // factor itself is limited until every scaled `high` fits its bound. The
  // 0.1 floor still wins; `_scale` then keeps the item storable.
  final f = max(
    kMinPortionFactor,
    min(
      requested,
      min(
        min(
          _maxFactor(base.grams, kMaxGramsPerItem),
          _maxFactor(base.kcal, kMaxKcalPerItem),
        ),
        min(
          _maxFactor(base.protein, kMaxMacroGramsPerItem),
          min(
            _maxFactor(base.carbs, kMaxMacroGramsPerItem),
            _maxFactor(base.fat, kMaxMacroGramsPerItem),
          ),
        ),
      ),
    ),
  );
  return base.copyWith(
    grams: _scale(base.grams, f, kGramsRoundStep, kMaxGramsPerItem),
    kcal: _scale(base.kcal, f, kKcalRoundStep, kMaxKcalPerItem),
    protein: _scale(base.protein, f, kMacroRoundStep, kMaxMacroGramsPerItem),
    carbs: _scale(base.carbs, f, kMacroRoundStep, kMaxMacroGramsPerItem),
    fat: _scale(base.fat, f, kMacroRoundStep, kMaxMacroGramsPerItem),
    portion: f,
  );
}

/// Factor for a user-typed weight of [grams] against the model's guess; 1.0
/// when the guess has no weight to compare with. Typing 1 g on a 1000 g item
/// gives 0.001, which `scaleItem` raises to its 0.1 floor: the smallest
/// portion is a tenth of the guess, whatever is typed.
double factorForGrams(EstimatedItem base, double grams) {
  final mid = base.grams.mid;
  if (mid <= 0 || !grams.isFinite) return 1.0;
  return grams / mid;
}

/// Renames item [index]; a name with nothing usable left changes nothing.
MealEstimate renameItem(MealEstimate estimate, int index, String name) {
  final clean = cleanItemName(name);
  if (clean.isEmpty || index < 0 || index >= estimate.items.length) {
    return estimate;
  }
  return MealEstimate(
    items: [
      for (var i = 0; i < estimate.items.length; i++)
        i == index
            ? estimate.items[i].copyWith(name: clean)
            : estimate.items[i],
    ],
    confidence: estimate.confidence,
  );
}

/// Removes item [index]. The last item cannot be removed (a meal has at least
/// one item); the call then changes nothing.
MealEstimate removeItem(MealEstimate estimate, int index) {
  if (estimate.items.length <= 1 ||
      index < 0 ||
      index >= estimate.items.length) {
    return estimate;
  }
  return MealEstimate(
    items: [
      for (var i = 0; i < estimate.items.length; i++)
        if (i != index) estimate.items[i],
    ],
    confidence: estimate.confidence,
  );
}
