import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snapcal/features/estimate/data/fake_meal_estimator.dart';
import 'package:snapcal/features/estimate/data/http_meal_estimator.dart';
import 'package:snapcal/features/estimate/data/unavailable_meal_estimator.dart';
import 'package:snapcal/features/estimate/domain/meal_estimator.dart';

/// Base URL of the proxy, from `--dart-define=SNAPCAL_PROXY_URL=https://…`.
/// Never written in source and never defaulted.
const kProxyUrl = String.fromEnvironment('SNAPCAL_PROXY_URL');

/// Phase 1 guard against a leaked URL, from
/// `--dart-define=SNAPCAL_PROXY_TOKEN=…`. It ships in the APK, so it is not a
/// secret (see `contract/estimate/README.md`); never defaulted.
const kProxyToken = String.fromEnvironment('SNAPCAL_PROXY_TOKEN');

/// A proxy URL gives the real client; without one, debug builds use the fake
/// and release builds say "not available".
MealEstimator buildMealEstimator({
  String url = kProxyUrl,
  String token = kProxyToken,
  bool debug = kDebugMode,
}) {
  if (url.isNotEmpty) {
    // A bad define must not crash provider build: fall through to the
    // no-URL behaviour instead.
    final base = Uri.tryParse(url);
    if (base != null && base.scheme == 'https' && base.host.isNotEmpty) {
      return HttpMealEstimator(
        base,
        extraHeaders: token.isEmpty
            ? null
            : () async => {'X-SnapCal-Dev-Token': token},
      );
    }
  }
  return debug ? const FakeMealEstimator() : const UnavailableMealEstimator();
}

final mealEstimatorProvider = Provider<MealEstimator>(
  (ref) => buildMealEstimator(),
);
