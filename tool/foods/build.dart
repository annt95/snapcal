/// Builds the bundled food tables. See `tool/foods/README.md`.
///
/// ```sh
/// dart run tool/foods/build.dart --usda <dir> --taco <text file> [--sr <dir>]
/// dart run tool/foods/build.dart --dishes-only
/// ```
library;

import 'dart:convert';
import 'dart:io';

import 'package:snapcal/features/food_search/domain/food_row.dart';
import 'package:snapcal/features/food_search/domain/food_source.dart';

import 'dish_compiler.dart';
import 'names.dart';
import 'sr_source.dart';
import 'taco_source.dart';
import 'usda_source.dart';

const _dishes = 'tool/foods/dishes.tsv';
const _recipes = 'tool/foods/recipes.tsv';
const _ingredients = 'tool/foods/ingredients.tsv';
const _sheet = 'docs/foods/dish-review.md';

String _read(String path) => File(path).readAsStringSync();

// Bytes, so Windows adds no CR.
void _write(String path, String text) => File(path)
  ..createSync(recursive: true)
  ..writeAsStringSync(text);

void _writeDishes(({String asset, String sheet, String ingredients}) dishes) {
  _write('assets/foods/${kDishSource.file}', dishes.asset);
  _write(_sheet, dishes.sheet);
  _write(_ingredients, dishes.ingredients);
}

/// The snapshot of the ingredients the recipes name: USDA ones from the table
/// just built, SR Legacy ones from [srDir] or, without it, as committed.
String _snapshot(String usdaTsv, String? srDir) {
  final used = {for (final l in parseRecipes(_read(_recipes))) l.ingredient};
  final found = <Ingredient>[];
  for (final line in const LineSplitter().convert(usdaTsv)) {
    if (line.startsWith('#') || !used.contains(line.split('\t').first)) {
      continue;
    }
    final row = parseFoodRow(line);
    found.add(
      Ingredient(
        id: row.id,
        name: row.names['en']!,
        kcal: row.kcal.low,
        protein: row.protein.low,
        fat: row.fat.low,
        carbs: row.carbs.low,
      ),
    );
  }
  final sr = {
    for (final id in used)
      if (id.startsWith('s')) id,
  };
  found.addAll(
    srDir == null
        ? parseIngredients(
            _read(_ingredients),
          ).values.where((i) => sr.contains(i.id))
        : buildSr(
            foodCsv: _read('$srDir/food.csv'),
            legacyCsv: _read('$srDir/sr_legacy_food.csv'),
            nutrientCsv: _read('$srDir/food_nutrient.csv'),
            ids: sr,
          ),
  );
  return formatIngredients(found);
}

void _build({required String usdaDir, required String taco, String? srDir}) {
  String read(String name) => _read('$usdaDir/$name');
  final usda = buildUsda(
    foodCsv: read('food.csv'),
    surveyCsv: read('survey_fndds_food.csv'),
    categoryCsv: read('wweia_food_category.csv'),
    nutrientCsv: read('food_nutrient.csv'),
    portionCsv: read('food_portion.csv'),
  );
  final named = addNames(usda.tsv, _read('tool/foods/names.tsv'));
  final tacoTable = buildTaco(_read(taco));
  final dishes = compileDishes(
    dishes: _read(_dishes),
    recipes: _read(_recipes),
    ingredients: _snapshot(named, srDir),
  );
  // Written only after every check passed.
  _write('assets/foods/${kUsdaSource.file}', named);
  _write('assets/foods/${kTacoSource.file}', tacoTable.tsv);
  _writeDishes(dishes);
  stdout.writeln(
    'usda: ${usda.kept} foods, ${usda.energyGaps} with an energy gap\n'
    'taco: ${tacoTable.kept} foods',
  );
}

void main(List<String> args) {
  final dishesOnly = args.length == 1 && args[0] == '--dishes-only';
  final full =
      (args.length == 4 || args.length == 6 && args[4] == '--sr') &&
      args[0] == '--usda' &&
      args[2] == '--taco';
  if (!dishesOnly && !full) {
    stderr.writeln(
      'usage: dart run tool/foods/build.dart --usda <dir> --taco <txt> '
      '[--sr <dir>]\n'
      '       dart run tool/foods/build.dart --dishes-only',
    );
    exit(64);
  }
  if (!File('pubspec.yaml').existsSync()) {
    stderr.writeln('run from the repository root');
    exit(64);
  }
  try {
    if (dishesOnly) {
      _writeDishes(
        compileDishes(
          dishes: _read(_dishes),
          recipes: _read(_recipes),
          ingredients: _read(_ingredients),
        ),
      );
    } else {
      _build(
        usdaDir: args[1],
        taco: args[3],
        srDir: args.length == 6 ? args[5] : null,
      );
    }
  } on Object catch (e) {
    stderr.writeln(e);
    exit(1);
  }
}
