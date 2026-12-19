import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:snapcal/features/home/presentation/home_screen.dart';
import 'package:snapcal/features/pro/domain/paywall_source.dart';
import 'package:snapcal/features/pro/presentation/open_paywall.dart';
import 'package:snapcal/features/pro/presentation/paywall_screen.dart';

import '../../../helpers/fakes.dart';

/// Pushes [location] on the app's real router.
Future<void> _push(WidgetTester tester, String location) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).push(location);
  await tester.pumpAndSettle();
}

void main() {
  test('FR-TRK-03: paywallLocation builds /paywall?from=<wire>', () {
    for (final s in PaywallSource.values) {
      expect(paywallLocation(s), '/paywall?from=${s.wire}');
    }
  });

  testWidgets('FR-TRK-03 AC3: bare /paywall opens the paywall with unknown', (
    tester,
  ) async {
    await pumpApp(tester);
    await _push(tester, '/paywall');
    expectPaywallFrom(tester, PaywallSource.unknown);
  });

  testWidgets(
    'FR-TRK-03 AC3: unparseable from opens the paywall with unknown',
    (tester) async {
      for (final from in ['zzz', '', 'a%40b.com', 'x' * 500, 'SCAN_LIMIT']) {
        await pumpApp(tester);
        await _push(tester, '/paywall?from=$from');
        expectPaywallFrom(tester, PaywallSource.unknown);
      }
    },
  );

  testWidgets('FR-TRK-03 AC3: odd query shapes still open the paywall', (
    tester,
  ) async {
    // Repeated key (last wins, as Uri.queryParameters does), encoded wire, extra params, fragment.
    final cases = {
      '/paywall?from=home&from=zzz': PaywallSource.unknown,
      '/paywall?from=zzz&from=home': PaywallSource.home,
      '/paywall?from=%73can_limit': PaywallSource.scanLimit,
      '/paywall?x=1&from=settings': PaywallSource.settings,
      '/paywall?from=%00': PaywallSource.unknown,
      '/paywall?From=home': PaywallSource.unknown,
    };
    for (final c in cases.entries) {
      await pumpApp(tester);
      await _push(tester, c.key);
      expectPaywallFrom(tester, c.value);
    }
  });

  testWidgets('FR-TRK-03: Close from a sourced paywall returns to Home', (
    tester,
  ) async {
    await pumpApp(tester);
    await _push(tester, paywallLocation(PaywallSource.settings));
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(PaywallScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('FR-TRK-03: a known from reaches the screen', (tester) async {
    await pumpApp(tester);
    await _push(tester, paywallLocation(PaywallSource.scanLimit));
    expectPaywallFrom(tester, PaywallSource.scanLimit);
  });
}
