import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/food_search/data/food_table_loader.dart';
import 'package:snapcal/features/food_search/domain/food_meal.dart';
import 'package:snapcal/features/food_search/domain/food_row.dart';
import 'package:snapcal/features/food_search/domain/food_source.dart';

import '../../../../tool/foods/names.dart';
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
    // Dishes appear as they are approved.
    final dishes = parseFoodTable(text(kDishSource)).rows.length;
    expect(ids, hasLength(5212 + 592 + dishes));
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

  // The machine checks cannot see a name on the wrong numbers. These rows were
  // compared with the PDF's text page by page, in a second extraction mode.
  test('golden TACO rows', () {
    final table = parseFoodTable(text(kTacoSource));
    expect(table.rows, hasLength(592));
    final lines = const LineSplitter().convert(text(kTacoSource)).toSet();
    for (final line in _goldenTaco) {
      expect(lines, contains(line));
    }
    for (final dropped in ['t23', 't450', 't457', 't458', 't591']) {
      expect(table.rows.map((r) => r.id), isNot(contains(dropped)));
    }
  });

  test('all 145 foods of the name list have their four names', () {
    final rows = {
      for (final row in parseFoodTable(text(kUsdaSource)).rows) row.id: row,
    };
    final listed = [
      for (final line in File('tool/foods/names.tsv').readAsLinesSync())
        if (line.isNotEmpty && !line.startsWith('#')) line.split('\t'),
    ];
    expect(listed, hasLength(kNamedFoods));
    for (final c in listed) {
      expect(rows[c[0]]?.names, {
        'en': c[1],
        'vi': c[2],
        'id': c[3],
        'es': c[4],
        'pt': c[5],
      }, reason: c[0]);
    }
    expect(
      rows.values.where((r) => r.names.length > 1),
      hasLength(kNamedFoods),
    );
  });

  // A translated name must sit on the food it means: FNDDS has look-alike rows
  // (a coconut drink, a sausage without bun, "cooked" with fat already in it).
  test('translated names sit on the matching food', () {
    final rows = {
      for (final row in parseFoodTable(text(kUsdaSource)).rows)
        row.names['en']!: row,
    };
    final coconut = rows['Coconut milk, used in cooking']!;
    expect(coconut.names['id'], 'Santan');
    expect(coconut.kcal.low, closeTo(230, 5));
    final hotDog = rows['Hot dog sandwich, on white bun']!;
    expect(hotDog.names['id'], 'Hot dog');
    expect(hotDog.carbs.low, greaterThan(15));

    // Plain boiled or cooked, unless the name says there is fat in it.
    const saysFat = ['dầu mỡ', 'minyak', 'con grasa', 'gordura'];
    final plain = [
      'Potato, boiled',
      'Sweet potato',
      'Cassava',
      'Taro',
      'Corn',
      'Beans',
      'Black beans',
      'Mung beans',
      'Lentils',
      'Chickpeas',
      'Spinach',
      'Broccoli',
      'Carrots',
      'Pumpkin',
      'Green beans',
    ];
    for (final food in plain) {
      final named = rows.values.where(
        (r) =>
            r.names.length > 1 &&
            r.names['en']!.startsWith('$food,') &&
            !r.names['en']!.endsWith(', raw'),
      );
      expect(named, isNotEmpty, reason: food);
      for (final row in named) {
        if (row.fat.low <= 3) continue;
        for (final (i, language) in ['vi', 'id', 'es', 'pt'].indexed) {
          expect(
            row.names[language],
            contains(saysFat[i]),
            reason: '${row.names['en']} ${row.fat.low} g fat',
          );
        }
      }
    }
  });

  // Each was once on a look-alike row with very different figures. Moving any
  // one back has to fail here.
  test('names moved off a look-alike row stay off it', () {
    final rows = {
      for (final row in parseFoodTable(text(kUsdaSource)).rows)
        row.names['en']!: row,
    };
    for (final (now, before) in _movedNames) {
      expect(rows[now]?.names.keys, hasLength(5), reason: now);
      expect(rows[before]?.names.keys, ['en'], reason: before);
    }
  });

  test('the bundled asset loads through the loader', () async {
    final foods = await loadFoodTable(rootBundle);
    final dishes = parseFoodTable(text(kDishSource)).rows.length;
    expect(foods, hasLength(5212 + 592 + dishes));
  });
}

// (English name of the row that carries the translations, of the row that did)
const _movedNames = [
  ('Coconut milk, used in cooking', 'Coconut milk'),
  ('Hot dog sandwich, on white bun', 'Hot dog'),
  ('Fish, baked or broiled', 'Fish'),
  ('Fish, catfish, baked or broiled', 'Fish, catfish'),
  ('Shrimp, steamed or boiled', 'Shrimp'),
  ('Beans, from dried, no added fat', 'Beans'),
  ('Black beans, from dried, no added fat', 'Black beans'),
  ('Chickpeas, from dried, no added fat', 'Chickpeas'),
  ('Lentils, from dried, no added fat', 'Lentils'),
  ('Oatmeal, regular or quick, made with water, no added fat', 'Oatmeal'),
  (
    'Potato, boiled, from fresh, peel not eaten, no added fat',
    'Potato, boiled',
  ),
  ('Spinach, fresh, cooked, no added fat', 'Spinach, cooked'),
  ('Broccoli, fresh, cooked, no added fat', 'Broccoli, cooked'),
  ('Carrots, fresh, cooked, no added fat', 'Carrots, cooked'),
  ('Sweet potato, boiled, no added fat', 'Sweet potato'),
  ('Green beans, fresh, cooked, no added fat', 'Green beans, cooked'),
  ('Bean sprouts, raw', 'Bean sprouts, cooked'),
  ('Corn, fresh, cooked, no added fat', 'Corn, cooked'),
];

// Compared by eye with the FNDDS files when first built.
const _golden = [
  'u11111000\tMilk, whole\tSữa tươi nguyên kem\tSusu penuh lemak (full cream)\tLeche entera\tLeite integral\t61.0\t3.3\t3.2\t4.6\ttyp:244|cup:244|floz:30.5',
  'u56205001\tRice, white, cooked\tCơm trắng\tNasi putih\tArroz blanco\tArroz branco\t129.0\t2.7\t0.3\t28.0\ttyp:122',
  'u31105005\tEgg, whole, fried\tTrứng chiên\tTelur ceplok\tHuevo frito\tOvo frito\t185.0\t11.6\t15.0\t0.9\ttyp:55|cup:135',
  'u82101000\tVegetable oil\tDầu ăn thực vật\tMinyak sayur\tAceite vegetal\tÓleo vegetal\t900.0\t0.0\t100.0\t0.0\ttyp:14|cup:224|tbsp:14',
  'u94000010\tWater\tNước lọc\tAir putih\tAgua\tÁgua\t0.0\t0.0\t0.0\t0.0\ttyp:360|cup:240|floz:30',
  'u63107010\tBanana, raw\tChuối\tPisang\tPlátano (banana)\tBanana\t97.0\t0.7\t0.3\t22.7\ttyp:126|cup:150|slice:6',
  'u93101000\tBeer\tBia\tBir\tCerveza\tCerveja\t43.0\t0.5\t0.0\t3.5\ttyp:360|floz:30',
  'u28310330\tSoup, pho, with meat\tPhở\tSup pho dengan daging\tSopa pho con carne\tSopa pho com carne\t77.0\t5.8\t3.3\t5.6\ttyp:245|cup:245',
  'u27150210\tFish sauce\tNước mắm\tKecap ikan\tSalsa de pescado\tMolho de peixe\t35.0\t5.1\t0.0\t3.6\ttyp:5|tbsp:16',
  'u24120120\tChicken breast, skin not eaten\tThịt ức gà bỏ da\tDaging dada ayam tanpa kulit\tPechuga de pollo sin piel\tPeito de frango sem pele\t144.0\t28.0\t3.6\t0.0\ttyp:120',
];

const _goldenTaco = [
  't1\t\t\t\t\tArroz, integral, cozido\t124.0\t2.6\t1.0\t25.8\t',
  't2\t\t\t\t\tArroz, integral, cru\t360.0\t7.3\t1.9\t77.5\t',
  't3\t\t\t\t\tArroz, tipo 1, cozido\t128.0\t2.5\t0.2\t28.1\t',
  't33\t\t\t\t\tFarinha, de milho, amarela\t351.0\t7.2\t1.5\t79.1\t',
  't114\t\t\t\t\tCoentro, folhas desidratadas\t309.0\t20.9\t10.4\t48.0\t',
  't221\t\t\t\t\tMaçã, Argentina, com casca, crua\t63.0\t0.2\t0.2\t16.6\t',
  't259\t\t\t\t\tAzeite, de dendê\t884.0\t0.0\t100.0\t0.0\t',
  't442\t\t\t\t\tQuibe, frito\t254.0\t14.9\t15.8\t12.3\t',
  't472\t\t\t\t\tCana, aguardente\t216.0\t0.0\t0.0\t0.0\t',
  't513\t\t\t\t\tFermento em pó, químico\t90.0\t0.5\t0.1\t43.9\t',
  't520\t\t\t\t\tAzeitona, preta, conserva\t194.0\t1.2\t20.3\t5.5\t',
  't521\t\t\t\t\tAzeitona, verde, conserva\t137.0\t0.9\t14.2\t4.1\t',
  't522\t\t\t\t\tChantilly, spray, com gordura vegetal\t315.0\t0.5\t27.3\t16.9\t',
  't523\t\t\t\t\tLeite, de coco\t166.0\t1.0\t18.4\t2.2\t',
  't524\t\t\t\t\tMaionese, tradicional com ovos\t302.0\t0.6\t30.5\t7.9\t',
  't526\t\t\t\t\tArroz carreteiro\t154.0\t10.8\t7.1\t11.6\t',
  't534\t\t\t\t\tCuscuz, paulista\t142.0\t2.6\t4.6\t22.5\t',
  't540\t\t\t\t\tFeijoada\t117.0\t8.7\t6.5\t11.6\t',
  't549\t\t\t\t\tTabule\t57.0\t2.0\t1.2\t10.6\t',
  't552\t\t\t\t\tTucupi, com pimenta-de-cheiro\t27.0\t2.1\t0.3\t4.7\t',
  't556\t\t\t\t\tYakisoba\t113.0\t7.5\t2.6\t18.3\t',
  't557\t\t\t\t\tAmendoim, grão, cru\t544.0\t27.2\t43.9\t20.3\t',
  't577\t\t\t\t\tLentilha, cozida\t93.0\t6.3\t0.5\t16.3\t',
  't578\t\t\t\t\tLentilha, crua\t339.0\t23.2\t0.8\t62.0\t',
  't579\t\t\t\t\tPaçoca, amendoim\t487.0\t16.0\t26.1\t52.4\t',
  't580\t\t\t\t\tPé-de-moleque, amendoim\t503.0\t13.2\t28.0\t54.7\t',
  't581\t\t\t\t\tSoja, farinha\t404.0\t36.0\t14.6\t38.4\t',
  't582\t\t\t\t\tSoja, extrato solúvel, natural, fluido\t39.0\t2.4\t1.6\t4.3\t',
  't583\t\t\t\t\tSoja, extrato solúvel, pó\t459.0\t35.7\t26.2\t28.5\t',
  't584\t\t\t\t\tSoja, queijo (tofu)\t64.0\t6.6\t4.0\t2.1\t',
  't585\t\t\t\t\tTremoço, cru\t381.0\t33.6\t10.3\t43.8\t',
  't586\t\t\t\t\tTremoço, em conserva\t121.0\t11.1\t3.8\t12.4\t',
  't597\t\t\t\t\tNoz, crua\t620.0\t14.0\t59.4\t18.4\t',
];
