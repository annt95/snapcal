import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';

void main() {
  group('ordered', () {
    test('swaps a reversed pair and clamps negatives to 0', () {
      expect(NutrientRange.ordered(600, 500), const NutrientRange(500, 600));
      expect(NutrientRange.ordered(-5, 10), const NutrientRange(0, 10));
      expect(NutrientRange.ordered(-5, -2), NutrientRange.zero);
    });
  });

  group('widened (the +-20% rule)', () {
    // input pair -> expected [low, high]
    final table = <(List<double>, List<double>)>[
      ([500, 500], [400, 600]),
      ([480, 520], [400, 600]),
      ([400, 600], [400, 600]),
      ([300, 900], [300, 900]),
      ([0, 0], [0, 0]),
      ([0, 10], [0, 10]),
      ([600, 500], [440, 660]),
      ([-5, 10], [0, 10]),
    ];
    for (final (input, expected) in table) {
      test('$input -> $expected', () {
        final r = NutrientRange.ordered(input[0], input[1]).widened();
        expect(r.low, closeTo(expected[0], 1e-9));
        expect(r.high, closeTo(expected[1], 1e-9));
      });
    }

    test('a wide range is returned as is', () {
      const r = NutrientRange(100, 300);
      expect(identical(r.widened(), r), isTrue);
    });
  });

  group('roundedOutward', () {
    test('low floors and high ceils to the step', () {
      expect(
        const NutrientRange(423, 561).roundedOutward(10),
        const NutrientRange(420, 570),
      );
      expect(
        const NutrientRange(161, 239).roundedOutward(5),
        const NutrientRange(160, 240),
      );
      expect(
        const NutrientRange(0.4, 0.6).roundedOutward(1),
        const NutrientRange(0, 1),
      );
    });

    test('a value already on the step stays, despite float noise', () {
      expect(
        const NutrientRange(
          400.00000000000006,
          599.9999999999999,
        ).roundedOutward(10),
        const NutrientRange(400, 600),
      );
    });

    test('never narrows the widened range', () {
      for (final v in [37.0, 233.0, 501.0, 999.0]) {
        final wide = NutrientRange(v, v).widened();
        final rounded = wide.roundedOutward(10);
        expect(rounded.low, lessThanOrEqualTo(wide.low));
        expect(rounded.high, greaterThanOrEqualTo(wide.high));
      }
    });
  });

  test('scaled multiplies both ends', () {
    expect(
      const NutrientRange(100, 200).scaled(1.5),
      const NutrientRange(150, 300),
    );
    expect(const NutrientRange(100, 200).scaled(0), NutrientRange.zero);
  });

  test('+ adds low to low and high to high', () {
    expect(
      const NutrientRange(100, 200) + const NutrientRange(10, 30),
      const NutrientRange(110, 230),
    );
    expect(
      const NutrientRange(1, 2) + NutrientRange.zero,
      const NutrientRange(1, 2),
    );
  });

  test('mid, equality and JSON', () {
    expect(const NutrientRange(400, 600).mid, 500);
    expect(const NutrientRange(1, 2), const NutrientRange(1, 2));
    expect(const NutrientRange(1, 2).toJson(), [1, 2]);
  });

  group('cappedAt', () {
    test('leaves a range at or under the cap unchanged', () {
      expect(
        const NutrientRange(400, 600).cappedAt(600),
        const NutrientRange(400, 600),
      );
    });
    test('scales a range above the cap so high equals the cap', () {
      final r = const NutrientRange(4000, 6000).cappedAt(5000);
      expect(r.high, 5000);
      expect(r.low, closeTo(3333.33, 0.01));
    });
    test('keeps a widened range at least +-20% after capping', () {
      final r = const NutrientRange(5000, 5000).widened().cappedAt(5000);
      expect((r.high - r.low) / 2, greaterThanOrEqualTo(0.2 * r.mid - 1e-9));
    });
  });
}
