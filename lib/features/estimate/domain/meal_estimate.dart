import 'package:snapcal/features/estimate/domain/nutrient_range.dart';

enum EstimateConfidence { low, medium, high }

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
  });

  factory EstimatedItem.fromJson(Map<String, dynamic> json) {
    NutrientRange range(String key) {
      final pair = json[key] as List<dynamic>;
      return NutrientRange(
        (pair[0] as num).toDouble(),
        (pair[1] as num).toDouble(),
      );
    }

    return EstimatedItem(
      name: json['name'] as String,
      grams: range('grams'),
      kcal: range('kcal'),
      protein: range('protein'),
      carbs: range('carbs'),
      fat: range('fat'),
      portion: (json['portion'] as num?)?.toDouble() ?? 1.0,
    );
  }

  final String name;
  final NutrientRange grams;
  final NutrientRange kcal;
  final NutrientRange protein;
  final NutrientRange carbs;
  final NutrientRange fat;
  final double portion;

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
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'grams': grams.toJson(),
    'kcal': kcal.toJson(),
    'protein': protein.toJson(),
    'carbs': carbs.toJson(),
    'fat': fat.toJson(),
    'portion': portion,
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
  const MealEstimate({required this.items, required this.confidence});

  factory MealEstimate.fromJson(Map<String, dynamic> json) => MealEstimate(
    items: [
      for (final item in json['items'] as List<dynamic>)
        EstimatedItem.fromJson(item as Map<String, dynamic>),
    ],
    confidence: EstimateConfidence.values.byName(json['confidence'] as String),
  );

  final List<EstimatedItem> items;
  final EstimateConfidence confidence;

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
    'items': [for (final item in items) item.toJson()],
  };
}
