/// Turns the text of the TACO PDF (`pdftotext -table -enc UTF-8`) into
/// `taco.tsv`. Pure functions: the file reading and writing is in `build.dart`.
library;

import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/features/food_search/domain/food_row.dart';
import 'package:snapcal/features/food_search/domain/food_source.dart';

import 'usda_source.dart';

/// Foods in Table 1 of the 4th edition, numbered from 1, and those left after
/// dropping [kTacoLeftOut] and the ones without energy or a macro.
const int kTacoRead = 597;
const int kTacoRows = 592;

/// Foods left out by number: 23 is an infant porridge cereal, and the app is for
/// adults (baby food is left out of the USDA table too).
const Set<int> kTacoLeftOut = {23};

/// Sugar cane spirit and beer. Their energy comes from alcohol, which no macro
/// column holds, and their names carry a footnote number.
const Set<int> kTacoAlcohol = {472, 474};

/// Baking powder, printed with 90 kcal and 43.9 g of carbohydrate: its
/// carbonates count as carbohydrate and give no energy.
const int kTacoBakingPowder = 513;

// The composition pages and the vitamin pages alternate, and both start their
// lines with the food number: only the column headings tell them apart.
final _composition = RegExp(r'Umidade\s+Energia');
final _vitamins = RegExp(r'Manganês\s+Fósforo');
final _nextTable = RegExp(r'^Tabela\s+2');
final _foodLine = RegExp(r'^(\d{1,3})\s{2,}(\S.*)$');
final _value = RegExp(r'^(\d+(,\d+)?|Tr|NA|\*)$');
final _integer = RegExp(r'^\d+$');
final _gap = RegExp(r'\s{2,}');
final _space = RegExp(r'\s+');
final _spaceBeforeComma = RegExp(r' ,');
final _footnote = RegExp(r' \d$');
// "congelado,cozido" in print. A letter only: "5,5" is a decimal.
final _gluedComma = RegExp(r',(?=\p{L})', unicode: true);

bool _isValues(String part) => part.split(_space).every(_value.hasMatch);

/// The row, or null for a food without energy or a macro.
FoodRow? _food(int number, String rest, Set<int> alcohol) {
  Never fail(String why) => throw BuildException('TACO $number: $why');
  final parts = rest.trimRight().split(_gap);
  var at = 0;
  while (at < parts.length && !_isValues(parts[at])) {
    at++;
  }
  var name = parts
      .take(at)
      .join(' ')
      .replaceAll(_space, ' ')
      .replaceAll(_spaceBeforeComma, ',')
      .replaceAll(_gluedComma, ', ')
      .trim();
  if (alcohol.contains(number)) name = name.replaceAll(_footnote, '');
  final values = [for (final p in parts.skip(at)) ...p.split(_space)];
  for (final v in values) {
    if (!_value.hasMatch(v)) fail('unknown token "$v"');
  }
  if (name.isEmpty || values.length < 2) fail('no name or no values');

  // Moisture has a decimal comma or is NA. Two whole numbers first mean its
  // cell is empty and these are kcal and kJ.
  final noWater = _integer.hasMatch(values[0]) && _integer.hasMatch(values[1]);
  final cells = [if (noWater) '', ...values];
  // With the water cell empty the macro cells of a spirit are empty as well,
  // and only "not applicable" marks of other columns follow.
  final noMacros =
      noWater && cells.skip(3).every((v) => v == 'NA' || v == 'Tr');
  if (!noMacros && cells.length < 7) fail('too few values');
  final kcalText = cells[1];
  final kjText = cells[2];
  // Protein, fat, cholesterol, carbohydrate.
  final macros = noMacros
      ? const ['NA', 'NA', 'NA']
      : [cells[3], cells[4], cells[6]];
  if (kcalText == '*' || macros.contains('*')) return null;

  double amount(String v) =>
      v == 'Tr' || v == 'NA' ? 0 : double.parse(v.replaceAll(',', '.'));
  if (kjText == '*') fail('energy in kcal but not in kJ');
  final kcal = amount(kcalText);
  final protein = amount(macros[0]);
  final fat = amount(macros[1]);
  final carbs = amount(macros[2]);
  if (kcal > 902) fail('$kcal kcal per 100 g');
  for (final macro in [protein, fat, carbs]) {
    if (macro > 100) fail('$macro g per 100 g');
  }
  if ((kcal * 4.184 - amount(kjText)).abs() > 5) {
    fail('$kcal kcal does not match $kjText kJ');
  }
  final fromMacros = 4 * protein + 9 * fat + 4 * carbs;
  final allowed = kcal * 0.25 > 25 ? kcal * 0.25 : 25;
  if (!alcohol.contains(number) &&
      number != kTacoBakingPowder &&
      (kcal - fromMacros).abs() > allowed) {
    fail('$kcal kcal is far from its macros');
  }
  checkFoodName(name);
  return FoodRow(
    id: '${kTacoSource.prefix}$number',
    names: {'pt': name},
    kcal: NutrientRange(kcal, kcal),
    protein: NutrientRange(protein, protein),
    fat: NutrientRange(fat, fat),
    carbs: NutrientRange(carbs, carbs),
  );
}

/// The table file text and the number of foods in it.
({String tsv, int kept}) buildTaco(
  String text, {
  int expectedRead = kTacoRead,
  int expectedRows = kTacoRows,
  Set<int> alcohol = kTacoAlcohol,
  Set<int> leftOut = kTacoLeftOut,
}) {
  var composition = false;
  var read = 0;
  final lines = <String>[];
  for (final line in text.replaceAll('\f', '').split('\n')) {
    if (_composition.hasMatch(line)) composition = true;
    if (_vitamins.hasMatch(line)) composition = false;
    if (read > 0 && _nextTable.hasMatch(line)) break;
    if (!composition) continue;
    final match = _foodLine.firstMatch(line.trimRight());
    if (match == null) continue;
    final number = int.parse(match[1]!);
    // The first line of a number wins.
    if (number <= read) continue;
    if (number != read + 1) {
      throw BuildException('TACO $number follows $read: a row was lost');
    }
    read = number;
    if (leftOut.contains(number)) continue;
    final row = _food(number, match[2]!, alcohol);
    if (row != null) lines.add(formatFoodRow(row));
  }
  if (read != expectedRead) {
    throw BuildException('read $read TACO foods, expected $expectedRead');
  }
  if (lines.length != expectedRows) {
    throw BuildException(
      'kept ${lines.length} TACO foods, expected $expectedRows',
    );
  }
  final header = [
    '#source TACO (NEPA/UNICAMP)',
    '#version 4th edition, 2011',
    '#license Reproduction allowed with citation of the source',
    '#url https://nepa.unicamp.br/categoria/taco/',
    '#rows ${lines.length}',
  ];
  return (tsv: '${[...header, ...lines].join('\n')}\n', kept: lines.length);
}
