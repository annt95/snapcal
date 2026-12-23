import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:snapcal/core/platform/play_integrity.dart';
import 'package:snapcal/features/estimate/data/http_meal_estimator.dart';
import 'package:snapcal/features/estimate/domain/estimate_failure.dart';

/// First line of the text whose hash binds an integrity token to a user; the
/// proxy rebuilds it (see `contract/estimate/README.md`).
const String kSessionPayloadPrefix = 'snapcal-session-v1\n';

/// Trades a Play Integrity token for the proxy's session token
/// (`POST {base}/api/session`) and keeps it in memory until it is about to
/// expire. Never logs either token or the user ID. Throws [EstimateFailure].
class SessionClient {
  SessionClient(
    Uri base, {
    required Future<String> Function(String payload) integrityToken,
    DateTime Function() now = DateTime.now,
    Duration timeout = const Duration(seconds: 30),
  }) : this._(base, integrityToken, now, timeout, requireHttps: true);

  /// Loopback `http` for tests only.
  @visibleForTesting
  SessionClient.forTest(
    Uri base, {
    required Future<String> Function(String payload) integrityToken,
    DateTime Function() now = DateTime.now,
    Duration timeout = const Duration(seconds: 30),
  }) : this._(base, integrityToken, now, timeout, requireHttps: false);

  SessionClient._(
    this._base,
    this._integrityToken,
    this._now,
    this._timeout, {
    required bool requireHttps,
  }) {
    if (requireHttps && _base.scheme != 'https') {
      throw ArgumentError.value(_base.scheme, 'base', 'must be https');
    }
  }

  /// Fetch a new token this long before the server would refuse the old one.
  static const Duration _margin = Duration(minutes: 1);

  final Uri _base;
  final Future<String> Function(String payload) _integrityToken;
  final DateTime Function() _now;
  final Duration _timeout;
  ({String userId, String token, DateTime until})? _cached;
  final Map<String, Future<String>> _inFlight = {};

  /// Forgets the token, after the proxy refused it.
  void invalidate() => _cached = null;

  /// Callers that ask while a fetch is running get that fetch, so one scan
  /// costs one Play Integrity request. A failure is not kept. A caller that
  /// stops waiting does not stop the fetch for the others.
  Future<String> token(String userId) {
    final cached = _cached;
    if (cached != null &&
        cached.userId == userId &&
        _now().isBefore(cached.until)) {
      return Future.value(cached.token);
    }
    // The block body matters: returning the removed future would make
    // whenComplete wait for itself.
    return _inFlight[userId] ??= _request(userId).whenComplete(() {
      _inFlight.remove(userId);
    });
  }

  Future<String> _request(String userId) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      return await _fetch(client, userId).timeout(_timeout);
    } on IntegrityException catch (e) {
      throw EstimateFailure(switch (e.error) {
        IntegrityError.network => EstimateFailureKind.network,
        IntegrityError.unsupported => EstimateFailureKind.integrity,
        IntegrityError.other => EstimateFailureKind.server,
      });
    } on TimeoutException {
      throw const EstimateFailure(EstimateFailureKind.timeout);
    } on SocketException {
      throw const EstimateFailure(EstimateFailureKind.network);
    } on HandshakeException {
      throw const EstimateFailure(EstimateFailureKind.network);
    } on HttpException {
      throw const EstimateFailure(EstimateFailureKind.network);
    } on FormatException {
      throw const EstimateFailure(EstimateFailureKind.server);
    } finally {
      client.close(force: true);
    }
  }

  Future<String> _fetch(HttpClient client, String userId) async {
    final integrity = await _integrityToken('$kSessionPayloadPrefix$userId');
    final request = await client.postUrl(
      _base.replace(
        pathSegments: [
          ..._base.pathSegments.where((s) => s.isNotEmpty),
          'api',
          'session',
        ],
      ),
    );
    // As in HttpMealEstimator: never resend these headers to a redirect.
    request
      ..followRedirects = false
      ..maxRedirects = 0;
    final body = utf8.encode(jsonEncode({'integrityToken': integrity}));
    request.headers
      ..set(HttpHeaders.contentTypeHeader, 'application/json')
      ..set('X-SnapCal-User', userId);
    request.contentLength = body.length;
    request.add(body);
    final response = await request.close();
    if (response.statusCode != HttpStatus.ok) {
      throw EstimateFailure(switch (response.statusCode) {
        HttpStatus.forbidden => EstimateFailureKind.integrity,
        HttpStatus.gatewayTimeout => EstimateFailureKind.timeout,
        _ => EstimateFailureKind.server,
      });
    }
    final json = jsonDecode(await readCapped(response));
    if (json case {
      'token': final String token,
      'expiresIn': final int seconds,
    } when token.isNotEmpty) {
      _cached = (
        userId: userId,
        token: token,
        until: _now().add(Duration(seconds: seconds) - _margin),
      );
      return token;
    }
    throw const EstimateFailure(EstimateFailureKind.server);
  }
}
