import 'dart:io';

import 'package:snapcal/features/food_search/domain/food_row.dart';

import '../../../tool/foods/dish_compiler.dart';

String readRepoFile(String path) => File(path).readAsStringSync();

/// The build of the committed dish files, optionally with an edit on the way.
({String asset, String sheet, String ingredients}) committedDishes([
  String Function(String dishes)? edit,
  String Function(String recipes)? editRecipes,
]) {
  final dishes = readRepoFile('tool/foods/dishes.tsv');
  final recipes = readRepoFile('tool/foods/recipes.tsv');
  return compileDishes(
    dishes: edit?.call(dishes) ?? dishes,
    recipes: editRecipes?.call(recipes) ?? recipes,
    ingredients: readRepoFile('tool/foods/ingredients.tsv'),
  );
}

/// Every dish approved as it stands, to check the rows that could ship.
List<FoodRow> allApprovedDishes() {
  final codes = [
    for (final m in RegExp(
      '`([0-9a-f]{8})`',
    ).allMatches(committedDishes().sheet))
      m[1]!,
  ];
  var next = 0;
  // The approval column of every dish, whether or not it already holds one, so
  // this stays true once real approvals are committed.
  final built = committedDishes(
    (d) => d.replaceAllMapped(
      RegExp(r'^(c\d{3}\t.*\t)[^\t\r\n]+', multiLine: true),
      (m) => '${m[1]}An 2026-12-24 ${codes[next++]}',
    ),
  );
  return parseFoodTable(built.asset).rows;
}
