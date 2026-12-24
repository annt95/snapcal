/// Turns the FNDDS survey CSV files into `usda.tsv`. Pure functions: the file
/// reading and writing is in `build.dart`.
library;

import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/features/food_search/domain/food_row.dart';
import 'package:snapcal/features/food_search/domain/food_source.dart';

import 'csv.dart';

/// Foods that must survive the filter for release 2024-10-31. A different
/// count means the input or the rules changed, and someone has to look.
const int kUsdaRows = 5212;

/// Kept foods whose energy is far from 4P + 9F + 4C are only counted (alcohol,
/// fibre and sweeteners do that); more than this many means misread columns.
const int kUsdaMaxEnergyGaps = 120;

const double _maxPortionGrams = 2500;

/// Stops the build; nothing is written.
class BuildException implements Exception {
  const BuildException(this.message);

  final String message;

  @override
  String toString() => 'BuildException: $message';
}

/// The records of one CSV file, read by column name.
List<Map<String, String>> csvRecords(
  String file,
  String text,
  List<String> columns,
) {
  final rows = parseCsv(text);
  if (rows.isEmpty) throw BuildException('$file is empty');
  final header = rows.first;
  final at = <String, int>{};
  for (final column in columns) {
    final i = header.indexOf(column);
    if (i < 0) throw BuildException('$file: missing column $column');
    at[column] = i;
  }
  return [
    for (final row in rows.skip(1))
      if (row.length != header.length)
        throw BuildException('$file: short row ${row.join(',')}')
      else
        {for (final e in at.entries) e.key: row[e.value]},
  ];
}

// FNDDS nutrient numbers, which is what `food_nutrient.nutrient_id` holds.
const _kcal = '208', _protein = '203', _fat = '204', _carbs = '205';

final _foodCode = RegExp(r'^\d{8}$');
final _droppedCategory = RegExp(r'^(Baby|Formula|Human milk)');
final _droppedName = RegExp(
  r'as ingredient|for use with|for use on',
  caseSensitive: false,
);
// "Not further specified" and "not specified as to ..." mean nothing to a user.
final _noise = RegExp(r', (NFS\b|NS as to [^,]*)');

final _orNfs = RegExp(r' or NFS\b');
// A calorie figure in a name would be an exact number, and would show even with
// numbers hidden.
final _energyInName = RegExp(
  r'\b\d+[ -]?(calories?|kcal)\b',
  caseSensitive: false,
);
final _spaces = RegExp(r'\s{2,}');
final _trailingComma = RegExp(r'[,\s]+$');
final _spaceComma = RegExp(r'\s+,');

/// What no cleaned name may still hold.
final _unclean = RegExp(
  r'\d\s*-?\s*([Cc]alorie|CALORIE|[Kk]cal)|\bNFS\b|,\s*$|\s{2}|\s,',
);

String cleanFoodName(String description) => description
    .replaceAll(_noise, '')
    .replaceAll(_orNfs, '')
    .replaceAll(_energyInName, '')
    .replaceAll(_spaces, ' ')
    .replaceAll(_spaceComma, ',')
    .replaceAll(_trailingComma, '')
    .trim();

// Invisible in a name, or able to break or reorder a line.
final invisibleCharacters = RegExp(
  r'[\p{Cc}\p{Cf}\p{Zl}\p{Zp}]',
  unicode: true,
);

/// Throws when [name] holds something the cleaning should have removed: a new
/// release may word it in a way the rules above do not catch.
void checkFoodName(String name) {
  if (name.isEmpty ||
      _unclean.hasMatch(name) ||
      invisibleCharacters.hasMatch(name)) {
    throw BuildException('unclean food name "$name"');
  }
}

/// The table file text, the number of foods in it and how many of them have an
/// energy gap.
({String tsv, int kept, int energyGaps}) buildUsda({
  required String foodCsv,
  required String surveyCsv,
  required String categoryCsv,
  required String nutrientCsv,
  required String portionCsv,
  int expectedRows = kUsdaRows,
  int maxEnergyGaps = kUsdaMaxEnergyGaps,
}) {
  final descriptions = {
    for (final r in csvRecords('food.csv', foodCsv, ['fdc_id', 'description']))
      r['fdc_id']!: r['description']!,
  };
  final categories = {
    for (final r in csvRecords('wweia_food_category.csv', categoryCsv, [
      'wweia_food_category',
      'wweia_food_category_description',
    ]))
      r['wweia_food_category']!: r['wweia_food_category_description']!,
  };

  final amounts = <String, Map<String, double>>{};
  for (final r in csvRecords('food_nutrient.csv', nutrientCsv, [
    'fdc_id',
    'nutrient_id',
    'amount',
  ])) {
    final nutrient = r['nutrient_id']!;
    if (!const {_kcal, _protein, _fat, _carbs}.contains(nutrient)) continue;
    final text = r['amount']!;
    if (text.isEmpty) continue;
    final value = double.tryParse(text);
    if (value == null || !value.isFinite || value < 0) {
      throw BuildException('food ${r['fdc_id']}: bad amount $text');
    }
    if (value > (nutrient == _kcal ? 902 : 100)) {
      throw BuildException(
        'food ${r['fdc_id']}: $text per 100 g of nutrient $nutrient',
      );
    }
    // -0.0 would be written as "-0.0", which the app refuses to read.
    (amounts[r['fdc_id']!] ??= {})[nutrient] = value == 0 ? 0 : value;
  }

  final portions = <String, List<({int order, FoodPortion portion})>>{};
  final units = {for (final u in FoodUnit.values) u.sourceText: u};
  for (final r in csvRecords('food_portion.csv', portionCsv, [
    'fdc_id',
    'seq_num',
    'portion_description',
    'gram_weight',
  ])) {
    final unit = units[r['portion_description']];
    if (unit == null) continue;
    final grams = double.tryParse(r['gram_weight']!);
    if (grams == null || !grams.isFinite || grams < 0) {
      throw BuildException('food ${r['fdc_id']}: bad gram weight');
    }
    if (grams == 0 || grams > _maxPortionGrams) continue;
    (portions[r['fdc_id']!] ??= []).add((
      order: int.tryParse(r['seq_num']!) ?? 0,
      portion: (unit: unit, grams: grams),
    ));
  }

  final survey = csvRecords('survey_fndds_food.csv', surveyCsv, [
    'fdc_id',
    'food_code',
    'wweia_category_number',
  ]);
  final codes = <String>{};
  for (final r in survey) {
    final code = r['food_code']!;
    if (!_foodCode.hasMatch(code)) {
      throw BuildException('bad food code "$code"');
    }
    if (!codes.add(code)) throw BuildException('duplicate food code $code');
  }
  // Lowest code first, so a name clash keeps it and the output order is fixed.
  survey.sort(
    (a, b) => int.parse(a['food_code']!).compareTo(int.parse(b['food_code']!)),
  );

  final names = <String>{};
  final lines = <String>[];
  var energyGaps = 0;
  for (final r in survey) {
    final fdc = r['fdc_id']!;
    final description = descriptions[fdc];
    final category = categories[r['wweia_category_number']];
    if (description == null || category == null) {
      throw BuildException('food $fdc: no description or category');
    }
    final v = amounts[fdc];
    if (v == null || v.length != 4) continue;
    if (_droppedCategory.hasMatch(category)) continue;
    if (_droppedName.hasMatch(description)) continue;
    final name = cleanFoodName(description);
    checkFoodName(name);
    if (!names.add(name)) continue;

    final kcal = v[_kcal]!;
    final fromMacros = 4 * v[_protein]! + 9 * v[_fat]! + 4 * v[_carbs]!;
    final allowed = kcal * 0.25 > 25 ? kcal * 0.25 : 25;
    if ((kcal - fromMacros).abs() > allowed) energyGaps++;

    final byUnit = <FoodUnit, double>{};
    for (final p in (portions[fdc] ?? [])..sort((a, b) => a.order - b.order)) {
      byUnit.putIfAbsent(p.portion.unit, () => p.portion.grams);
    }
    lines.add(
      formatFoodRow(
        FoodRow(
          id: '${kUsdaSource.prefix}${r['food_code']}',
          names: {'en': name},
          kcal: NutrientRange(kcal, kcal),
          protein: NutrientRange(v[_protein]!, v[_protein]!),
          fat: NutrientRange(v[_fat]!, v[_fat]!),
          carbs: NutrientRange(v[_carbs]!, v[_carbs]!),
          portions: [
            for (final unit in FoodUnit.values)
              if (byUnit[unit] case final grams?) (unit: unit, grams: grams),
          ],
        ),
      ),
    );
  }

  if (lines.length != expectedRows) {
    throw BuildException('kept ${lines.length} foods, expected $expectedRows');
  }
  if (energyGaps > maxEnergyGaps) {
    throw BuildException('$energyGaps foods with an energy gap');
  }
  final header = [
    '#source USDA FNDDS',
    '#version 2024-10-31',
    '#license CC0-1.0',
    '#url https://fdc.nal.usda.gov/download-datasets',
    '#rows ${lines.length}',
  ];
  return (
    tsv: '${[...header, ...lines].join('\n')}\n',
    kept: lines.length,
    energyGaps: energyGaps,
  );
}
