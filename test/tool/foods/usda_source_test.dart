import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/food_search/domain/food_row.dart';

import '../../../tool/foods/csv.dart';
import '../../../tool/foods/usda_source.dart';

/// One food of the fixture. Amounts are per 100 g.
class _Food {
  _Food(
    this.code,
    this.name, {
    this.category = '1002',
    this.kcal = '61',
    this.fat = '3.2',
    this.carbs = '4.6',
    this.portions = const [],
  });

  final String code;
  final String name;
  final String category;
  final String? kcal;
  final String fat, carbs;
  final List<(String, String)> portions;
}

String _csv(List<List<String>> rows) => rows
    .map((r) => r.map((v) => '"${v.replaceAll('"', '""')}"').join(','))
    .join('\r\n');

({String tsv, int kept, int energyGaps}) _build(
  List<_Food> foods, {
  int? expectedRows,
  int maxEnergyGaps = kUsdaMaxEnergyGaps,
  String? nutrientCsv,
  String? surveyCsv,
}) => buildUsda(
  foodCsv: _csv([
    ['fdc_id', 'description'],
    for (final (i, f) in foods.indexed) ['$i', f.name],
  ]),
  surveyCsv:
      surveyCsv ??
      _csv([
        ['fdc_id', 'food_code', 'wweia_category_number'],
        for (final (i, f) in foods.indexed) ['$i', f.code, f.category],
      ]),
  categoryCsv: _csv([
    ['wweia_food_category', 'wweia_food_category_description'],
    ['1002', 'Milk, whole'],
    ['9002', 'Baby food: fruit'],
    ['9004', 'Formula, ready-to-feed'],
    ['9602', 'Human milk'],
  ]),
  nutrientCsv:
      nutrientCsv ??
      _csv([
        ['fdc_id', 'nutrient_id', 'amount'],
        for (final (i, f) in foods.indexed) ...[
          if (f.kcal case final kcal?) ['$i', '208', kcal],
          ['$i', '203', '3.3'],
          ['$i', '204', f.fat],
          ['$i', '205', f.carbs],
          // Another nutrient is ignored whatever it holds.
          ['$i', '301', '125000'],
        ],
      ]),
  portionCsv: _csv([
    ['fdc_id', 'seq_num', 'portion_description', 'gram_weight'],
    for (final (i, f) in foods.indexed)
      for (final (n, p) in f.portions.indexed) ['$i', '${n + 1}', p.$1, p.$2],
  ]),
  expectedRows: expectedRows ?? foods.length,
  maxEnergyGaps: maxEnergyGaps,
);

List<FoodRow> _rows(String tsv) => parseFoodTable(tsv).rows;

Matcher _fails(String message) => throwsA(
  isA<BuildException>().having((e) => e.message, 'message', contains(message)),
);

void main() {
  test('the CSV reader handles quotes, commas, line breaks and CRLF', () {
    expect(parseCsv('\uFEFF"a","b,""c""\nd"\r\ne,\r\n'), [
      ['a', 'b,"c"\nd'],
      ['e', ''],
    ]);
    expect(() => parseCsv('"a'), throwsFormatException);
  });

  test('same input gives the same bytes, in food code order', () {
    final foods = [_Food('22000000', 'Pork'), _Food('11000000', 'Milk')];
    final first = _build(foods).tsv;
    expect(_build(foods).tsv, first);
    expect(first, startsWith('#source '));
    expect(first, contains('\n#rows 2\n'));
    expect(first, isNot(contains('\r')));
    expect(_rows(first).map((r) => r.id), ['u11000000', 'u22000000']);
    expect(
      first,
      contains('\nu11000000\tMilk\t\t\t\t\t61.0\t3.3\t3.2\t4.6\t\n'),
    );
  });

  test('baby, formula, ingredient and incomplete foods are dropped', () {
    final out = _build([
      _Food('11000000', 'Milk'),
      _Food('11000001', 'Milk, human', category: '9602'),
      _Food('11000002', 'Banana puree', category: '9002'),
      _Food('11000003', 'Formula', category: '9004'),
      _Food('11000004', 'Oil, as ingredient'),
      _Food('11000005', 'Sauce, for use with vegetables'),
      _Food('11000006', 'Dressing, for use on a salad'),
      _Food('11000007', 'No energy', kcal: null),
    ], expectedRows: 1);
    expect(_rows(out.tsv).single.names, {'en': 'Milk'});
  });

  test('names lose NFS and NS; a clash keeps the lower food code', () {
    final out = _build([
      _Food('11000009', 'Yogurt'),
      _Food('11000001', 'Yogurt, NFS'),
      _Food('11000002', 'Yogurt, NS as to type of milk, plain'),
    ], expectedRows: 2);
    expect(
      {for (final r in _rows(out.tsv)) r.id: r.names['en']},
      {'u11000001': 'Yogurt', 'u11000002': 'Yogurt, plain'},
    );
  });

  test('names lose calorie figures, "or NFS", double spaces and trailing '
      'commas', () {
    expect(
      [
        cleanFoodName('Bar (Chewy 90 Calorie Granola Bar)'),
        cleanFoodName('Snack, 100-calorie pack'),
        cleanFoodName('Bread, white or NFS, toasted'),
        cleanFoodName('Cheese,  with wine'),
        cleanFoodName('Meat with gravy,'),
        cleanFoodName('Rice , cooked'),
        cleanFoodName('Sports drink, low calorie (Gatorade G2)'),
      ],
      [
        'Bar (Chewy Granola Bar)',
        'Snack, pack',
        'Bread, white, toasted',
        'Cheese, with wine',
        'Meat with gravy',
        'Rice, cooked',
        'Sports drink, low calorie (Gatorade G2)',
      ],
    );
  });

  test('a name the cleaning missed stops the build', () {
    for (final name in [
      '',
      'Bar, 90 calories',
      'Bar, 90kcal',
      'Bar, 1.5 Calorie',
      'Milk (NFS)',
      'Meat,',
      'Rice , cooked',
      'Cheese  wine',
    ]) {
      expect(
        () => checkFoodName(name),
        _fails('unclean food name'),
        reason: name,
      );
    }
    checkFoodName('Sports drink, low calorie (Gatorade G2)');
    expect(
      () => _build([_Food('11000000', 'Milk NFS')]),
      _fails('unclean food name'),
    );
  });

  test('a name with an invisible character stops the build', () {
    // Control, format, line separator, paragraph separator.
    for (final code in [0x07, 0x200B, 0x202E, 0x2028, 0x2029]) {
      expect(
        () => checkFoodName('Ri${String.fromCharCode(code)}ce'),
        _fails('unclean food name'),
        reason: code.toRadixString(16),
      );
    }
  });

  test('-0.0 is written as 0.0', () {
    final out = _build([
      _Food(
        '11000000',
        'Water',
        kcal: '-0.0',
        fat: '-0.0',
        carbs: '-0.0',
        portions: [('1 cup', '-0.0')],
      ),
    ]);
    expect(out.tsv, isNot(contains('-0')));
    expect(_rows(out.tsv).single.portions, isEmpty);
  });

  test('"Quantity not specified" becomes typ; unknown, zero and huge '
      'portions are left out', () {
    final out = _build([
      _Food(
        '11000000',
        'Milk',
        portions: [
          ('1 cup', '244'),
          ('1 cup, NFS', '200'),
          ('Quantity not specified', '244.0'),
          ('1 fl oz', '30.5'),
          ('1 small', '0.0'),
          ('1 large', '2501'),
        ],
      ),
    ]);
    expect(_rows(out.tsv).single.portions, [
      (unit: FoodUnit.typ, grams: 244),
      (unit: FoodUnit.cup, grams: 244),
      (unit: FoodUnit.floz, grams: 30.5),
    ]);
  });

  group('bad input stops the build', () {
    final milk = [_Food('11000000', 'Milk')];

    test('a missing column', () {
      expect(
        () => _build(
          milk,
          nutrientCsv: _csv([
            ['fdc_id', 'amount'],
          ]),
        ),
        _fails('missing column nutrient_id'),
      );
    });

    test('a duplicate food code', () {
      expect(
        () => _build([_Food('11000000', 'A'), _Food('11000000', 'B')]),
        _fails('duplicate food code'),
      );
    });

    test('a badly formed food code', () {
      expect(() => _build([_Food('12x', 'A')]), _fails('bad food code'));
    });

    test('a kept count other than expected', () {
      expect(() => _build(milk, expectedRows: 2), _fails('expected 2'));
    });

    test('the default expected count is the released one', () {
      expect(kUsdaRows, 5212);
    });

    test('a negative value', () {
      expect(
        () => _build([_Food('11000000', 'A', fat: '-1')]),
        _fails('bad amount'),
      );
    });

    test('a nutrient or gram weight that is not a finite number', () {
      for (final bad in ['NaN', 'Infinity', '-Infinity']) {
        expect(
          () => _build([_Food('11000000', 'A', kcal: bad)]),
          _fails('bad amount'),
          reason: bad,
        );
        expect(
          () => _build([
            _Food('11000000', 'A', portions: [('1 cup', bad)]),
          ]),
          _fails('bad gram weight'),
          reason: bad,
        );
      }
    });

    test('energy over 902 kcal or a macro over 100 g', () {
      expect(
        () => _build([_Food('11000000', 'A', kcal: '903')]),
        _fails('per 100 g'),
      );
      expect(
        () => _build([_Food('11000000', 'A', carbs: '101')]),
        _fails('per 100 g'),
      );
    });

    test('too many energy gaps; fewer are only counted', () {
      final off = [_Food('11000000', 'Beer', kcal: '300')];
      expect(_build(off).energyGaps, 1);
      expect(() => _build(off, maxEnergyGaps: 0), _fails('energy gap'));
    });

    test('a short row', () {
      expect(
        () => _build(
          milk,
          surveyCsv: 'fdc_id,food_code,wweia_category_number\n0,11000000',
        ),
        _fails('short row'),
      );
    });
  });
}
