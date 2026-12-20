import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/core/killable_isolate.dart';
import 'package:snapcal/features/capture/domain/prepared_photo.dart';
import 'package:snapcal/features/estimate/data/http_meal_estimator.dart';
import 'package:snapcal/features/estimate/domain/estimate_failure.dart';

import '../../../helpers/fakes.dart';

String _fixture(String name) =>
    File('contract/estimate/$name').readAsStringSync();

class _Seen {
  String? method;
  String? path;
  Map<String, String> query = {};
  String? contentType;
  String? client;
  String? token;
  List<int> body = [];
}

void main() {
  final photo = PreparedPhoto(jpeg: kTinyJpeg, width: 1, height: 1);
  late HttpServer server;
  late _Seen seen;
  late Future<void> Function(HttpRequest request) handler;

  setUp(() async {
    seen = _Seen();
    handler = (r) async => r.response.close();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      seen
        ..method = request.method
        ..path = request.uri.path
        ..query = request.uri.queryParameters
        ..contentType = request.headers.value('content-type')
        ..client = request.headers.value('x-snapcal-client')
        ..token = request.headers.value('x-snapcal-dev-token')
        ..body = await request.fold<List<int>>([], (a, b) => a..addAll(b));
      await handler(request);
    });
  });

  tearDown(() => server.close(force: true));

  Uri base() => Uri.parse('http://127.0.0.1:${server.port}');

  void reply(int status, String body) {
    handler = (r) async {
      r.response
        ..statusCode = status
        ..headers.contentType = ContentType.json
        ..write(body);
      await r.response.close();
    };
  }

  Future<EstimateFailureKind> failureOf(
    HttpMealEstimator estimator, {
    CancelToken? cancel,
  }) async {
    try {
      await estimator.estimate(photo, locale: 'vi', cancel: cancel);
    } on EstimateFailure catch (e) {
      return e.kind;
    }
    fail('expected an EstimateFailure');
  }

  test(
    'sends the JPEG, content type, locale, client and extra headers',
    () async {
      reply(200, _fixture('ok_pho.json'));
      final m = await HttpMealEstimator.forTest(
        base(),
        extraHeaders: () async => {
          'X-SnapCal-Dev-Token': 'tok',
          'Content-Type': 'text/plain',
        },
      ).estimate(photo, locale: 'vi');
      expect(m.items.map((i) => i.name), ['Phở bò', 'Quẩy']);
      expect(seen.method, 'POST');
      expect(seen.path, '/api/estimate');
      expect(seen.query, {'locale': 'vi'});
      expect(seen.contentType, 'image/jpeg');
      expect(seen.client, startsWith('android/'));
      expect(seen.token, 'tok');
      expect(seen.body, photo.jpeg);
    },
  );

  test('no dev token header unless extraHeaders supplies one', () async {
    reply(200, _fixture('ok_pho.json'));
    await HttpMealEstimator.forTest(base()).estimate(photo, locale: 'en');
    expect(seen.token, isNull);
  });

  test('locale is whitelisted and falls back to en', () async {
    reply(200, _fixture('ok_pho.json'));
    final e = HttpMealEstimator.forTest(base());
    for (final (given, sent) in [
      ('pt', 'pt'),
      ('es_MX', 'es'),
      ('ID', 'id'),
      ('fr', 'en'),
      ('', 'en'),
      ('en&x=1', 'en'),
    ]) {
      await e.estimate(photo, locale: given);
      expect(seen.query, {'locale': sent}, reason: given);
    }
  });

  test('the public constructor refuses http', () {
    expect(
      () => HttpMealEstimator(Uri.parse('http://x.test')),
      throwsArgumentError,
    );
    expect(
      () => HttpMealEstimator(Uri.parse('https://x.test')),
      returnsNormally,
    );
  });

  test('a ok_rice_plate body is parsed and widened', () async {
    reply(200, _fixture('ok_rice_plate.json'));
    final m = await HttpMealEstimator.forTest(
      base(),
    ).estimate(photo, locale: 'en');
    expect(m.items, isNotEmpty);
  });

  test('not_food body is notFood', () async {
    reply(200, _fixture('not_food.json'));
    expect(
      await failureOf(HttpMealEstimator.forTest(base())),
      EstimateFailureKind.notFood,
    );
  });

  test('off-contract 200 bodies are server failures', () async {
    for (final name in [
      'bad_missing_kcal.json',
      'bad_negative.json',
      'bad_grams_too_large.json',
      'bad_wrong_version.json',
    ]) {
      reply(200, _fixture(name));
      expect(
        await failureOf(HttpMealEstimator.forTest(base())),
        EstimateFailureKind.server,
        reason: name,
      );
    }
    reply(200, 'not json');
    expect(
      await failureOf(HttpMealEstimator.forTest(base())),
      EstimateFailureKind.server,
    );
  });

  test('statuses map as in the contract', () async {
    const expected = {
      400: EstimateFailureKind.server,
      401: EstimateFailureKind.server,
      413: EstimateFailureKind.server,
      415: EstimateFailureKind.server,
      422: EstimateFailureKind.notFood,
      429: EstimateFailureKind.quota,
      500: EstimateFailureKind.server,
      502: EstimateFailureKind.server,
      503: EstimateFailureKind.server,
      504: EstimateFailureKind.timeout,
      418: EstimateFailureKind.server,
    };
    for (final e in expected.entries) {
      reply(e.key, '{"error":{"code":"x"}}');
      expect(
        await failureOf(HttpMealEstimator.forTest(base())),
        e.value,
        reason: '${e.key}',
      );
    }
    reply(401, _fixture('error_unauthorized.json'));
    expect(
      await failureOf(HttpMealEstimator.forTest(base())),
      EstimateFailureKind.server,
    );
  });

  test('a server that never answers times out', () async {
    handler = (r) => Completer<void>().future;
    expect(
      await failureOf(
        HttpMealEstimator.forTest(
          base(),
          timeout: const Duration(milliseconds: 200),
        ),
      ),
      EstimateFailureKind.timeout,
    );
  });

  test('a refused connection is a network failure', () async {
    final port = server.port;
    await server.close(force: true);
    expect(
      await failureOf(
        HttpMealEstimator.forTest(Uri.parse('http://127.0.0.1:$port')),
      ),
      EstimateFailureKind.network,
    );
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  });

  test('a response over 64 KiB is a server failure', () async {
    reply(200, 'x' * (1024 * 1024));
    expect(
      await failureOf(HttpMealEstimator.forTest(base())),
      EstimateFailureKind.server,
    );
    reply(500, 'x' * (1024 * 1024));
    expect(
      await failureOf(HttpMealEstimator.forTest(base())),
      EstimateFailureKind.server,
    );
  });

  test('cancel aborts the call', () async {
    handler = (r) => Completer<void>().future;
    final token = CancelToken();
    final result = HttpMealEstimator.forTest(
      base(),
    ).estimate(photo, locale: 'en', cancel: token);
    final expectation = expectLater(result, throwsA(isA<CancelledException>()));
    await Future<void>.delayed(const Duration(milliseconds: 100));
    token.cancel();
    await expectation;
  });

  test('an already cancelled token never connects', () async {
    final token = CancelToken()..cancel();
    await expectLater(
      HttpMealEstimator.forTest(
        base(),
      ).estimate(photo, locale: 'en', cancel: token),
      throwsA(isA<CancelledException>()),
    );
    expect(seen.method, isNull);
  });

  test('utf8 body decodes', () async {
    reply(200, jsonEncode({'v': 1, 'status': 'not_food'}));
    expect(
      await failureOf(HttpMealEstimator.forTest(base())),
      EstimateFailureKind.notFood,
    );
  });

  test(
    'QA: chunked body without content-length over 64 KiB is server',
    () async {
      handler = (r) async {
        r.response.statusCode = 200;
        for (var i = 0; i < 80; i++) {
          r.response.add(List.filled(1024, 120));
        }
        await r.response.close();
      };
      expect(
        await failureOf(HttpMealEstimator.forTest(base())),
        EstimateFailureKind.server,
      );
    },
  );

  test('QA: connection dropped mid-body is network or server, not a raw '
      'exception', () async {
    handler = (r) async {
      final socket = await r.response.detachSocket(writeHeaders: false);
      socket.add(
        'HTTP/1.1 200 OK\r\ncontent-length: 5000\r\n\r\n{"v"'.codeUnits,
      );
      await socket.flush();
      socket.destroy();
    };
    final kind = await failureOf(HttpMealEstimator.forTest(base()));
    expect(
      kind,
      anyOf(EstimateFailureKind.network, EstimateFailureKind.server),
    );
  });

  test('QA: empty and non-utf8 200 bodies are server failures', () async {
    reply(200, '');
    expect(
      await failureOf(HttpMealEstimator.forTest(base())),
      EstimateFailureKind.server,
    );
    handler = (r) async {
      r.response
        ..statusCode = 200
        ..add([0xff, 0xfe, 0xfd]);
      await r.response.close();
    };
    expect(
      await failureOf(HttpMealEstimator.forTest(base())),
      EstimateFailureKind.server,
    );
  });

  test('QA: a redirect is not followed with the photo', () async {
    handler = (r) async {
      r.response
        ..statusCode = 307
        ..headers.set('location', 'http://127.0.0.1:1/x');
      await r.response.close();
    };
    expect(
      await failureOf(HttpMealEstimator.forTest(base())),
      EstimateFailureKind.server,
    );
  });

  test('QA: base path prefix is kept', () async {
    reply(200, _fixture('not_food.json'));
    await failureOf(HttpMealEstimator.forTest(base().replace(path: '/v1/')));
    expect(seen.path, '/v1/api/estimate');
  });

  test('QA: extra headers cannot spoof X-SnapCal-Client', () async {
    reply(200, _fixture('not_food.json'));
    await failureOf(
      HttpMealEstimator.forTest(
        base(),
        extraHeaders: () async => {'X-SnapCal-Client': 'evil'},
      ),
    );
    expect(seen.client, startsWith('android/'));
  });

  test(
    'QA: a throwing extraHeaders is a server failure, not a raw error',
    () async {
      reply(200, _fixture('ok_pho.json'));
      expect(
        await failureOf(
          HttpMealEstimator.forTest(
            base(),
            extraHeaders: () async => throw StateError('no token'),
          ),
        ),
        EstimateFailureKind.server,
      );
    },
  );

  test('302 and 303 are never followed and the token is not resent', () async {
    final target = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => target.close(force: true));
    var targetHits = 0;
    String? targetToken;
    target.listen((request) async {
      targetHits++;
      targetToken = request.headers.value('x-snapcal-dev-token');
      await request.response.close();
    });
    for (final status in [302, 303]) {
      handler = (r) async {
        r.response
          ..statusCode = status
          ..headers.set('location', 'http://127.0.0.1:${target.port}/x');
        await r.response.close();
      };
      expect(
        await failureOf(
          HttpMealEstimator.forTest(
            base(),
            extraHeaders: () async => {'X-SnapCal-Dev-Token': 'tok'},
          ),
        ),
        EstimateFailureKind.server,
        reason: '$status',
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(targetHits, 0);
    expect(targetToken, isNull);
  });
}
