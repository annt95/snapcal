import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/onboarding/domain/target_rules.dart';

void main() {
  group('checkTarget', () {
    const table = <String, TargetCheck>{
      '': TargetCheck.none,
      '   ': TargetCheck.none,
      'abc': TargetCheck.invalid,
      '12a0': TargetCheck.invalid,
      '-1500': TargetCheck.invalid,
      '-5': TargetCheck.invalid,
      '1500.5x': TargetCheck.invalid,
      '0': TargetCheck.outOfRange,
      '499': TargetCheck.outOfRange,
      '500': TargetCheck.needsConfirmation,
      '1000': TargetCheck.needsConfirmation,
      '1199': TargetCheck.needsConfirmation,
      '1200': TargetCheck.ok,
      '2000': TargetCheck.ok,
      '2,000': TargetCheck.ok,
      '2.000': TargetCheck.ok,
      '2 000': TargetCheck.ok,
      ' 1800 ': TargetCheck.ok,
      '10000': TargetCheck.ok,
      '10001': TargetCheck.outOfRange,
      '99999999999999999999999': TargetCheck.outOfRange,
    };
    table.forEach((input, expected) {
      test('"$input" -> $expected', () {
        expect(checkTarget(input), expected);
      });
    });
  });

  test('parseTarget reads the same inputs checkTarget accepts', () {
    expect(parseTarget('2,000'), 2000);
    expect(parseTarget('1 199'), 1199);
    expect(parseTarget('abc'), isNull);
    expect(parseTarget(''), isNull);
    expect(parseTarget('-5'), isNull);
  });

  test('every preset is at or above the minimum SnapCal suggests', () {
    expect(kMinSuggestedTargetKcal, 1200);
    for (final preset in kTargetPresets) {
      expect(preset, greaterThanOrEqualTo(kMinSuggestedTargetKcal));
      expect(checkTarget('$preset'), TargetCheck.ok);
    }
  });
}
