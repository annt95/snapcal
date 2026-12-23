/// Adds the translated names of `names.tsv` to the built USDA table. Pure
/// functions: the file reading and writing is in `build.dart`.
library;

import 'dart:convert';

import 'package:snapcal/features/food_search/domain/food_row.dart';

import 'usda_source.dart';

/// Foods with names in other languages (Appendix A of the plan).
const int kNamedFoods = 144;

/// [table] with the names added. Each line of [names] is `id en vi id es pt`;
/// the English name has to be the table's own for that id, so a new release
/// that renumbers or renames a food stops the build instead of putting a
/// translation on another food.
String addNames(String table, String names, {int expected = kNamedFoods}) {
  final extra = <String, List<String>>{};
  for (final line in const LineSplitter().convert(names)) {
    if (line.isEmpty || line.startsWith('#')) continue;
    final c = line.split('\t');
    if (c.length != 6 || c.any((v) => v.trim().isEmpty || v.trim() != v)) {
      throw BuildException('names: bad line "$line"');
    }
    if (extra.containsKey(c[0])) {
      throw BuildException('names: ${c[0]} twice');
    }
    for (final name in c.skip(2)) {
      checkFoodName(name);
    }
    extra[c[0]] = c.sublist(1);
  }
  if (extra.length != expected) {
    throw BuildException('names: ${extra.length} foods, expected $expected');
  }

  final out = <String>[];
  final used = <String>{};
  for (final line in const LineSplitter().convert(table)) {
    if (line.startsWith('#')) {
      out.add(line);
      continue;
    }
    final row = parseFoodRow(line);
    final added = extra[row.id];
    if (added == null) {
      out.add(line);
      continue;
    }
    if (row.names['en'] != added[0]) {
      throw BuildException(
        'names: ${row.id} is "${row.names['en']}", not "${added[0]}"',
      );
    }
    used.add(row.id);
    out.add(
      formatFoodRow(
        FoodRow(
          id: row.id,
          names: {
            'en': added[0],
            'vi': added[1],
            'id': added[2],
            'es': added[3],
            'pt': added[4],
          },
          kcal: row.kcal,
          protein: row.protein,
          fat: row.fat,
          carbs: row.carbs,
          portions: row.portions,
        ),
      ),
    );
  }
  final missing = extra.keys.where((id) => !used.contains(id));
  if (missing.isNotEmpty) {
    throw BuildException('names: no food ${missing.join(', ')}');
  }
  return '${out.join('\n')}\n';
}
