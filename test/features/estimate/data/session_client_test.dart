import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/core/killable_isolate.dart';
import 'package:snapcal/core/platform/platform_channel.dart';
import 'package:snapcal/core/platform/play_integrity.dart';
import 'package:snapcal/features/capture/domain/prepared_photo.dart';
import 'package:snapcal/features/estimate/data/http_meal_estimator.dart';
import 'package:snapcal/features/estimate/data/session_client.dart';
import 'package:snapcal/features/estimate/domain/estimate_failure.dart';

import '../../../helpers/fakes.dart';

const _user = 'user-12345678';

Matcher _fails(EstimateFailureKind kind) =>
    throwsA(isA<EstimateFailure>().having((e) => e.kind, 'kind', kind));

/// A loopback proxy: `/api/session` hands out s1, s2, ...; `/api/estimate`
/// answers [estimateStatus] for the session token it got.
class _Proxy {
  late HttpServer server;
  int sessionStatus = 200;
  int Function(String? session) estimateStatus = (_) => 200;
  final integrityTokens = <String>[];
  final scans = <String?>[];
  final payloads = <String>[];
  var _issued = 0;

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      final bytes = await request.fold<List<int>>([], (a, b) => a..addAll(b));
      // The photo is not UTF-8; only the session body is read as text.
      final body = utf8.decode(bytes, allowMalformed: true);
      final response = request.response;
      if (request.uri.path == '/api/session') {
        integrityTokens.add(
          (jsonDecode(body) as Map)['integrityToken'] as String,
        );
        response.statusCode = sessionStatus;
        response.write(
          jsonEncode({'token': 's${++_issued}', 'expiresIn': 3600}),
        );
      } else {
        final session = request.headers.value('X-SnapCal-Session');
        scans.add(session);
        response.statusCode = estimateStatus(session);
        response.write(
          File('contract/estimate/ok_pho.json').readAsStringSync(),
        );
      }
      await response.close();
    });
  }

  Uri get uri => Uri.parse('http://127.0.0.1:${server.port}');

  SessionClient sessions({
    Future<String> Function(String)? integrity,
    DateTime Function() now = DateTime.now,
  }) => SessionClient.forTest(
    uri,
    now: now,
    integrityToken:
        integrity ??
        (payload) async {
          payloads.add(payload);
          return 'integrity';
        },
  );

  HttpMealEstimator estimator(
    SessionClient sessions, {
    Duration timeout = const Duration(seconds: 30),
    Duration headersTimeout = const Duration(seconds: 30),
  }) => HttpMealEstimator.forTest(
    uri,
    timeout: timeout,
    headersTimeout: headersTimeout,
    extraHeaders: () async => {
      'X-SnapCal-Session': await sessions.token(_user),
    },
    onUnauthorized: () {
      sessions.invalidate();
      return true;
    },
  );
}

final _photo = PreparedPhoto(jpeg: kTinyJpeg, width: 1, height: 1);

void main() {
  late _Proxy proxy;
  setUp(() async {
    proxy = _Proxy();
    await proxy.start();
  });

  test(
    'the token is fetched once and reused until it nearly expires',
    () async {
      var time = DateTime(2026);
      final sessions = proxy.sessions(now: () => time);
      expect(await sessions.token(_user), 's1');
      time = time.add(const Duration(minutes: 58));
      expect(await sessions.token(_user), 's1');
      time = time.add(const Duration(minutes: 2));
      expect(await sessions.token(_user), 's2');
      // Another user never gets this one's token.
      expect(await sessions.token('other-12345678'), 's3');
      expect(proxy.payloads.first, 'snapcal-session-v1\n$_user');
      expect(proxy.integrityTokens, ['integrity', 'integrity', 'integrity']);
    },
  );

  test('session endpoint answers map to failures', () async {
    for (final (status, kind) in [
      (403, EstimateFailureKind.integrity),
      // Not `quota`: it would open the paywall or say the scans are used up.
      (429, EstimateFailureKind.server),
      (504, EstimateFailureKind.timeout),
      (503, EstimateFailureKind.server),
      (302, EstimateFailureKind.server),
    ]) {
      proxy.sessionStatus = status;
      await expectLater(proxy.sessions().token(_user), _fails(kind));
    }
  });

  test('channel errors map to failures and nothing is sent', () async {
    for (final (error, kind) in [
      (IntegrityError.network, EstimateFailureKind.network),
      (IntegrityError.unsupported, EstimateFailureKind.integrity),
      (IntegrityError.other, EstimateFailureKind.server),
    ]) {
      final sessions = proxy.sessions(
        integrity: (_) async => throw IntegrityException(error),
      );
      await expectLater(
        proxy.estimator(sessions).estimate(_photo, locale: 'en'),
        _fails(kind),
      );
    }
    expect(proxy.integrityTokens, isEmpty);
    expect(proxy.scans, isEmpty);
  });

  test('a refused session token is replaced once', () async {
    proxy.estimateStatus = (s) => s == 's1' ? 401 : 200;
    final estimate = await proxy
        .estimator(proxy.sessions())
        .estimate(_photo, locale: 'en');
    expect(estimate.items, hasLength(2));
    expect(proxy.scans, ['s1', 's2']);
  });

  test('a second 401 is a server failure, not a loop', () async {
    proxy.estimateStatus = (_) => 401;
    await expectLater(
      proxy.estimator(proxy.sessions()).estimate(_photo, locale: 'en'),
      _fails(EstimateFailureKind.server),
    );
    expect(proxy.scans, ['s1', 's2']);
  });

  test('cancel during the token fetch ends the call at once', () async {
    final held = Completer<String>();
    final asked = Completer<void>();
    final sessions = proxy.sessions(
      integrity: (_) {
        asked.complete();
        return held.future;
      },
    );
    final cancel = CancelToken();
    final call = proxy
        .estimator(sessions)
        .estimate(_photo, locale: 'en', cancel: cancel);
    final expectation = expectLater(call, throwsA(isA<CancelledException>()));
    await asked.future;
    cancel.cancel();
    await expectation;
    held.complete('late');
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(proxy.scans, isEmpty);
  });

  test("a stuck token fetch ends at the headers' own deadline", () async {
    final sessions = proxy.sessions(
      integrity: (_) => Completer<String>().future,
    );
    await expectLater(
      proxy
          .estimator(sessions, headersTimeout: const Duration(milliseconds: 50))
          .estimate(_photo, locale: 'en'),
      _fails(EstimateFailureKind.timeout),
    );
    expect(proxy.scans, isEmpty);
  });

  test("a slow token fetch does not eat the scan's deadline", () async {
    proxy.estimateStatus = (s) => s == 's1' ? 401 : 200;
    final sessions = proxy.sessions(
      integrity: (_) async {
        await Future<void>.delayed(const Duration(milliseconds: 600));
        return 'integrity';
      },
    );
    // Both fetches (the first and the one after the 401) outlast the deadline.
    await proxy
        .estimator(sessions, timeout: const Duration(milliseconds: 500))
        .estimate(_photo, locale: 'en');
    expect(proxy.scans, ['s1', 's2']);
  });

  test('cancelling one caller leaves the shared fetch to the other', () async {
    final held = Completer<String>();
    var asked = 0;
    final sessions = proxy.sessions(
      integrity: (_) {
        asked++;
        return held.future;
      },
    );
    final cancel = CancelToken();
    final first = proxy
        .estimator(sessions)
        .estimate(_photo, locale: 'en', cancel: cancel);
    final second = proxy.estimator(sessions).estimate(_photo, locale: 'en');
    final cancelled = expectLater(first, throwsA(isA<CancelledException>()));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    cancel.cancel();
    await cancelled;
    held.complete('integrity');
    expect((await second).items, hasLength(2));
    expect(asked, 1);
    expect(proxy.scans, ['s1']);
  });

  test('a failed shared fetch is not kept', () async {
    proxy.sessionStatus = 503;
    final sessions = proxy.sessions();
    final a = sessions.token(_user);
    final b = sessions.token(_user);
    await Future.wait([
      expectLater(a, _fails(EstimateFailureKind.server)),
      expectLater(b, _fails(EstimateFailureKind.server)),
    ]);
    expect(proxy.integrityTokens, hasLength(1));
    proxy.sessionStatus = 200;
    expect(await sessions.token(_user), 's2');
  });

  test('two scans in a row share one session token', () async {
    final estimator = proxy.estimator(proxy.sessions());
    await estimator.estimate(_photo, locale: 'en');
    await estimator.estimate(_photo, locale: 'en');
    expect(proxy.integrityTokens, hasLength(1));
    expect(proxy.scans, ['s1', 's1']);
  });

  test('concurrent token fetches share one request', () async {
    final sessions = proxy.sessions();
    final both = await Future.wait([
      sessions.token(_user),
      sessions.token(_user),
    ]);
    expect(both, ['s1', 's1']);
    expect(await sessions.token(_user), 's1');
    expect(proxy.integrityTokens, hasLength(1));
  });

  test(
    "the client's own deadline is a timeout, and nothing is cached",
    () async {
      var stuck = true;
      final sessions = SessionClient.forTest(
        proxy.uri,
        timeout: const Duration(milliseconds: 200),
        integrityToken: (_) =>
            stuck ? Completer<String>().future : Future.value('integrity'),
      );
      await expectLater(
        sessions.token(_user),
        _fails(EstimateFailureKind.timeout),
      );
      stuck = false;
      expect(await sessions.token(_user), 's1');
    },
  );

  test(
    'every caller cancelled, then the fetch fails: nothing unhandled',
    () async {
      final held = Completer<String>();
      final sessions = proxy.sessions(integrity: (_) => held.future);
      final cancels = [CancelToken(), CancelToken()];
      final calls = [
        for (final cancel in cancels)
          expectLater(
            proxy
                .estimator(sessions)
                .estimate(_photo, locale: 'en', cancel: cancel),
            throwsA(isA<CancelledException>()),
          ),
      ];
      await Future<void>.delayed(const Duration(milliseconds: 20));
      for (final cancel in cancels) {
        cancel.cancel();
      }
      await Future.wait(calls);
      held.completeError(const IntegrityException(IntegrityError.network));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(proxy.scans, isEmpty);
    },
  );

  test('invalidate during a fetch keeps that fetch and its token', () async {
    final held = Completer<String>();
    var asked = 0;
    final sessions = proxy.sessions(
      integrity: (_) {
        asked++;
        return held.future;
      },
    );
    final first = sessions.token(_user);
    sessions.invalidate();
    final second = sessions.token(_user);
    held.complete('integrity');
    expect(await Future.wait([first, second]), ['s1', 's1']);
    expect(await sessions.token(_user), 's1');
    expect(asked, 1);
  });

  test('requestIntegrityToken maps the channel', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    addTearDown(
      () => messenger.setMockMethodCallHandler(platformChannel, null),
    );
    Future<String> ask() =>
        requestIntegrityToken(cloudProjectNumber: 123, payload: 'p');

    MethodCall? seen;
    messenger.setMockMethodCallHandler(platformChannel, (call) async {
      seen = call;
      return 'token';
    });
    expect(await ask(), 'token');
    expect(seen!.method, 'integrityToken');
    expect(seen!.arguments, {'cloudProjectNumber': 123, 'payload': 'p'});

    for (final (code, error) in [
      ('network', IntegrityError.network),
      ('unsupported', IntegrityError.unsupported),
      ('failed', IntegrityError.other),
    ]) {
      messenger.setMockMethodCallHandler(
        platformChannel,
        (_) async => throw PlatformException(code: code),
      );
      await expectLater(
        ask(),
        throwsA(isA<IntegrityException>().having((e) => e.error, 'e', error)),
      );
    }
    messenger.setMockMethodCallHandler(platformChannel, null);
    await expectLater(ask(), throwsA(isA<IntegrityException>()));
  });
}
