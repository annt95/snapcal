import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/food_search/domain/food_row.dart';

import '../../../tool/foods/names.dart';
import '../../../tool/foods/taco_source.dart';
import '../../../tool/foods/usda_source.dart';

// Laid out as `pdftotext -table` writes Table 1: a composition page, its vitamin
// page, another composition page, then Table 2.
String _text(List<String> first, [List<String> second = const []]) => [
  'Tabela 2: Composição de alimentos (table of contents)          67',
  '                                                        Umidade      Energia',
  'Cereais e  derivados',
  '',
  ...first,
  '                                                       26',
  'Número do  Manganês  Fósforo  Ferro',
  // A vitamin line looks like a food line and repeats its number.
  '1          0,63      106      0,3    1       75        NA',
  '2          2,99      251      0,9    2       173       NA',
  '\fNúmero do   Descrição dos alimentos    (%)      (kcal)  Umidade   Energia',
  ...second,
  'Tabela  2:  Composição  de  alimentos: Ácidos graxos',
  '                                                        Umidade      Energia',
  '1          Arroz, outra tabela               1,0    100     418   25,0',
].join('\n');

String _line(
  int number,
  String name, {
  String values = '70,1     124     517   2,6   1,0   NA    25,8    2,7',
}) => '${'$number'.padRight(11)}${name.padRight(50)}$values';

({String tsv, int kept}) _build(
  List<String> first, {
  List<String> second = const [],
  int? read,
  int? kept,
  Set<int> alcohol = const {},
}) => buildTaco(
  _text(first, second),
  expectedRead: read ?? first.length + second.length,
  expectedRows: kept ?? first.length + second.length,
  alcohol: alcohol,
);

List<FoodRow> _rows(String tsv) => parseFoodTable(tsv).rows;

Matcher _fails(String message) => throwsA(
  isA<BuildException>().having((e) => e.message, 'message', contains(message)),
);

void main() {
  test('reads the composition pages of Table 1, keeps names as printed', () {
    final out = _build(
      [_line(1, 'Arroz,  integral , cozido')],
      second: [_line(2, 'Pão, de queijo')],
    );
    final rows = _rows(out.tsv);
    expect(rows.map((r) => r.id), ['t1', 't2']);
    expect(rows.first.names, {'pt': 'Arroz, integral, cozido'});
    expect(rows.first.kcal.low, 124);
    expect(rows.first.protein.low, 2.6);
    expect(rows.first.fat.low, 1.0);
    expect(rows.first.carbs.low, 25.8);
    expect(rows.first.portions, isEmpty);
    expect(out.tsv, startsWith('#source TACO'));
    expect(out.tsv, isNot(contains('\r')));
    expect(out.tsv, contains('\n#rows 2\n'));
  });

  test('Tr and NA are zero; * in energy or a macro drops the food', () {
    final out = _build([
      _line(
        1,
        'Óleo, de soja',
        values: 'NA   884   3699   NA   100,0   NA   Tr',
      ),
      _line(2, 'Coco, verde', values: '*   *   *   *   *   *   *   *'),
      _line(3, 'Leite', values: '*   *   *   *   *   6   *   NA'),
    ], kept: 1);
    final oil = _rows(out.tsv).single;
    expect([oil.protein.low, oil.fat.low, oil.carbs.low], [0, 100, 0]);
  });

  test('a spirit has a footnote digit, no water cell and no macros', () {
    final out = _build(
      [
        _line(
          1,
          'Cana, aguardente 1',
          values: '         216     902          NA      NA     Tr     Tr',
        ),
      ],
      alcohol: {1},
    );
    final row = _rows(out.tsv).single;
    expect(row.names['pt'], 'Cana, aguardente');
    expect([row.kcal.low, row.protein.low, row.carbs.low], [216, 0, 0]);
  });

  test('an empty water cell does not move the macros', () {
    final row = _rows(
      _build([
        _line(1, 'Arroz', values: '  124   517   2,6   1,0   NA   25,8'),
      ]).tsv,
    ).single;
    expect([row.kcal.low, row.fat.low, row.carbs.low], [124, 1.0, 25.8]);
  });

  test('a food left out by number is still counted as read', () {
    final out = buildTaco(
      _text([_line(1, 'Arroz'), _line(2, 'Mingau, infantil')]),
      expectedRead: 2,
      expectedRows: 1,
      leftOut: {2},
    );
    expect(_rows(out.tsv).single.id, 't1');
    expect(kTacoLeftOut, {23});
  });

  test('a glued comma gets its space back; decimals stay', () {
    final row = _rows(
      _build([_line(1, 'Peixe, congelado,cozido, 2,5% gordura')]).tsv,
    ).single;
    expect(row.names['pt'], 'Peixe, congelado, cozido, 2,5% gordura');
  });

  group('bad input stops the build', () {
    final rice = _line(1, 'Arroz');

    for (final (what, values, message) in [
      (
        'energy moved to another food',
        '70,1  360  517  2,6  1,0  NA  25,8',
        'kJ',
      ),
      (
        'macros of another food',
        '70,1  124  517  0,6  30,5  NA  7,9',
        'macros',
      ),
      ('an unknown token', '70,1  124  517  2,6  1,0a  NA  25,8', 'unknown'),
      ('a negative value', '70,1  124  517  -2,6  1,0  NA  25,8', 'unknown'),
      ('a missing cell', '70,1  124  517  2,6', 'too few'),
      ('an impossible macro', 'NA  400  1674  101  0  NA  0', 'per 100 g'),
      ('an impossible energy', 'NA  903  3778  0  100  NA  0', 'kcal per'),
    ]) {
      test(what, () {
        expect(
          () => _build([_line(1, 'Arroz', values: values)]),
          _fails(message),
        );
      });
    }

    test('a lost row', () {
      expect(() => _build([rice, _line(3, 'Aveia')]), _fails('row was lost'));
    });

    test('a count other than expected', () {
      expect(() => _build([rice], read: 2), _fails('expected 2'));
      expect(() => _build([rice], kept: 2), _fails('expected 2'));
    });

    test('the default counts are the released ones', () {
      expect((kTacoRead, kTacoRows), (597, 592));
    });
  });

  group('translated names', () {
    const table =
        '#rows 1\n'
        'u11000000\tMilk\t\t\t\t\t61.0\t3.3\t3.2\t4.6\tcup:244\n';
    const line = 'u11000000\tMilk\tSữa\tSusu\tLeche\tLeite';

    test('are added to their food, the rest of the row unchanged', () {
      expect(
        addNames(table, '# comment\n$line\n', expected: 1),
        '#rows 1\n'
        'u11000000\tMilk\tSữa\tSusu\tLeche\tLeite\t61.0\t3.3\t3.2\t4.6'
        '\tcup:244\n',
      );
    });

    test('stop the build when wrong', () {
      for (final (names, message) in [
        ('u11000000\tMilk\tSữa\tSusu\tLeche', 'bad line'),
        ('u11000000\tMilk\tSữa\t\tLeche\tLeite', 'bad line'),
        ('$line\n$line', 'twice'),
        ('u11000000\tRice\tSữa\tSusu\tLeche\tLeite', 'not "Rice"'),
        ('u99999999\tMilk\tSữa\tSusu\tLeche\tLeite', 'no food'),
        ('', 'expected 1'),
      ]) {
        expect(
          () => addNames(table, names, expected: 1),
          _fails(message),
          reason: names,
        );
      }
    });
  });
}
