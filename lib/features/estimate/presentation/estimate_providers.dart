import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snapcal/features/estimate/data/fake_meal_estimator.dart';
import 'package:snapcal/features/estimate/data/unavailable_meal_estimator.dart';
import 'package:snapcal/features/estimate/domain/meal_estimator.dart';

/// Debug builds use the fake; release builds say "not available" until the
/// HTTP estimator joins in SNC-07c.
final mealEstimatorProvider = Provider<MealEstimator>(
  (ref) =>
      kDebugMode ? const FakeMealEstimator() : const UnavailableMealEstimator(),
);
