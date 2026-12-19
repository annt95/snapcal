import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:snapcal/features/pro/domain/paywall_source.dart';

/// The `/paywall` location for [source]. Only the enum's fixed wire name goes
/// into the query, never caller-supplied text.
String paywallLocation(PaywallSource source) => Uri(
  path: '/paywall',
  queryParameters: {kPaywallSourceQueryKey: source.wire},
).toString();

/// Every route to the Pro screen goes through here (FR-TRK-03 AC1).
Future<void> openPaywall(BuildContext context, PaywallSource source) async {
  await context.push<Object?>(paywallLocation(source));
}
