/// Builds the bundled food tables. See `tool/foods/README.md`.
///
/// ```sh
/// dart run tool/foods/build.dart --usda <dir> --taco <text file>
/// ```
library;

import 'dart:io';

import 'package:snapcal/features/food_search/domain/food_source.dart';

import 'names.dart';
import 'taco_source.dart';
import 'usda_source.dart';

void main(List<String> args) {
  if (args.length != 4 || args[0] != '--usda' || args[2] != '--taco') {
    stderr.writeln(
      'usage: dart run tool/foods/build.dart --usda <dir> --taco <txt>',
    );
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
    final named = addNames(
      usda.tsv,
      File('tool/foods/names.tsv').readAsStringSync(),
    );
    final taco = buildTaco(File(args[3]).readAsStringSync());
    // Written only after every check passed. Bytes, so Windows adds no CR.
    File('assets/foods/${kUsdaSource.file}').writeAsStringSync(named);
    File('assets/foods/${kTacoSource.file}').writeAsStringSync(taco.tsv);
    stdout.writeln(
      'usda: ${usda.kept} foods, ${usda.energyGaps} with an energy gap\n'
      'taco: ${taco.kept} foods',
    );
  } on Object catch (e) {
    stderr.writeln(e);
    exit(1);
  }
}
