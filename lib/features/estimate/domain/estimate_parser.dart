import 'dart:convert';

import 'package:snapcal/features/estimate/domain/estimate_bounds.dart';
import 'package:snapcal/features/estimate/domain/estimate_failure.dart';
import 'package:snapcal/features/estimate/domain/estimate_name.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';

sealed class EstimateOutcome {
  const EstimateOutcome();
}

class EstimateSuccess extends EstimateOutcome {
  const EstimateSuccess(this.estimate);
  final MealEstimate estimate;
}

class EstimateNotFood extends EstimateOutcome {
  const EstimateNotFood();
}

const _server = EstimateFailure(EstimateFailureKind.server);

/// Parses a 200 body in the format of `contract/estimate/README.md`.
///
/// Repaired quietly: a reversed `[high, low]` pair. Rejected with
/// `EstimateFailure(server)`: anything else off-contract (negative or
/// non-finite numbers, values past the bounds in `estimate_bounds.dart`, more
/// than [kMaxItems] items, missing fields, a wrong version). Every accepted
/// range is then widened to at least +-20% and rounded outward, through
/// `NutrientRange` (the one authority for both).
EstimateOutcome parseEstimateResponse(String body) {
  final Object? decoded;
  try {
    decoded = jsonDecode(body);
  } on FormatException {
    throw _server;
  }
  if (decoded is! Map<String, dynamic>) throw _server;
  if (decoded['v'] != kWireVersion) throw _server;
  switch (decoded['status']) {
    case 'not_food':
      return const EstimateNotFood();
    case 'ok':
      return _parseOk(decoded);
    default:
      throw _server;
  }
}

EstimateOutcome _parseOk(Map<String, dynamic> json) {
  final confidence = switch (json['confidence']) {
    'low' => EstimateConfidence.low,
    'medium' => EstimateConfidence.medium,
    'high' => EstimateConfidence.high,
    _ => throw _server,
  };
  final rawItems = json['items'];
  if (rawItems is! List || rawItems.isEmpty || rawItems.length > kMaxItems) {
    throw _server;
  }
  final items = <EstimatedItem>[];
  for (final raw in rawItems) {
    if (raw is! Map<String, dynamic>) throw _server;
    final name = raw['name'];
    if (name is! String) throw _server;
    final item = EstimatedItem(
      name: cleanItemName(name),
      grams: _range(raw['grams'], kMaxGramsPerItem, kGramsRoundStep),
      kcal: _range(raw['kcal'], kMaxKcalPerItem, kKcalRoundStep),
      protein: _range(raw['protein'], kMaxMacroGramsPerItem, kMacroRoundStep),
      carbs: _range(raw['carbs'], kMaxMacroGramsPerItem, kMacroRoundStep),
      fat: _range(raw['fat'], kMaxMacroGramsPerItem, kMacroRoundStep),
    );
    if (item.name.isNotEmpty) items.add(item);
  }
  if (items.isEmpty) return const EstimateNotFood();
  return EstimateSuccess(MealEstimate(items: items, confidence: confidence));
}

NutrientRange _range(Object? pair, double max, double step) {
  if (pair is! List || pair.length != 2) throw _server;
  final a = pair[0];
  final b = pair[1];
  if (a is! num || b is! num) throw _server;
  for (final n in [a, b]) {
    if (!n.isFinite || n < 0 || n > max) throw _server;
  }
  // Capped after widening so the stored range never exceeds what
  // MealEstimate.fromJson accepts on reload (max is a multiple of step).
  return NutrientRange.ordered(
    a,
    b,
  ).widened().cappedAt(max).roundedOutward(step);
}
