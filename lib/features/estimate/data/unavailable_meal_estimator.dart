import 'package:snapcal/core/killable_isolate.dart';
import 'package:snapcal/features/capture/domain/prepared_photo.dart';
import 'package:snapcal/features/estimate/domain/estimate_failure.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/domain/meal_estimator.dart';

/// Release builds until the HTTP estimator ships (SNC-07c): says so instead of
/// pretending to scan.
class UnavailableMealEstimator implements MealEstimator {
  const UnavailableMealEstimator();

  @override
  Future<MealEstimate> estimate(
    PreparedPhoto photo, {
    required String locale,
    CancelToken? cancel,
  }) async => throw const EstimateFailure(EstimateFailureKind.unavailable);
}
