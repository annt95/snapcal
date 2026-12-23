import 'package:flutter/services.dart';
import 'package:snapcal/core/platform/platform_channel.dart';

/// Why there is no integrity token.
enum IntegrityError {
  network,

  /// No usable Play Store or Play services on this device.
  unsupported,
  other,
}

class IntegrityException implements Exception {
  const IntegrityException(this.error);
  final IntegrityError error;
}

/// A Play Integrity standard token whose `requestHash` is the SHA-256 of
/// [payload] (`PlayIntegrity.kt` hashes it). Throws [IntegrityException].
Future<String> requestIntegrityToken({
  required int cloudProjectNumber,
  required String payload,
}) async {
  try {
    final token = await platformChannel.invokeMethod<String>('integrityToken', {
      'cloudProjectNumber': cloudProjectNumber,
      'payload': payload,
    });
    if (token == null || token.isEmpty) {
      throw const IntegrityException(IntegrityError.other);
    }
    return token;
  } on PlatformException catch (e) {
    throw IntegrityException(switch (e.code) {
      'network' => IntegrityError.network,
      'unsupported' => IntegrityError.unsupported,
      _ => IntegrityError.other,
    });
  } on MissingPluginException {
    throw const IntegrityException(IntegrityError.other);
  }
}
