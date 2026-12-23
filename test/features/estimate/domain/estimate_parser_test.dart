import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/estimate/domain/estimate_failure.dart';
import 'package:snapcal/features/estimate/domain/estimate_parser.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/features/estimate/domain/estimate_bounds.dart';

String fixture(String name) =>
    File('contract/estimate/$name').readAsStringSync();

EstimateFailureKind failureOf(String body) {
  try {
    parseEstimateResponse(body);
  } on EstimateFailure catch (e) {
    return e.kind;
  }
  fail('expected an EstimateFailure');
}

MealEstimate successOf(String body) =>
    (parseEstimateResponse(body) as EstimateSuccess).estimate;

/// A one-item ok body with [overrides] applied to the item.
String bodyWith(Map<String, Object?> overrides, {int items = 1}) {
  final item = <String, Object?>{
    'name': 'Rice',
    'grams': [100, 200],
    'kcal': [200, 300],
    'protein': [4, 6],
    'carbs': [40, 60],
    'fat': [1, 3],
    ...overrides,
  };
  return jsonEncode({
    'v': 1,
    'status': 'ok',
    'confidence': 'low',
    'items': List.filled(items, item),
  });
}

void main() {
  group('every fixture in contract/estimate/', () {
    final files = Directory('contract/estimate')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .map((f) => f.uri.pathSegments.last)
        .toList();

    test('the folder has fixtures', () => expect(files, isNotEmpty));

    for (final name in files) {
      test(name, () {
        final body = fixture(name);
        if (name.startsWith('ok_')) {
          expect(parseEstimateResponse(body), isA<EstimateSuccess>());
        } else if (name == 'not_food.json') {
          expect(parseEstimateResponse(body), isA<EstimateNotFood>());
        } else if (name.startsWith('bad_') || name.startsWith('error_')) {
          // Error bodies are not 200 bodies, so they never parse as one.
          expect(failureOf(body), EstimateFailureKind.server);
        } else {
          fail('no expectation for $name: add one here');
        }
      });
    }
  });

  group('ok_pho.json', () {
    test('items, confidence and ranges', () {
      final m = successOf(fixture('ok_pho.json'));
      expect(m.confidence, EstimateConfidence.medium);
      expect(m.items.map((i) => i.name), ['Phở bò', 'Quẩy']);
      // [350,450] has half-width 50 < 0.2 x 400, so it widens to [320,480].
      expect(m.items[0].grams, const NutrientRange(320, 480));
      // [420,560]: half-width 70 < 0.2 x 490 = 98, so [392,588], rounded out.
      expect(m.items[0].kcal, const NutrientRange(390, 590));
      // [150,230] is already wide enough and stays.
      expect(m.items[1].kcal, const NutrientRange(150, 230));
      expect(m.items[0].portion, 1.0);
    });
  });

  group('ok_rice_plate.json', () {
    final m = successOf(fixture('ok_rice_plate.json'));

    test('trims names and drops the blank one', () {
      expect(m.items.map((i) => i.name), ['Steamed rice', 'Grilled chicken']);
    });

    test('a single-point range is widened and rounded outward', () {
      expect(m.items[0].grams, const NutrientRange(160, 240));
      expect(m.items[0].kcal, const NutrientRange(200, 320));
      expect(m.items[0].carbs, const NutrientRange(45, 69));
      expect(m.items[0].fat, const NutrientRange(0, 1));
    });

    test('a swapped pair is repaired', () {
      expect(m.items[1].grams, const NutrientRange(100, 150));
      expect(m.items[1].kcal, const NutrientRange(170, 260));
    });

    test('every range is at least +-20% wide', () {
      for (final item in m.items) {
        for (final r in [item.grams, item.kcal, item.protein, item.fat]) {
          if (r.mid == 0) continue;
          expect(
            (r.high - r.low) / 2,
            greaterThanOrEqualTo(0.2 * r.mid - 1e-9),
          );
        }
      }
    });
  });

  group('rejected as server', () {
    test('negative number', () {
      expect(
        failureOf(
          bodyWith({
            'kcal': [-1, 300],
          }),
        ),
        EstimateFailureKind.server,
      );
    });

    test('over the bounds, but the bounds themselves are allowed', () {
      expect(
        failureOf(
          bodyWith({
            'grams': [100, 3001],
          }),
        ),
        EstimateFailureKind.server,
      );
      expect(
        failureOf(
          bodyWith({
            'kcal': [100, 5001],
          }),
        ),
        EstimateFailureKind.server,
      );
      expect(
        failureOf(
          bodyWith({
            'fat': [1, 501],
          }),
        ),
        EstimateFailureKind.server,
      );
      expect(
        failureOf(
          bodyWith({
            'protein': [1, 501],
          }),
        ),
        EstimateFailureKind.server,
      );
      expect(
        failureOf(
          bodyWith({
            'carbs': [1, 501],
          }),
        ),
        EstimateFailureKind.server,
      );
      expect(
        successOf(
          bodyWith({
            'grams': [3000, 3000],
            'kcal': [5000, 5000],
          }),
        ),
        isA<MealEstimate>(),
      );
    });

    test('non-finite number', () {
      // 1e999 overflows to infinity when decoded.
      const body =
          '{"v":1,"status":"ok","confidence":"low","items":[{"name":"x",'
          '"grams":[1,2],"kcal":[1,1e999],"protein":[1,2],"carbs":[1,2],'
          '"fat":[1,2]}]}';
      expect(failureOf(body), EstimateFailureKind.server);
    });

    test('missing field, wrong shape', () {
      for (final key in ['name', 'grams', 'kcal', 'protein', 'carbs', 'fat']) {
        expect(
          failureOf(bodyWith({key: null})),
          EstimateFailureKind.server,
          reason: key,
        );
      }
      expect(
        failureOf(
          bodyWith({
            'kcal': [1],
          }),
        ),
        EstimateFailureKind.server,
      );
      expect(
        failureOf(
          bodyWith({
            'kcal': [1, 2, 3],
          }),
        ),
        EstimateFailureKind.server,
      );
      expect(
        failureOf(
          bodyWith({
            'kcal': ['1', '2'],
          }),
        ),
        EstimateFailureKind.server,
      );
    });

    test('item count', () {
      expect(successOf(bodyWith({}, items: 12)).items, hasLength(12));
      expect(failureOf(bodyWith({}, items: 13)), EstimateFailureKind.server);
      expect(
        failureOf('{"v":1,"status":"ok","confidence":"low","items":[]}'),
        EstimateFailureKind.server,
      );
    });

    test('envelope', () {
      expect(failureOf('not json'), EstimateFailureKind.server);
      expect(failureOf('[]'), EstimateFailureKind.server);
      expect(
        failureOf('{"v":2,"status":"not_food"}'),
        EstimateFailureKind.server,
      );
      expect(failureOf('{"status":"not_food"}'), EstimateFailureKind.server);
      expect(failureOf('{"v":1,"status":"maybe"}'), EstimateFailureKind.server);
      expect(
        failureOf('{"v":1,"status":"ok","confidence":"certain","items":[]}'),
        EstimateFailureKind.server,
      );
    });
  });

  group('names', () {
    test('long names are cut at 80 characters', () {
      final m = successOf(bodyWith({'name': 'x' * 200}));
      expect(m.items.single.name, hasLength(80));
    });

    test('all names blank means not food', () {
      expect(
        parseEstimateResponse(bodyWith({'name': '  '})),
        isA<EstimateNotFood>(),
      );
    });
  });

  group('name cleaning', () {
    String nameOf(String raw) =>
        successOf(bodyWith({'name': raw})).items.single.name;

    test('bidi overrides and isolates are stripped', () {
      expect(nameOf('a\u202Eb\u202Ac\u2066d\u2069e'), 'abcde');
    });

    test('zero-width characters and control characters are stripped', () {
      expect(nameOf('\u200Bph\u200C\u200Do\uFEFF\n\t'), 'pho');
    });

    test('a name of only unsafe characters is dropped (not food)', () {
      final body = bodyWith({'name': '\u202E\u200B'});
      expect(parseEstimateResponse(body), isA<EstimateNotFood>());
    });

    test('the cut counts code points, so emoji are kept whole', () {
      final name = '\u{1F35C}' * 100;
      final cut = nameOf(name);
      expect(cut.runes.length, 80);
      expect(cut, '\u{1F35C}' * 80);
    });
  });

  group('QA edges', () {
    test('a cut name never ends in half a surrogate pair', () {
      // 79 ASCII characters then an emoji (2 UTF-16 units) straddling the cut.
      final name = '${'x' * 79}\u{1F35C}tail';
      final cut = successOf(bodyWith({'name': name})).items.single.name;
      for (var i = 0; i < cut.length; i++) {
        final u = cut.codeUnitAt(i);
        final isHigh = u >= 0xD800 && u <= 0xDBFF;
        final isLow = u >= 0xDC00 && u <= 0xDFFF;
        if (isHigh) {
          expect(i + 1 < cut.length, isTrue, reason: 'lone high surrogate');
          final n = cut.codeUnitAt(i + 1);
          expect(n >= 0xDC00 && n <= 0xDFFF, isTrue);
          i++;
        } else {
          expect(isLow, isFalse, reason: 'lone low surrogate');
        }
      }
    });

    test('any single-point kcal ends up at least +-20% wide, outward only', () {
      for (var v = 1; v <= 5000; v++) {
        final r = successOf(
          bodyWith({
            'kcal': [v, v],
          }),
        ).items.single.kcal;
        expect(r.high, lessThanOrEqualTo(kMaxKcalPerItem), reason: 'v=$v');
        if (v * 1.2 <= kMaxKcalPerItem) {
          expect(r.low, lessThanOrEqualTo(v * 0.8 + 1e-6), reason: 'v=$v');
          expect(r.high, greaterThanOrEqualTo(v * 1.2 - 1e-6), reason: 'v=$v');
        } else {
          // Near the bound the widened range is scaled down to the cap; it
          // stays at least +-20% around its own midpoint.
          expect(r.high, kMaxKcalPerItem, reason: 'v=$v');
          // [0.8v, 1.2v] scaled to high 5000 is low 3333.3, rounded down.
          expect(r.low, 3330, reason: 'v=$v');
          expect(
            (r.high - r.low) / 2,
            greaterThanOrEqualTo(0.2 * (r.high + r.low) / 2 - 1e-6),
            reason: 'v=$v',
          );
        }
        expect(r.low % 10, 0, reason: 'v=$v');
        expect(r.high % 10, 0, reason: 'v=$v');
      }
    });

    test('a reversed pair is repaired before bounds apply', () {
      final r = successOf(
        bodyWith({
          'kcal': [5000, 100],
        }),
      ).items.single.kcal;
      expect(r.low, lessThanOrEqualTo(100));
      expect(r.high, greaterThanOrEqualTo(5000));
    });

    test('wrong types are rejected as server', () {
      for (final bad in ['"350"', 'null', 'true', '{}']) {
        final body =
            '{"v":1,"status":"ok","confidence":"low","items":[{"name":"a",'
            '"grams":[$bad,5],"kcal":[1,2],"protein":[1,2],"carbs":[1,2],'
            '"fat":[1,2]}]}';
        expect(failureOf(body), EstimateFailureKind.server, reason: bad);
      }
      expect(failureOf(''), EstimateFailureKind.server);
      expect(failureOf('[]'), EstimateFailureKind.server);
      expect(failureOf('null'), EstimateFailureKind.server);
    });
  });

  group('ranges near the bounds', () {
    test('widened values at the bounds stay within what the log accepts', () {
      final estimate = successOf(
        bodyWith({
          'grams': [3000, 3000],
          'kcal': [5000, 5000],
          'protein': [500, 500],
          'carbs': [490, 500],
          'fat': [500, 500],
        }),
      );
      final item = estimate.items.single;
      expect(item.grams.high, lessThanOrEqualTo(kMaxGramsPerItem));
      expect(item.kcal.high, lessThanOrEqualTo(kMaxKcalPerItem));
      expect(item.protein.high, lessThanOrEqualTo(kMaxMacroGramsPerItem));
      expect(item.fat.high, lessThanOrEqualTo(kMaxMacroGramsPerItem));
      // Still a range, still at least +-20% (before outward rounding).
      expect(item.kcal.low, lessThan(item.kcal.high));
      // Survives the round trip the meal log does on every read.
      final reloaded = MealEstimate.fromJson(
        jsonDecode(jsonEncode(estimate.toJson())) as Map<String, dynamic>,
      );
      expect(reloaded.items.single.kcal, item.kcal);
    });
  });
}
