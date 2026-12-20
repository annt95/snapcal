import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:snapcal/core/killable_isolate.dart';
import 'package:snapcal/features/capture/domain/prepared_photo.dart';
import 'package:snapcal/features/estimate/domain/estimate_failure.dart';
import 'package:snapcal/features/estimate/domain/estimate_parser.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/domain/meal_estimator.dart';

/// Most bytes read from any proxy response (contract: 64 KiB). A longer body
/// is a `server` failure, so a broken or hostile host cannot fill memory.
const int kMaxResponseBytes = 64 * 1024;

/// Languages the proxy accepts for item names; anything else is sent as `en`.
const Set<String> kProxyLocales = {'en', 'vi', 'id', 'es', 'pt'};

/// App version for the `X-SnapCal-Client` header (`package_info_plus` is not an
/// approved dependency, so CI passes it as a define).
const String _kClientVersion = String.fromEnvironment(
  'APP_VERSION',
  defaultValue: 'dev',
);

/// Calls `POST {base}/api/estimate` (see `contract/estimate/README.md`).
///
/// No automatic retry: every call that reaches the model costs money, so the
/// user decides whether to try again.
class HttpMealEstimator implements MealEstimator {
  /// [base] must be `https`. [extraHeaders] is the seam for Phase 3 (Play
  /// Integrity token, RevenueCat app user ID, the Phase 1 dev token); it is
  /// asked on every call and can never override `Content-Type`.
  HttpMealEstimator(
    Uri base, {
    HttpClient Function()? clientFactory,
    Future<Map<String, String>> Function()? extraHeaders,
    Duration timeout = const Duration(seconds: 55),
  }) : this._(
         base,
         clientFactory: clientFactory,
         extraHeaders: extraHeaders,
         timeout: timeout,
         requireHttps: true,
       );

  /// Tests reach a loopback `http` server through this; it only skips the
  /// https check. An architecture test keeps `lib/` from calling it.
  @visibleForTesting
  HttpMealEstimator.forTest(
    Uri base, {
    Future<Map<String, String>> Function()? extraHeaders,
    Duration timeout = const Duration(seconds: 55),
  }) : this._(
         base,
         clientFactory: null,
         extraHeaders: extraHeaders,
         timeout: timeout,
         requireHttps: false,
       );

  HttpMealEstimator._(
    this._base, {
    required HttpClient Function()? clientFactory,
    required Future<Map<String, String>> Function()? extraHeaders,
    required Duration timeout,
    required bool requireHttps,
  }) : _clientFactory = clientFactory ?? HttpClient.new,
       _extraHeaders = extraHeaders,
       _timeout = timeout {
    if (requireHttps && _base.scheme != 'https') {
      throw ArgumentError.value(_base.scheme, 'base', 'must be https');
    }
  }

  final Uri _base;
  final HttpClient Function() _clientFactory;
  final Future<Map<String, String>> Function()? _extraHeaders;
  final Duration _timeout;

  @override
  Future<MealEstimate> estimate(
    PreparedPhoto photo, {
    required String locale,
    CancelToken? cancel,
  }) async {
    cancel?.throwIfCancelled();
    final client = _clientFactory()
      ..connectionTimeout = const Duration(seconds: 10);
    cancel?.onCancel(() => client.close(force: true));
    try {
      final extra = await _extraHeaders?.call() ?? const {};
      cancel?.throwIfCancelled();
      return await _call(client, photo, locale, extra).timeout(_timeout);
    } on TimeoutException {
      throw const EstimateFailure(EstimateFailureKind.timeout);
    } on SocketException {
      _throwIfCancelled(cancel);
      throw const EstimateFailure(EstimateFailureKind.network);
    } on HandshakeException {
      _throwIfCancelled(cancel);
      throw const EstimateFailure(EstimateFailureKind.network);
    } on HttpException {
      _throwIfCancelled(cancel);
      throw const EstimateFailure(EstimateFailureKind.network);
    } on FormatException {
      throw const EstimateFailure(EstimateFailureKind.server);
    } on EstimateFailure {
      rethrow;
    } on CancelledException {
      rethrow;
    } catch (_) {
      // Nothing raw may escape: a throwing extraHeaders or any other
      // unexpected error is a server-side failure to the caller.
      _throwIfCancelled(cancel);
      throw const EstimateFailure(EstimateFailureKind.server);
    } finally {
      client.close(force: true);
    }
  }

  static void _throwIfCancelled(CancelToken? cancel) {
    if (cancel != null && cancel.isCancelled) throw const CancelledException();
  }

  Uri _uri(String locale) {
    final code = locale.toLowerCase().split(RegExp('[-_]')).first;
    return _base.replace(
      pathSegments: [
        ..._base.pathSegments.where((s) => s.isNotEmpty),
        'api',
        'estimate',
      ],
      queryParameters: {'locale': kProxyLocales.contains(code) ? code : 'en'},
    );
  }

  Future<MealEstimate> _call(
    HttpClient client,
    PreparedPhoto photo,
    String locale,
    Map<String, String> extra,
  ) async {
    final request = await client.postUrl(_uri(locale));
    // Never follow a redirect: dart:io may turn a 303 into a GET and resend
    // custom headers (the dev token) to wherever `Location` points.
    request
      ..followRedirects = false
      ..maxRedirects = 0;
    extra.forEach(request.headers.set);
    request.headers
      ..set(HttpHeaders.contentTypeHeader, 'image/jpeg')
      ..set('X-SnapCal-Client', 'android/$_kClientVersion');
    request.contentLength = photo.jpeg.length;
    request.add(photo.jpeg);
    final response = await request.close();
    if (response.statusCode >= 300 && response.statusCode < 400) {
      await response.drain<void>();
      throw const EstimateFailure(EstimateFailureKind.server);
    }
    final body = await _readCapped(response);
    if (response.statusCode == HttpStatus.ok) {
      return switch (parseEstimateResponse(body)) {
        EstimateSuccess(:final estimate) => estimate,
        EstimateNotFood() => throw const EstimateFailure(
          EstimateFailureKind.notFood,
        ),
      };
    }
    throw EstimateFailure(_kindForError(response.statusCode));
  }

  /// Reads at most [kMaxResponseBytes]; a longer body aborts the call.
  Future<String> _readCapped(HttpClientResponse response) async {
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response) {
      bytes.add(chunk);
      if (bytes.length > kMaxResponseBytes) {
        throw const EstimateFailure(EstimateFailureKind.server);
      }
    }
    return utf8.decode(bytes.takeBytes());
  }

  /// Contract table, by status: 422 not food, 429 quota, 504 timeout; every
  /// other non-200 (401, 413, 415, 5xx, anything unknown) is `server`.
  static EstimateFailureKind _kindForError(int status) => switch (status) {
    HttpStatus.unprocessableEntity => EstimateFailureKind.notFood,
    HttpStatus.tooManyRequests => EstimateFailureKind.quota,
    HttpStatus.gatewayTimeout => EstimateFailureKind.timeout,
    _ => EstimateFailureKind.server,
  };
}
