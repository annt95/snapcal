import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snapcal/core/platform/play_integrity.dart';
import 'package:snapcal/features/estimate/data/fake_meal_estimator.dart';
import 'package:snapcal/features/estimate/data/http_meal_estimator.dart';
import 'package:snapcal/features/estimate/data/session_client.dart';
import 'package:snapcal/features/estimate/data/unavailable_meal_estimator.dart';
import 'package:snapcal/features/estimate/domain/estimate_failure.dart';
import 'package:snapcal/features/estimate/domain/meal_estimator.dart';
import 'package:snapcal/features/pro/data/revenuecat_service.dart';

/// Base URL of the proxy, from `--dart-define=SNAPCAL_PROXY_URL=https://…`.
/// Never written in source and never defaulted.
const kProxyUrl = String.fromEnvironment('SNAPCAL_PROXY_URL');

/// Dev token for debug builds only, from
/// `--dart-define=SNAPCAL_PROXY_TOKEN=…`. It ships in a debug APK, so it is not a
/// secret (see `contract/estimate/README.md`); never defaulted. Empty in every
/// other build, so a define passed by mistake is not embedded.
const kProxyToken = kDebugMode
    ? String.fromEnvironment('SNAPCAL_PROXY_TOKEN')
    : '';

/// Google Cloud project number linked for Play Integrity, from
/// `--dart-define=SNAPCAL_CLOUD_PROJECT_NUMBER=…`. Not a secret.
const kCloudProjectNumber = String.fromEnvironment(
  'SNAPCAL_CLOUD_PROJECT_NUMBER',
);

/// Stands in for the RevenueCat ID in debug builds only, so the proxy can be
/// tried before RevenueCat is set up.
const kDebugAppUserId = 'snapcal-debug-user';

/// The headers the proxy needs on every call. Without a RevenueCat ID a
/// release build sends nothing: a made-up ID would count against the wrong
/// user. Never log the ID.
///
/// Who may scan is shown by the [session] token; only a debug build with a dev
/// [token] sends that instead. A release build with no [session] (built without
/// a project number) cannot scan.
Future<Map<String, String>> proxyHeaders({
  required String token,
  required Future<String?> Function() appUserId,
  required bool hasApiKey,
  required bool debug,
  Future<String> Function(String userId)? session,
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
  if (debug && token.isNotEmpty) {
    return {'X-SnapCal-User': id, 'X-SnapCal-Dev-Token': token};
  }
  if (session != null) {
    return {'X-SnapCal-User': id, 'X-SnapCal-Session': await session(id)};
  }
  if (!debug) throw const EstimateFailure(EstimateFailureKind.unavailable);
  return {'X-SnapCal-User': id};
}

/// A proxy URL gives the real client; without one, debug builds use the fake
/// and release builds say "not available".
MealEstimator buildMealEstimator({
  required Future<String?> Function() appUserId,
  bool hasApiKey = false,
  String url = kProxyUrl,
  String token = kProxyToken,
  String cloudProjectNumber = kCloudProjectNumber,
  bool debug = kDebugMode,
}) {
  if (url.isNotEmpty) {
    // A bad define must not crash provider build: fall through to the
    // no-URL behaviour instead.
    final base = Uri.tryParse(url);
    if (base != null && base.scheme == 'https' && base.host.isNotEmpty) {
      final project = int.tryParse(cloudProjectNumber);
      final sessions = project == null || project <= 0
          ? null
          : SessionClient(
              base,
              integrityToken: (payload) => requestIntegrityToken(
                cloudProjectNumber: project,
                payload: payload,
              ),
            );
      return HttpMealEstimator(
        base,
        extraHeaders: () => proxyHeaders(
          token: token,
          appUserId: appUserId,
          hasApiKey: hasApiKey,
          debug: debug,
          session: sessions?.token,
        ),
        onUnauthorized: sessions == null || (debug && token.isNotEmpty)
            ? null
            : () {
                sessions.invalidate();
                return true;
              },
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
