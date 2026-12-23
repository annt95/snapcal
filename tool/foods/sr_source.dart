/// Reads the values of the recipe ingredients that FNDDS does not have (tempeh,
/// water spinach, plain flours ...) from the USDA SR Legacy CSV files. Pure
/// functions: the file reading and writing is in `build.dart`.
library;

import 'dish_compiler.dart';
import 'usda_source.dart';

// FoodData Central nutrient ids: SR Legacy, unlike FNDDS, does not use the
// nutrient numbers in `food_nutrient.nutrient_id`.
const _kcal = '1008', _protein = '1003', _fat = '1004', _carbs = '1005';

/// The ingredients [ids] ("s" + NDB number). Every one of them has to exist
/// with all four values, or the build stops.
List<Ingredient> buildSr({
  required String foodCsv,
  required String legacyCsv,
  required String nutrientCsv,
  required Set<String> ids,
}) {
  final wanted = <String, String>{
    for (final r in csvRecords('sr_legacy_food.csv', legacyCsv, [
      'fdc_id',
      'NDB_number',
    ]))
      if (ids.contains('s${r['NDB_number']}'))
        r['fdc_id']!: 's${r['NDB_number']}',
  };
  final names = {
    for (final r in csvRecords('food.csv', foodCsv, ['fdc_id', 'description']))
      if (wanted.containsKey(r['fdc_id'])) r['fdc_id']!: r['description']!,
  };
  final amounts = <String, Map<String, double>>{};
  for (final r in csvRecords('food_nutrient.csv', nutrientCsv, [
    'fdc_id',
    'nutrient_id',
    'amount',
  ])) {
    final nutrient = r['nutrient_id']!;
    if (!wanted.containsKey(r['fdc_id']) ||
        !const {_kcal, _protein, _fat, _carbs}.contains(nutrient)) {
      continue;
    }
    final value = double.tryParse(r['amount']!);
    if (value == null) {
      throw BuildException('SR food ${r['fdc_id']}: bad amount');
    }
    (amounts[r['fdc_id']!] ??= {})[nutrient] = value;
  }

  final found = <Ingredient>[];
  for (final MapEntry(key: fdc, value: id) in wanted.entries) {
    final name = names[fdc];
    final v = amounts[fdc];
    if (name == null || v == null || v.length != 4) {
      throw BuildException('SR $id: no name or not all four values');
    }
    found.add(
      Ingredient(
        id: id,
        name: name,
        kcal: v[_kcal]!,
        protein: v[_protein]!,
        fat: v[_fat]!,
        carbs: v[_carbs]!,
      ),
    );
  }
  final missing = ids.difference({for (final i in found) i.id});
  if (missing.isNotEmpty) {
    throw BuildException('SR: no food ${missing.join(', ')}');
  }
  return found;
}
