/// The row format of the bundled food tables. The app reads and
/// `tool/foods/build.dart` writes with this one file, so it must stay free of
/// Flutter imports (`dart run` has no `dart:ui`).
library;

import 'dart:convert';

import 'package:snapcal/features/estimate/domain/nutrient_range.dart';

/// Name columns, in file order.
const List<String> kFoodLanguages = ['en', 'vi', 'id', 'es', 'pt'];

/// The portions a row may carry. [sourceText] is the only FNDDS portion
/// description accepted for the unit: the other descriptions are free English
/// text that nobody could translate.
enum FoodUnit {
  typ('Quantity not specified'),
  cup('1 cup'),
  tbsp('1 tablespoon'),
  tsp('1 teaspoon'),
  floz('1 fl oz'),
  small('1 small'),
  medium('1 medium'),
  large('1 large'),
  piece('1 piece'),
  slice('1 slice');

  const FoodUnit(this.sourceText);

  final String sourceText;
}

typedef FoodPortion = ({FoodUnit unit, double grams});

/// One food. Amounts are per 100 g: a table food has `low == high`, a
/// calculated dish a real range.
class FoodRow {
  const FoodRow({
    required this.id,
    required this.names,
    required this.kcal,
    required this.protein,
    required this.fat,
    required this.carbs,
    this.portions = const [],
  });

  final String id;

  /// Language code to name; languages without a name are absent.
  final Map<String, String> names;
  final NutrientRange kcal;
  final NutrientRange protein;
  final NutrientRange fat;
  final NutrientRange carbs;
  final List<FoodPortion> portions;
}

final _id = RegExp(r'^[a-z]\d+$');
final _number = RegExp(r'^\d+(\.\d+)?$');
final _separator = RegExp(r'[\t\r\n]');

double _parseNumber(String text) {
  if (!_number.hasMatch(text)) throw FormatException('bad number: $text');
  final value = double.parse(text);
  // Enough digits parse to infinity.
  if (!value.isFinite) throw FormatException('bad number: $text');
  return value;
}

NutrientRange _parseAmount(String text) {
  final parts = text.split('-');
  if (parts.length > 2) throw FormatException('bad amount: $text');
  final low = _parseNumber(parts.first);
  final high = _parseNumber(parts.last);
  if (low > high) throw FormatException('bad amount: $text');
  return NutrientRange(low, high);
}

FoodPortion _parsePortion(String text) {
  final parts = text.split(':');
  final unit = parts.length == 2 ? FoodUnit.values.asNameMap()[parts[0]] : null;
  if (unit == null) throw FormatException('bad portion: $text');
  final grams = _parseNumber(parts[1]);
  if (grams <= 0) throw FormatException('bad portion: $text');
  return (unit: unit, grams: grams);
}

/// Throws [FormatException] on anything off-format.
FoodRow parseFoodRow(String line) {
  final c = line.split('\t');
  if (c.length != 11) throw FormatException('need 11 columns: $line');
  if (!_id.hasMatch(c[0])) throw FormatException('bad id: ${c[0]}');
  final names = {
    for (var i = 0; i < kFoodLanguages.length; i++)
      if (c[i + 1].isNotEmpty) kFoodLanguages[i]: c[i + 1],
  };
  if (names.isEmpty) throw FormatException('no name: ${c[0]}');
  return FoodRow(
    id: c[0],
    names: names,
    kcal: _parseAmount(c[6]),
    protein: _parseAmount(c[7]),
    fat: _parseAmount(c[8]),
    carbs: _parseAmount(c[9]),
    portions: c[10].isEmpty
        ? const []
        : [for (final p in c[10].split('|')) _parsePortion(p)],
  );
}

String _amount(NutrientRange r) => r.low == r.high
    ? r.low.toStringAsFixed(1)
    : '${r.low.toStringAsFixed(1)}-${r.high.toStringAsFixed(1)}';

/// Grams without a needless ".0": there are thousands of them.
String _grams(double g) =>
    g == g.roundToDouble() ? g.toStringAsFixed(0) : g.toString();

/// The line for [row], without a line break.
String formatFoodRow(FoodRow row) {
  for (final name in row.names.values) {
    if (name.contains(_separator)) throw FormatException('bad name: $name');
  }
  return [
    row.id,
    for (final language in kFoodLanguages) row.names[language] ?? '',
    _amount(row.kcal),
    _amount(row.protein),
    _amount(row.fat),
    _amount(row.carbs),
    [
      for (final p in row.portions) '${p.unit.name}:${_grams(p.grams)}',
    ].join('|'),
  ].join('\t');
}

/// A whole table file: `#key value` metadata lines, then one row per line.
/// Throws [FormatException] when `#rows` does not match, so a truncated asset
/// is never read as a smaller table.
({Map<String, String> meta, List<FoodRow> rows}) parseFoodTable(String text) {
  final meta = <String, String>{};
  final rows = <FoodRow>[];
  for (final line in const LineSplitter().convert(text)) {
    if (line.startsWith('#')) {
      final space = line.indexOf(' ');
      if (space > 1) {
        meta[line.substring(1, space)] = line.substring(space + 1);
      }
    } else if (line.isNotEmpty) {
      rows.add(parseFoodRow(line));
    }
  }
  if (meta['rows'] != '${rows.length}') {
    throw FormatException('#rows ${meta['rows']} but ${rows.length} rows');
  }
  return (meta: meta, rows: rows);
}
