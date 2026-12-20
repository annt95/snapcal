import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/estimate/data/fake_meal_estimator.dart';
import 'package:snapcal/features/estimate/data/http_meal_estimator.dart';
import 'package:snapcal/features/estimate/data/unavailable_meal_estimator.dart';
import 'package:snapcal/features/estimate/presentation/estimate_providers.dart';

void main() {
  test('no URL: the fake in debug, unavailable in release', () {
    expect(buildMealEstimator(url: '', debug: true), isA<FakeMealEstimator>());
    expect(
      buildMealEstimator(url: '', debug: false),
      isA<UnavailableMealEstimator>(),
    );
  });

  test('a URL gives the HTTP client in any build mode', () {
    for (final debug in [true, false]) {
      expect(
        buildMealEstimator(url: 'https://proxy.example', debug: debug),
        isA<HttpMealEstimator>(),
      );
    }
  });

  test('a non-https or unparsable URL does not crash the build', () {
    for (final url in ['http://proxy.example', 'https://', 'http://[', ':::']) {
      expect(
        buildMealEstimator(url: url, debug: true),
        isA<FakeMealEstimator>(),
        reason: url,
      );
      expect(
        buildMealEstimator(url: url, debug: false),
        isA<UnavailableMealEstimator>(),
        reason: url,
      );
    }
  });

  test('the test build has no URL or token baked in', () {
    expect(kProxyUrl, isEmpty);
    expect(kProxyToken, isEmpty);
  });
}
