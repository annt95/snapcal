import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/features/meal_log/domain/favourite.dart';

EstimatedItem item(String name, double kcalLow, double kcalHigh) =>
    EstimatedItem(
      name: name,
      grams: const NutrientRange(100, 200),
      kcal: NutrientRange(kcalLow, kcalHigh),
      protein: const NutrientRange(1, 2),
      carbs: const NutrientRange(10, 20),
      fat: const NutrientRange(0, 1),
    );

void main() {
  test('totals are the sum of the item ranges', () {
    final m = MealEstimate(
      items: [item('a', 100, 200), item('b', 50, 70)],
      confidence: EstimateConfidence.high,
    );
    expect(m.totals.kcal, const NutrientRange(150, 270));
    expect(m.totals.protein, const NutrientRange(2, 4));
    expect(m.totals.carbs, const NutrientRange(20, 40));
    expect(m.totals.fat, const NutrientRange(0, 2));
  });

  test('no items sum to zero', () {
    const m = MealEstimate(items: [], confidence: EstimateConfidence.low);
    expect(m.totals.kcal, NutrientRange.zero);
  });

  test('JSON round-trip keeps everything, including the portion', () {
    final m = MealEstimate(
      items: [item('a', 100, 200).copyWith(portion: 1.5), item('b', 5, 9)],
      confidence: EstimateConfidence.medium,
    );
    final back = MealEstimate.fromJson(
      jsonDecode(jsonEncode(m.toJson())) as Map<String, dynamic>,
    );
    expect(back.confidence, EstimateConfidence.medium);
    expect(back.items.map((i) => i.name), ['a', 'b']);
    expect(back.items[0].portion, 1.5);
    expect(back.items[0].kcal, const NutrientRange(100, 200));
    expect(back.totals.kcal, m.totals.kcal);
  });

  test('copyWith changes only what it is given', () {
    final a = item('a', 1, 2);
    final b = a.copyWith(name: 'b');
    expect(b.name, 'b');
    expect(b.kcal, a.kcal);
    expect(b.portion, 1.0);
  });

  group('fromJson rejects corrupt data with FormatException', () {
    Map<String, dynamic> good() =>
        jsonDecode(
              jsonEncode(
                MealEstimate(
                  items: [item('a', 100, 200)],
                  confidence: EstimateConfidence.low,
                ).toJson(),
              ),
            )
            as Map<String, dynamic>;

    void expectBad(void Function(Map<String, dynamic> m) mutate) {
      final m = good();
      mutate(m);
      expect(() => MealEstimate.fromJson(m), throwsFormatException);
    }

    Map<String, dynamic> firstItem(Map<String, dynamic> m) =>
        (m['items'] as List).first as Map<String, dynamic>;

    test('bad confidence', () => expectBad((m) => m['confidence'] = 'sure'));
    test(
      'confidence of the wrong type',
      () => expectBad((m) => m['confidence'] = 3),
    );
    test('items missing', () => expectBad((m) => m.remove('items')));
    test('items empty', () => expectBad((m) => m['items'] = <Object>[]));
    test(
      'too many items',
      () => expectBad((m) => m['items'] = List.filled(13, firstItem(m))),
    );
    test('item not an object', () => expectBad((m) => m['items'] = [1]));
    test(
      'name of the wrong type',
      () => expectBad((m) => firstItem(m)['name'] = 5),
    );
    test(
      'name empty after cleaning',
      () => expectBad((m) => firstItem(m)['name'] = '\u200B '),
    );
    test(
      'range not a pair',
      () => expectBad((m) => firstItem(m)['kcal'] = [1]),
    );
    test(
      'range not numeric',
      () => expectBad((m) => firstItem(m)['kcal'] = ['a', 2]),
    );
    test('negative', () => expectBad((m) => firstItem(m)['kcal'] = [-1, 2]));
    test('reversed', () => expectBad((m) => firstItem(m)['kcal'] = [5, 2]));
    test(
      'past the bound',
      () => expectBad((m) => firstItem(m)['kcal'] = [1, 5001]),
    );
    test('portion zero', () => expectBad((m) => firstItem(m)['portion'] = 0));
    test('portion huge', () => expectBad((m) => firstItem(m)['portion'] = 1e9));
    test(
      'portion of the wrong type',
      () => expectBad((m) => firstItem(m)['portion'] = 'x'),
    );
  });

  test('an unknown source reads as photo; a bad hasMacros is refused', () {
    Map<String, dynamic> json(Object? source, [Object? flag]) => {
      'confidence': 'low',
      'source': source,
      'items': [
        {
          'name': 'Tea',
          'grams': [0, 0],
          'kcal': [1, 2],
          'protein': [0, 0],
          'carbs': [0, 0],
          'fat': [0, 0],
          'hasMacros': ?flag,
        },
      ],
    };
    for (final source in ['barcode', 7]) {
      final meal = MealEstimate.fromJson(json(source));
      expect(meal.source, MealSource.photo, reason: '$source');
      expect(meal.hasMacros, isTrue);
    }
    expect(MealEstimate.fromJson(json(null, false)).hasMacros, isFalse);
    expect(
      () => MealEstimate.fromJson(json(null, 'no')),
      throwsFormatException,
    );
  });

  test(
    'foodTable survives save, edit and favourite; photo writes no source',
    () {
      Map<String, dynamic> stored(Map<String, dynamic> json) =>
          jsonDecode(jsonEncode(json)) as Map<String, dynamic>;
      final meal = MealEstimate(
        items: [item('Rice', 100, 200)],
        confidence: EstimateConfidence.medium,
        source: MealSource.foodTable,
      );
      final saved = MealEstimate.fromJson(stored(meal.toJson()));
      expect(saved.source, MealSource.foodTable);
      expect(saved.isManual, isFalse);
      final edited = saved.withItems([saved.items.single.copyWith(portion: 2)]);
      expect(
        MealEstimate.fromJson(stored(edited.toJson())).source,
        MealSource.foodTable,
      );
      final favourite = Favourite.fromJson(
        stored(Favourite(id: 'f1', name: 'Rice', meal: saved).toJson()),
      );
      expect(favourite.meal.source, MealSource.foodTable);
      final photo = MealEstimate(
        items: [item('Rice', 100, 200)],
        confidence: EstimateConfidence.medium,
      );
      expect(photo.toJson(), isNot(contains('source')));
    },
  );

  test('a source this version does not know reads as photo', () {
    final json = MealEstimate(
      items: [item('Rice', 100, 200)],
      confidence: EstimateConfidence.medium,
    ).toJson();
    final read = MealEstimate.fromJson(
      jsonDecode(jsonEncode({...json, 'source': 'barcode'}))
          as Map<String, dynamic>,
    );
    expect(read.source, MealSource.photo);
  });
}
