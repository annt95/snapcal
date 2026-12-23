import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snapcal/features/estimate/data/fake_meal_estimator.dart';
import 'package:snapcal/features/estimate/data/http_meal_estimator.dart';
import 'package:snapcal/features/estimate/data/unavailable_meal_estimator.dart';
import 'package:snapcal/features/estimate/domain/estimate_failure.dart';
import 'package:snapcal/features/estimate/domain/meal_estimator.dart';
import 'package:snapcal/features/pro/data/revenuecat_service.dart';

/// Base URL of the proxy, from `--dart-define=SNAPCAL_PROXY_URL=https://…`.
/// Never written in source and never defaulted.
const kProxyUrl = String.fromEnvironment('SNAPCAL_PROXY_URL');

/// Phase 1 guard against a leaked URL, from
/// `--dart-define=SNAPCAL_PROXY_TOKEN=…`. It ships in the APK, so it is not a
/// secret (see `contract/estimate/README.md`); never defaulted.
const kProxyToken = String.fromEnvironment('SNAPCAL_PROXY_TOKEN');

/// Stands in for the RevenueCat ID in debug builds only, so the proxy can be
/// tried before RevenueCat is set up.
const kDebugAppUserId = 'snapcal-debug-user';

/// The headers the proxy needs on every call. Without a RevenueCat ID a
/// release build sends nothing: a made-up ID would count against the wrong
/// user. Never log the ID.
Future<Map<String, String>> proxyHeaders({
  required String token,
  required Future<String?> Function() appUserId,
  required bool hasApiKey,
  required bool debug,
}) async {
  var id = await appUserId();
  if (id == null || id.isEmpty) {
    if (!debug) {
      // With a key the SDK may still come up, so Retry is worth offering.
      throw EstimateFailure(
        hasApiKey
            ? EstimateFailureKind.server
            : EstimateFailureKind.unavailable,
      );
    }
    id = kDebugAppUserId;
  }
  return {
    'X-SnapCal-User': id,
    if (token.isNotEmpty) 'X-SnapCal-Dev-Token': token,
  };
}

/// A proxy URL gives the real client; without one, debug builds use the fake
/// and release builds say "not available".
MealEstimator buildMealEstimator({
  required Future<String?> Function() appUserId,
  bool hasApiKey = false,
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
        extraHeaders: () => proxyHeaders(
          token: token,
          appUserId: appUserId,
          hasApiKey: hasApiKey,
          debug: debug,
        ),
      );
    }
  }
  return debug ? const FakeMealEstimator() : const UnavailableMealEstimator();
}

final mealEstimatorProvider = Provider<MealEstimator>((ref) {
  final revenueCat = ref.watch(revenueCatServiceProvider);
  return buildMealEstimator(
    appUserId: revenueCat.appUserId,
    hasApiKey: revenueCat.hasApiKey,
  );
});
