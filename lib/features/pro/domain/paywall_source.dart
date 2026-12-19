/// Why the Pro screen was opened (FR-TRK-03). The wire names are stored by
/// RevenueCat and must never be renamed once shipped.
enum PaywallSource {
  settings('settings'),
  home('home'),
  scanLimit('scan_limit'),
  unknown('unknown');

  const PaywallSource(this.wire);
  final String wire;

  /// THE parser: absent or unrecognised values become [unknown] (AC3). The
  /// result is always one of the fixed members, never the input text.
  static PaywallSource fromWire(String? value) {
    for (final s in values) {
      if (s.wire == value) return s;
    }
    return unknown;
  }
}

/// Query parameter that carries the source on the `/paywall` route.
const kPaywallSourceQueryKey = 'from';

/// Names the paywall design; a redesign gets a new id.
const kPaywallDesignId = 'pro_v1';

/// The `paywallId` sent with a custom paywall impression. Built from the
/// enum's wire name only, never from the route or any user text.
String paywallIdFor(PaywallSource source) => '$kPaywallDesignId:${source.wire}';

/// RevenueCat subscriber attribute key for the paywall source at purchase
/// start (FR-TRK-04). No leading `$` (those keys are reserved by RevenueCat).
const kPaywallSourceAttributeKey = 'paywall_source';
