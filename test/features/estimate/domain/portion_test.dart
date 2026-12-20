import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/estimate/domain/estimate_bounds.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/features/estimate/domain/portion.dart';

EstimatedItem item({
  String name = 'Rice',
  NutrientRange grams = const NutrientRange(150, 250),
  NutrientRange kcal = const NutrientRange(400, 600),
}) => EstimatedItem(
  name: name,
  grams: grams,
  kcal: kcal,
  protein: const NutrientRange(20, 30),
  carbs: const NutrientRange(40, 60),
  fat: const NutrientRange(10, 20),
);

MealEstimate meal(List<EstimatedItem> items) =>
    MealEstimate(items: items, confidence: EstimateConfidence.medium);

void main() {
  group('scaleItem', () {
    test('small / regular / large on 400-600 kcal', () {
      final base = item();
      expect(
        scaleItem(base, PortionSize.small.factor).kcal,
        const NutrientRange(300, 450),
      );
      expect(
        scaleItem(base, PortionSize.regular.factor).kcal,
        const NutrientRange(400, 600),
      );
      expect(
        scaleItem(base, PortionSize.large.factor).kcal,
        const NutrientRange(500, 750),
      );
    });

    test('every range scales and rounds outward, portion is recorded', () {
      final s = scaleItem(item(), 0.75);
      expect(s.grams, const NutrientRange(110, 190)); // 112.5-187.5
      expect(s.protein, const NutrientRange(15, 23)); // 15-22.5
      expect(s.carbs, const NutrientRange(30, 45));
      expect(s.fat, const NutrientRange(7, 15)); // 7.5-15
      expect(s.portion, 0.75);
      expect(s.name, 'Rice');
    });

    test('regular leaves an already rounded item unchanged', () {
      final base = item();
      final s = scaleItem(base, 1.0);
      expect(s.grams, base.grams);
      expect(s.kcal, base.kcal);
      expect(s.protein, base.protein);
      expect(s.carbs, base.carbs);
      expect(s.fat, base.fat);
    });

    test('large from the original is the same however often it is asked', () {
      final base = item();
      final first = scaleItem(base, PortionSize.large.factor);
      scaleItem(base, PortionSize.small.factor);
      expect(scaleItem(base, PortionSize.large.factor).kcal, first.kcal);
      // Scaling an already-scaled item would compound; callers must always
      // start from the original item.
      final compounded = scaleItem(
        scaleItem(base, PortionSize.small.factor),
        PortionSize.large.factor,
      );
      expect(compounded.kcal, isNot(first.kcal));
    });

    test('factor is clamped to 0.1 .. 5.0', () {
      final base = item();
      expect(scaleItem(base, 0).portion, kMinPortionFactor);
      expect(scaleItem(base, -3).portion, kMinPortionFactor);
      expect(scaleItem(base, 99).portion, kMaxPortionFactor);
      expect(scaleItem(base, double.nan).portion, 1.0);
      expect(scaleItem(base, 0).kcal, const NutrientRange(40, 60));
      expect(scaleItem(base, 99).kcal, const NutrientRange(2000, 3000));
    });

    test('stays inside the stored bounds even at the largest factor', () {
      final big = item(
        grams: const NutrientRange(2500, 3000),
        kcal: const NutrientRange(4000, 5000),
      );
      final s = scaleItem(big, kMaxPortionFactor);
      expect(s.grams.high, kMaxGramsPerItem);
      expect(s.kcal.high, kMaxKcalPerItem);
      expect(s.protein.high, lessThanOrEqualTo(kMaxMacroGramsPerItem));
      // And the result is still a storable item.
      expect(() => EstimatedItem.fromJson(s.toJson()), returnsNormally);
    });

    test('ranges stay at least +-20% wide after scaling', () {
      for (final factor in [0.1, 0.75, 1.0, 1.25, 3.3, 5.0]) {
        for (final base in [
          item(kcal: const NutrientRange(400, 600)),
          item(kcal: const NutrientRange(480, 720)),
          item(kcal: const NutrientRange(30, 50)),
        ]) {
          final r = scaleItem(base, factor).kcal;
          expect(
            (r.high - r.low) / 2,
            greaterThanOrEqualTo(kMinRelativeHalfWidth * r.mid - 1e-9),
            reason: 'factor $factor on ${base.kcal}',
          );
        }
      }
    });
  });

  group('scaleItem bounds keep the range wide', () {
    void expectWideAndInBounds(EstimatedItem s) {
      final ranges = {
        'grams': (s.grams, kMaxGramsPerItem),
        'kcal': (s.kcal, kMaxKcalPerItem),
        'protein': (s.protein, kMaxMacroGramsPerItem),
        'carbs': (s.carbs, kMaxMacroGramsPerItem),
        'fat': (s.fat, kMaxMacroGramsPerItem),
      };
      ranges.forEach((name, e) {
        final (r, bound) = e;
        expect(r.high, lessThanOrEqualTo(bound), reason: name);
        expect(
          (r.high - r.low) / 2,
          greaterThanOrEqualTo(kMinRelativeHalfWidth * r.mid - 1e-9),
          reason: name,
        );
      });
    }

    test('kcal 2000-3000 at 2.5 keeps +-20% under the kcal bound', () {
      final s = scaleItem(item(kcal: const NutrientRange(2000, 3000)), 2.5);
      expectWideAndInBounds(s);
      expect(s.kcal.high, lessThanOrEqualTo(kMaxKcalPerItem));
    });

    test('huge grams limit the factor for every range', () {
      final s = scaleItem(
        item(
          grams: const NutrientRange(2000, 3000),
          kcal: const NutrientRange(2000, 3000),
        ),
        kMaxPortionFactor,
      );
      expectWideAndInBounds(s);
      expect(s.portion, 1.0); // 3000 g high is already at the bound
    });

    test('typing 1 g on a 1000 g item gives the 0.1 clamp', () {
      final base = item(grams: const NutrientRange(900, 1100));
      final f = factorForGrams(base, 1);
      expect(f, closeTo(0.001, 1e-9));
      expect(scaleItem(base, f).portion, kMinPortionFactor);
    });
  });

  group('scaleItem edge cases (QA)', () {
    test('scaling is idempotent and never negative at the smallest factor', () {
      final s = scaleItem(item(kcal: const NutrientRange(0, 0)), 0.1);
      expect(s.kcal, NutrientRange.zero);
      expect(s.portion, 0.1);
    });

    test('a huge typed weight is clamped to factor 5, not rejected', () {
      expect(
        scaleItem(item(), factorForGrams(item(), 9999)).portion,
        kMaxPortionFactor,
      );
    });

    test('negative or infinite typed weight gives a usable factor', () {
      expect(factorForGrams(item(), double.infinity), 1.0);
      expect(
        scaleItem(item(), factorForGrams(item(), -50)).portion,
        kMinPortionFactor,
      );
    });
  });

  group('factorForGrams', () {
    test('200 g on 150-250 g is exactly regular', () {
      expect(factorForGrams(item(), 200), 1.0);
    });

    test('other weights are relative to the midpoint', () {
      expect(factorForGrams(item(), 100), 0.5);
      expect(factorForGrams(item(), 300), 1.5);
    });

    test('an item with no weight to compare with gives 1', () {
      final zero = item(grams: NutrientRange.zero);
      expect(factorForGrams(zero, 120), 1.0);
    });

    test('a weight that is not a number gives 1', () {
      expect(factorForGrams(item(), double.nan), 1.0);
    });
  });

  group('renameItem / removeItem', () {
    test('rename cleans the name and changes only that item', () {
      final m = meal([item(name: 'a'), item(name: 'b')]);
      final r = renameItem(m, 1, '  Noodles\u202E  ');
      expect(r.items.map((i) => i.name), ['a', 'Noodles']);
      expect(r.confidence, m.confidence);
    });

    test('rename to nothing usable, or out of range, changes nothing', () {
      final m = meal([item(name: 'a')]);
      expect(renameItem(m, 0, '  \u200B '), same(m));
      expect(renameItem(m, 5, 'x'), same(m));
      expect(renameItem(m, -1, 'x'), same(m));
    });

    test('rename strips bidi marks, separators and invisible characters', () {
      const bad = '\u200E\u200F\u061C\u2028\u2029\u2060\u00AD';
      final r = renameItem(meal([item(name: 'a')]), 0, 'No${bad}odles');
      expect(r.items.single.name, 'Noodles');
    });

    test('rename keeps at most kMaxNameLength characters', () {
      final r = renameItem(meal([item()]), 0, 'x' * 200);
      expect(r.items.single.name.length, kMaxNameLength);
    });

    test('remove drops the item and totals follow', () {
      final m = meal([
        item(name: 'a', kcal: const NutrientRange(100, 200)),
        item(name: 'b', kcal: const NutrientRange(50, 70)),
      ]);
      expect(m.totals.kcal, const NutrientRange(150, 270));
      final r = removeItem(m, 0);
      expect(r.items.map((i) => i.name), ['b']);
      expect(r.totals.kcal, const NutrientRange(50, 70));
    });

    test('the last item cannot be removed', () {
      final m = meal([item()]);
      expect(removeItem(m, 0), same(m));
    });
  });
}
