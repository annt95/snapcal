import 'package:snapcal/features/estimate/domain/estimate_bounds.dart';
import 'package:snapcal/features/estimate/domain/estimate_name.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';

/// Largest portion scale a stored item may carry.
const double kMaxPortion = 10;

/// Reads a stored range. Stored data was already widened and rounded, so this
/// only checks it: a corrupt log entry must be a [FormatException], never a
/// crash or an assert.
NutrientRange _storedRange(Object? pair, double max) {
  if (pair is! List || pair.length != 2) {
    throw const FormatException('range must be a pair');
  }
  final a = pair[0];
  final b = pair[1];
  if (a is! num || b is! num) throw const FormatException('range not numeric');
  final lo = a.toDouble();
  final hi = b.toDouble();
  if (!lo.isFinite || !hi.isFinite || lo < 0 || hi > max || lo > hi) {
    throw const FormatException('range out of bounds');
  }
  return NutrientRange(lo, hi);
}

enum EstimateConfidence { low, medium, high }

/// Where the numbers came from, so the screen can label them honestly.
enum MealSource { photo, manual, foodTable }

/// One dish in a photo. Every amount is a range; [portion] is the user's
/// scale on top of the model's guess (1.0 = as estimated).
class EstimatedItem {
  const EstimatedItem({
    required this.name,
    required this.grams,
    required this.kcal,
    required this.protein,
    required this.carbs,
    required this.fat,
    this.portion = 1.0,
    this.hasMacros = true,
  });

  /// Throws [FormatException] on anything off-type or out of bounds.
  factory EstimatedItem.fromJson(Map<String, dynamic> json) {
    final name = json['name'];
    if (name is! String) throw const FormatException('name must be a string');
    final clean = cleanItemName(name);
    if (clean.isEmpty) throw const FormatException('name is empty');
    final portion = json['portion'] ?? 1.0;
    if (portion is! num ||
        !portion.isFinite ||
        portion <= 0 ||
        portion > kMaxPortion) {
      throw const FormatException('bad portion');
    }
    // Absent (photo items, older saves) means the macros are real figures.
    final hasMacros = json['hasMacros'] ?? true;
    if (hasMacros is! bool) throw const FormatException('bad hasMacros');
    return EstimatedItem(
      name: clean,
      grams: _storedRange(json['grams'], kMaxGramsPerItem),
      kcal: _storedRange(json['kcal'], kMaxKcalPerItem),
      protein: _storedRange(json['protein'], kMaxMacroGramsPerItem),
      carbs: _storedRange(json['carbs'], kMaxMacroGramsPerItem),
      fat: _storedRange(json['fat'], kMaxMacroGramsPerItem),
      portion: portion.toDouble(),
      hasMacros: hasMacros,
    );
  }

  final String name;
  final NutrientRange grams;
  final NutrientRange kcal;
  final NutrientRange protein;
  final NutrientRange carbs;
  final NutrientRange fat;
  final double portion;

  /// False when the user typed no macro at all: the zeros stored then are
  /// placeholders, which a typed 0 could not be told apart from.
  final bool hasMacros;

  EstimatedItem copyWith({
    String? name,
    NutrientRange? grams,
    NutrientRange? kcal,
    NutrientRange? protein,
    NutrientRange? carbs,
    NutrientRange? fat,
    double? portion,
  }) => EstimatedItem(
    name: name ?? this.name,
    grams: grams ?? this.grams,
    kcal: kcal ?? this.kcal,
    protein: protein ?? this.protein,
    carbs: carbs ?? this.carbs,
    fat: fat ?? this.fat,
    portion: portion ?? this.portion,
    hasMacros: hasMacros,
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'grams': grams.toJson(),
    'kcal': kcal.toJson(),
    'protein': protein.toJson(),
    'carbs': carbs.toJson(),
    'fat': fat.toJson(),
    'portion': portion,
    if (!hasMacros) 'hasMacros': false,
  };
}

/// Sum of the item ranges: the one authority for meal totals. The model's own
/// totals are never requested or trusted.
class NutrientTotals {
  const NutrientTotals({
    required this.kcal,
    required this.protein,
    required this.carbs,
    required this.fat,
  });

  final NutrientRange kcal;
  final NutrientRange protein;
  final NutrientRange carbs;
  final NutrientRange fat;
}

class MealEstimate {
  const MealEstimate({
    required this.items,
    required this.confidence,
    this.source = MealSource.photo,
  });

  /// Throws [FormatException] on anything off-type or out of bounds.
  factory MealEstimate.fromJson(Map<String, dynamic> json) {
    final raw = json['items'];
    if (raw is! List || raw.isEmpty || raw.length > kMaxItems) {
      throw const FormatException('items must be 1..$kMaxItems entries');
    }
    final confidence = EstimateConfidence.values
        .asNameMap()[json['confidence']];
    if (confidence == null) throw const FormatException('bad confidence');
    // Absent in everything saved before manual entry existed. A value this
    // version does not know must not cost the user the entry.
    final source =
        MealSource.values.asNameMap()[json['source']] ?? MealSource.photo;
    return MealEstimate(
      items: [
        for (final item in raw)
          if (item is Map<String, dynamic>)
            EstimatedItem.fromJson(item)
          else
            throw const FormatException('item must be an object'),
      ],
      confidence: confidence,
      source: source,
    );
  }

  final List<EstimatedItem> items;
  final EstimateConfidence confidence;
  final MealSource source;

  bool get isManual => source == MealSource.manual;

  bool get hasMacros => items.every((item) => item.hasMacros);

  /// The same meal with other items: edits must not lose [source].
  MealEstimate withItems(List<EstimatedItem> items) =>
      MealEstimate(items: items, confidence: confidence, source: source);

  NutrientTotals get totals {
    var kcal = NutrientRange.zero;
    var protein = NutrientRange.zero;
    var carbs = NutrientRange.zero;
    var fat = NutrientRange.zero;
    for (final item in items) {
      kcal += item.kcal;
      protein += item.protein;
      carbs += item.carbs;
      fat += item.fat;
    }
    return NutrientTotals(kcal: kcal, protein: protein, carbs: carbs, fat: fat);
  }

  Map<String, dynamic> toJson() => {
    'confidence': confidence.name,
    if (source != MealSource.photo) 'source': source.name,
    'items': [for (final item in items) item.toJson()],
  };
}
