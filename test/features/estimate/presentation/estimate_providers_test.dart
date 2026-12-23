import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/capture/domain/prepared_photo.dart';
import 'package:snapcal/features/estimate/domain/estimate_failure.dart';
import 'package:snapcal/features/estimate/data/fake_meal_estimator.dart';
import 'package:snapcal/features/estimate/data/http_meal_estimator.dart';
import 'package:snapcal/features/estimate/data/unavailable_meal_estimator.dart';
import 'package:snapcal/features/estimate/presentation/estimate_providers.dart';

import '../../../helpers/fakes.dart';

Future<String?> _noId() async => null;

Future<String?> _id() async => r'$RCAnonymousID:abc123';

void main() {
  test('no URL: the fake in debug, unavailable in release', () {
    expect(
      buildMealEstimator(appUserId: _noId, url: '', debug: true),
      isA<FakeMealEstimator>(),
    );
    expect(
      buildMealEstimator(appUserId: _noId, url: '', debug: false),
      isA<UnavailableMealEstimator>(),
    );
  });

  test('a URL gives the HTTP client in any build mode', () {
    for (final debug in [true, false]) {
      expect(
        buildMealEstimator(
          appUserId: _noId,
          url: 'https://proxy.example',
          debug: debug,
        ),
        isA<HttpMealEstimator>(),
      );
    }
  });

  test('a non-https or unparsable URL does not crash the build', () {
    for (final url in ['http://proxy.example', 'https://', 'http://[', ':::']) {
      expect(
        buildMealEstimator(appUserId: _noId, url: url, debug: true),
        isA<FakeMealEstimator>(),
        reason: url,
      );
      expect(
        buildMealEstimator(appUserId: _noId, url: url, debug: false),
        isA<UnavailableMealEstimator>(),
        reason: url,
      );
    }
  });

  test('the test build has no URL or token baked in', () {
    expect(kProxyUrl, isEmpty);
    expect(kProxyToken, isEmpty);
    expect(kCloudProjectNumber, isEmpty);
  });

  test('the dev token is sent by debug builds only', () async {
    Future<Map<String, String>> headers(bool debug, String token) =>
        proxyHeaders(
          token: token,
          appUserId: _id,
          hasApiKey: true,
          debug: debug,
          session: (id) async => 'session-for-$id',
        );
    const user = r'$RCAnonymousID:abc123';
    final session = {
      'X-SnapCal-User': user,
      'X-SnapCal-Session': 'session-for-$user',
    };
    expect(await headers(true, 'tok'), {
      'X-SnapCal-User': user,
      'X-SnapCal-Dev-Token': 'tok',
    });
    expect(await headers(true, ''), session);
    expect(await headers(false, 'tok'), session);
    expect(await headers(false, ''), session);
  });

  test('release without a project number cannot scan', () async {
    await expectLater(
      proxyHeaders(token: 'tok', appUserId: _id, hasApiKey: true, debug: false),
      throwsA(
        isA<EstimateFailure>().having(
          (e) => e.kind,
          'kind',
          EstimateFailureKind.unavailable,
        ),
      ),
    );
  });

  test('a release build with a bad project number says unavailable', () async {
    final photo = PreparedPhoto(jpeg: kTinyJpeg, width: 1, height: 1);
    for (final number in ['', 'abc', '0', '-5']) {
      final estimator = buildMealEstimator(
        appUserId: _id,
        hasApiKey: true,
        url: 'https://proxy.invalid',
        token: 'tok',
        cloudProjectNumber: number,
        debug: false,
      );
      await expectLater(
        estimator.estimate(photo, locale: 'en'),
        throwsA(
          isA<EstimateFailure>().having(
            (e) => e.kind,
            'kind',
            EstimateFailureKind.unavailable,
          ),
        ),
        reason: number,
      );
    }
  });

  test('no ID in release: a failure, never a made-up ID', () async {
    for (final (hasApiKey, kind) in [
      (true, EstimateFailureKind.server),
      (false, EstimateFailureKind.unavailable),
    ]) {
      for (final appUserId in [_noId, () async => '']) {
        await expectLater(
          proxyHeaders(
            token: 'tok',
            appUserId: appUserId,
            hasApiKey: hasApiKey,
            debug: false,
          ),
          throwsA(isA<EstimateFailure>().having((e) => e.kind, 'kind', kind)),
        );
      }
    }
  });

  test('no ID in debug: the fixed debug ID', () async {
    expect(
      await proxyHeaders(
        token: '',
        appUserId: _noId,
        hasApiKey: false,
        debug: true,
      ),
      {'X-SnapCal-User': kDebugAppUserId},
    );
  });

  test(
    'the client sends the header, or nothing at all without an ID',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final users = <String?>[];
      server.listen((request) async {
        users.add(request.headers.value('X-SnapCal-User'));
        await request.drain<void>();
        request.response.statusCode = HttpStatus.tooManyRequests;
        await request.response.close();
      });
      HttpMealEstimator estimator(Future<String?> Function() appUserId) =>
          HttpMealEstimator.forTest(
            Uri.parse('http://127.0.0.1:${server.port}'),
            extraHeaders: () => proxyHeaders(
              token: '',
              appUserId: appUserId,
              hasApiKey: true,
              debug: false,
              session: (_) async => 's',
            ),
          );
      final photo = PreparedPhoto(jpeg: kTinyJpeg, width: 1, height: 1);
      Matcher fails(EstimateFailureKind kind) =>
          throwsA(isA<EstimateFailure>().having((e) => e.kind, 'kind', kind));

      await expectLater(
        estimator(_id).estimate(photo, locale: 'en'),
        fails(EstimateFailureKind.quota),
      );
      await expectLater(
        estimator(_noId).estimate(photo, locale: 'en'),
        fails(EstimateFailureKind.server),
      );
      expect(users, [r'$RCAnonymousID:abc123']);
    },
  );
}
