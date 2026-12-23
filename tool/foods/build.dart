/// Builds the bundled food tables. See `tool/foods/README.md`.
///
/// `dart run tool/foods/build.dart --usda <unpacked FNDDS CSV folder>`
library;

import 'dart:io';

import 'package:snapcal/features/food_search/domain/food_source.dart';

import 'usda_source.dart';

void main(List<String> args) {
  if (args.length != 2 || args[0] != '--usda') {
    stderr.writeln('usage: dart run tool/foods/build.dart --usda <dir>');
    exit(64);
  }
  if (!File('pubspec.yaml').existsSync()) {
    stderr.writeln('run from the repository root');
    exit(64);
  }
  String read(String name) => File('${args[1]}/$name').readAsStringSync();
  try {
    final usda = buildUsda(
      foodCsv: read('food.csv'),
      surveyCsv: read('survey_fndds_food.csv'),
      categoryCsv: read('wweia_food_category.csv'),
      nutrientCsv: read('food_nutrient.csv'),
      portionCsv: read('food_portion.csv'),
    );
    // Written only after every check passed. Bytes, so Windows adds no CR.
    File('assets/foods/${kUsdaSource.file}').writeAsStringSync(usda.tsv);
    stdout.writeln(
      'usda: ${usda.kept} foods, ${usda.energyGaps} with an energy gap',
    );
  } on Object catch (e) {
    stderr.writeln(e);
    exit(1);
  }
}
