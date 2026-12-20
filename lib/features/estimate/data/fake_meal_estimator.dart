import 'dart:async';

import 'package:snapcal/core/killable_isolate.dart';
import 'package:snapcal/features/capture/domain/prepared_photo.dart';
import 'package:snapcal/features/estimate/domain/estimate_failure.dart';
import 'package:snapcal/features/estimate/domain/estimate_parser.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/domain/meal_estimator.dart';

/// `contract/estimate/ok_pho.json`, inlined so the fake runs the real parser
/// (a test asserts it still equals the file).
const kFakeEstimateJson =
    '{"v":1,"status":"ok","confidence":"medium","items":['
    '{"name":"Phở bò","grams":[350,450],"kcal":[420,560],"protein":[25,35],'
    '"carbs":[50,65],"fat":[10,18]},'
    '{"name":"Quẩy","grams":[40,60],"kcal":[150,230],"protein":[3,5],'
    '"carbs":[18,28],"fat":[7,12]}]}';

/// Dev and test estimator: a canned Vietnamese meal after a short delay, or a
/// chosen failure for trying the error screens by hand.
class FakeMealEstimator implements MealEstimator {
  const FakeMealEstimator({this.delay = const Duration(milliseconds: 800)})
    : _failure = null;

  const FakeMealEstimator.failing(
    EstimateFailureKind kind, {
    this.delay = const Duration(milliseconds: 800),
  }) : _failure = kind;

  final Duration delay;
  final EstimateFailureKind? _failure;

  @override
  Future<MealEstimate> estimate(
    PreparedPhoto photo, {
    required String locale,
    CancelToken? cancel,
  }) async {
    final done = Completer<void>();
    final timer = Timer(delay, done.complete);
    cancel?.onCancel(() {
      timer.cancel();
      if (!done.isCompleted) done.completeError(const CancelledException());
    });
    await done.future;
    final failure = _failure;
    if (failure != null) throw EstimateFailure(failure);
    return switch (parseEstimateResponse(kFakeEstimateJson)) {
      EstimateSuccess(:final estimate) => estimate,
      EstimateNotFood() => throw const EstimateFailure(
        EstimateFailureKind.notFood,
      ),
    };
  }
}
