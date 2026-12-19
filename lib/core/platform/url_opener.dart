import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snapcal/core/platform/platform_channel.dart';

/// Google Play subscriptions management URL fallback when RevenueCat has not
/// supplied a customer-specific `managementURL`.
const kPlaySubscriptionsUrl =
    'https://play.google.com/store/account/subscriptions';

/// Opens external HTTPS URLs via our own `snapcal/platform` channel (OQ-N8
/// fallback without adding `url_launcher`). Returns `false` if no handler can
/// open the URL or the URL is not HTTPS; callers show fallback instructions.
class UrlOpener {
  const UrlOpener();

  Future<bool> openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return false;
    try {
      final ok = await platformChannel.invokeMethod<bool>('openUrl', url);
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }
}

final urlOpenerProvider = Provider<UrlOpener>((ref) => const UrlOpener());
