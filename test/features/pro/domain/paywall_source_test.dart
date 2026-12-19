import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/pro/domain/paywall_source.dart';

void main() {
  test('FR-TRK-03 AC2: wire names are stable', () {
    // Renaming a wire name orphans every row RevenueCat already holds.
    expect(PaywallSource.values.map((s) => s.wire).toList(), [
      'settings',
      'home',
      'scan_limit',
      'unknown',
    ]);
  });

  test('FR-TRK-03 AC2: wire names are unique lowercase snake_case', () {
    final wires = PaywallSource.values.map((s) => s.wire).toList();
    final snake = RegExp(r'^[a-z][a-z_]*$');
    expect(wires.every(snake.hasMatch), isTrue);
    expect(wires.toSet(), hasLength(4));
  });

  test(
    'FR-TRK-03 AC3: fromWire maps null, empty, unknown text and case variants '
    'to unknown',
    () {
      for (final value in [
        null,
        '',
        ' ',
        'SCAN_LIMIT',
        'scan-limit',
        'scan_limit ',
        '../etc',
        'a@b.com',
        'zzz',
      ]) {
        expect(
          PaywallSource.fromWire(value),
          PaywallSource.unknown,
          reason: '$value',
        );
      }
    },
  );

  test('FR-TRK-03 AC3: a 500-character value maps to unknown', () {
    expect(PaywallSource.fromWire('a' * 500), PaywallSource.unknown);
    expect(
      PaywallSource.fromWire('scan_limit${'x' * 500}'),
      PaywallSource.unknown,
    );
  });

  test('FR-TRK-03 AC2: every wire name round-trips', () {
    for (final s in PaywallSource.values) {
      expect(PaywallSource.fromWire(s.wire), s);
    }
  });

  test('FR-TRK-03 AC4: the result is always one of the fixed members', () {
    // The source is the enum's own wire name, never the text that was parsed.
    final parsed = PaywallSource.fromWire('a@b.com');
    expect(PaywallSource.values, contains(parsed));
    expect(parsed.wire, 'unknown');
  });
}
