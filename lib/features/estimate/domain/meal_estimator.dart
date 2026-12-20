import 'package:snapcal/core/killable_isolate.dart';
import 'package:snapcal/features/capture/domain/prepared_photo.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';

/// Turns a prepared photo into an estimate. Throws `EstimateFailure` (including
/// `notFood`) on anything but success; cancelling [cancel] ends the call early.
abstract interface class MealEstimator {
  Future<MealEstimate> estimate(
    PreparedPhoto photo, {
    required String locale,
    CancelToken? cancel,
  });
}
