import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/food_search/data/food_table_loader.dart';
import 'package:snapcal/features/food_search/domain/food_meal.dart';
import 'package:snapcal/features/food_search/domain/food_row.dart';
import 'package:snapcal/features/food_search/domain/food_source.dart';

import '../../../../tool/foods/usda_source.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  String text(FoodSource s) =>
      File('assets/foods/${s.file}').readAsStringSync();

  test('every row parses, ids are unique and carry their source prefix', () {
    final ids = <String>{};
    for (final source in kFoodSources) {
      // parseFoodTable also checks the count against `#rows`.
      final table = parseFoodTable(text(source));
      for (final key in ['source', 'version', 'license', 'url']) {
        expect(table.meta[key], isNotEmpty, reason: key);
      }
      for (final row in table.rows) {
        expect(row.id, startsWith(source.prefix));
        expect(ids.add(row.id), isTrue, reason: row.id);
      }
    }
    expect(ids, hasLength(5212));
  });

  test('the tables stay inside the size budget', () {
    var raw = 0;
    var packed = 0;
    for (final file in Directory('assets/foods').listSync()) {
      final bytes = (file as File).readAsBytesSync();
      expect(bytes, isNot(contains(13)), reason: '${file.path} has CR');
      raw += bytes.length;
      packed += gzip.encode(bytes).length;
    }
    expect(raw, lessThanOrEqualTo(600 * 1024));
    expect(packed, lessThanOrEqualTo(150 * 1024));
  });

  test('every portion is an amount the sheet accepts', () {
    for (final source in kFoodSources) {
      for (final row in parseFoodTable(text(source)).rows) {
        for (final p in row.portions) {
          expect(
            p.grams,
            lessThanOrEqualTo(maxGramsFor(row)),
            reason: '${row.id} ${p.unit.name}',
          );
        }
      }
    }
  });

  test('no name holds a calorie figure or cleaning leftovers', () {
    for (final source in kFoodSources) {
      for (final row in parseFoodTable(text(source)).rows) {
        for (final name in row.names.values) {
          checkFoodName(name);
        }
      }
    }
  });

  test('golden USDA rows', () {
    final lines = const LineSplitter().convert(text(kUsdaSource)).toSet();
    for (final line in _golden) {
      expect(lines, contains(line));
    }
  });

  test('the bundled asset loads through the loader', () async {
    final foods = await loadFoodTable(rootBundle);
    expect(foods, hasLength(5212));
  });
}

// Compared by eye with the FNDDS files when first built.
const _golden = [
  'u11111000\tMilk, whole\t\t\t\t\t61.0\t3.3\t3.2\t4.6\ttyp:244|cup:244|floz:30.5',
  'u56205001\tRice, white, cooked\t\t\t\t\t129.0\t2.7\t0.3\t28.0\ttyp:122',
  'u31105005\tEgg, whole, fried\t\t\t\t\t185.0\t11.6\t15.0\t0.9\ttyp:55|cup:135',
  'u82101000\tVegetable oil\t\t\t\t\t900.0\t0.0\t100.0\t0.0\ttyp:14|cup:224|tbsp:14',
  'u94000010\tWater\t\t\t\t\t0.0\t0.0\t0.0\t0.0\ttyp:360|cup:240|floz:30',
  'u63107010\tBanana, raw\t\t\t\t\t97.0\t0.7\t0.3\t22.7\ttyp:126|cup:150|slice:6',
  'u93101000\tBeer\t\t\t\t\t43.0\t0.5\t0.0\t3.5\ttyp:360|floz:30',
  'u28310330\tSoup, pho, with meat\t\t\t\t\t77.0\t5.8\t3.3\t5.6\ttyp:245|cup:245',
  'u27150210\tFish sauce\t\t\t\t\t35.0\t5.1\t0.0\t3.6\ttyp:5|tbsp:16',
  'u24120120\tChicken breast, skin not eaten\t\t\t\t\t144.0\t28.0\t3.6\t0.0\ttyp:120',
];
