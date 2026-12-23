import 'package:flutter_test/flutter_test.dart';

import '../../../tool/foods/sr_source.dart';
import '../../../tool/foods/usda_source.dart';

const _food = 'fdc_id,description\n1,"Tempeh, cooked"\n2,Other\n';
const _legacy = 'fdc_id,NDB_number\n1,16174\n2,999\n';
const _nutrients =
    'fdc_id,nutrient_id,amount\n'
    '1,1008,195\n1,1003,19.91\n1,1004,11.38\n1,1005,7.62\n1,1007,1.0\n'
    '2,1008,1\n';

void main() {
  test('reads the asked foods by NDB number, with the FDC nutrient ids', () {
    final found = buildSr(
      foodCsv: _food,
      legacyCsv: _legacy,
      nutrientCsv: _nutrients,
      ids: {'s16174'},
    );
    final i = found.single;
    expect(
      [i.id, i.name, i.kcal, i.protein, i.fat, i.carbs],
      ['s16174', 'Tempeh, cooked', 195.0, 19.91, 11.38, 7.62],
    );
  });

  test('stops on a missing food or a missing value', () {
    for (final id in ['s1', 's999']) {
      expect(
        () => buildSr(
          foodCsv: _food,
          legacyCsv: _legacy,
          nutrientCsv: _nutrients,
          ids: {id},
        ),
        throwsA(isA<BuildException>()),
        reason: id,
      );
    }
  });
}
