/// Meals the user types in themselves. No estimator and no scan counter are
/// involved, but the result is an ordinary [MealEstimate] made of ranges, so
/// the log never holds a single exact figure.
library;

import 'package:snapcal/features/estimate/domain/estimate_bounds.dart';
import 'package:snapcal/features/estimate/domain/estimate_name.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';

enum ManualAmountError { notNumber, outOfRange }

/// What one amount (one or two text fields) came to. Both null: left empty.
typedef ManualAmount = ({NutrientRange? range, ManualAmountError? error});

// At most two decimals: in vi, id, es and pt "1.200" means twelve hundred, and
// reading it as 1.2 would be silently wrong, so it is refused instead.
final _number = RegExp(r'^\d+([.,]\d{1,2})?$');

/// Reads a single value or a low-high pair (either order), with "." or "," as
/// the decimal mark, then widens and rounds it like any other estimate.
ManualAmount parseManualAmount(
  String first,
  String second, {
  required double max,
  required double step,
}) {
  final values = <double>[];
  for (final raw in [first, second]) {
    final text = raw.trim();
    if (text.isEmpty) continue;
    if (!_number.hasMatch(text)) {
      return (range: null, error: ManualAmountError.notNumber);
    }
    final value = double.parse(text.replaceAll(',', '.'));
    if (value > max) return (range: null, error: ManualAmountError.outOfRange);
    values.add(value);
  }
  if (values.isEmpty) return (range: null, error: null);
  var range = NutrientRange.ordered(values.first, values.last).widened();
  // Widening can pass the storable maximum. Scale both ends down rather than
  // cut only the top, which would leave the range narrower than the minimum.
  if (range.high > max) range = range.scaled(max / range.high);
  final rounded = range.roundedOutward(step);
  return (
    range: NutrientRange(rounded.low, rounded.high > max ? max : rounded.high),
    error: null,
  );
}

/// A one-item meal from typed values. [name] must already be non-empty after
/// [cleanItemName]. A macro left out is stored as zero, which manual meals do
/// not display; there is no weight.
MealEstimate manualMeal({
  required String name,
  required NutrientRange kcal,
  NutrientRange? protein,
  NutrientRange? carbs,
  NutrientRange? fat,
}) {
  final clean = cleanItemName(name);
  assert(clean.isNotEmpty, 'a manual meal needs a name');
  assert(kcal.high <= kMaxKcalPerItem);
  return MealEstimate(
    items: [
      EstimatedItem(
        name: clean,
        grams: NutrientRange.zero,
        kcal: kcal,
        protein: protein ?? NutrientRange.zero,
        carbs: carbs ?? NutrientRange.zero,
        fat: fat ?? NutrientRange.zero,
        hasMacros: protein != null || carbs != null || fat != null,
      ),
    ],
    // Not shown for manual meals; the field is required by the stored format.
    confidence: EstimateConfidence.medium,
    source: MealSource.manual,
  );
}
