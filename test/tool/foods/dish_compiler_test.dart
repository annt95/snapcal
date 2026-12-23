import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/features/food_search/domain/food_meal.dart';
import 'package:snapcal/features/food_search/domain/food_row.dart';
import 'package:snapcal/features/food_search/domain/food_source.dart';

import '../../../tool/foods/dish_compiler.dart';
import '../../../tool/foods/usda_source.dart';

String _read(String path) => File(path).readAsStringSync();

({String asset, String sheet, String ingredients}) _committed([
  String Function(String dishes)? edit,
  String Function(String recipes)? editRecipes,
]) {
  final dishes = _read('tool/foods/dishes.tsv');
  final recipes = _read('tool/foods/recipes.tsv');
  return compileDishes(
    dishes: edit?.call(dishes) ?? dishes,
    recipes: editRecipes?.call(recipes) ?? recipes,
    ingredients: _read('tool/foods/ingredients.tsv'),
  );
}

const _ingredients =
    'u1\tFlour food\t200.0\t10.0\t0.0\t40.0\n'
    'u2\tOil\t900.0\t0.0\t100.0\t0.0\n'
    'u3\tUnused\t1.0\t0.0\t0.0\t0.0\n';

const _recipes = 'c001\tu1\t100\t200\tbase\nc001\tu2\t0\t10\toil\n';

({String asset, String sheet, String ingredients}) _one({
  String approval = kPending,
  String recipes = _recipes,
  String ingredients = _ingredients,
}) => compileDishes(
  dishes: 'c001\tDish\tMón\tMakanan\tPlato\tPrato\t$approval\n',
  recipes: recipes,
  ingredients: ingredients,
);

/// The approval a reviewer would write for what the sheet shows now.
String _approve(String sheet) =>
    'An 2026-12-24 ${RegExp('`([0-9a-f]{8})`').firstMatch(sheet)![1]}';

/// Every dish approved as it stands, to check the rows that could ship.
List<FoodRow> _allApproved() {
  final codes = [
    for (final m in RegExp('`([0-9a-f]{8})`').allMatches(_committed().sheet))
      m[1]!,
  ];
  var next = 0;
  final built = _committed(
    (d) => d.replaceAllMapped(
      RegExp(r'\tpending$', multiLine: true),
      (_) => '\tAn 2026-12-24 ${codes[next++]}',
    ),
  );
  return parseFoodTable(built.asset).rows;
}

Matcher _fails(String text) => throwsA(
  isA<BuildException>().having((e) => e.message, 'message', contains(text)),
);

void main() {
  test('worked example: per 100 g of the middle weight, from low and high', () {
    final built = _one(approval: _approve(_one().sheet));
    // Weight (100+200)/2 + (0+10)/2 = 155 g. Energy 200 to 400+90 = 490 kcal,
    // protein 10 to 20 g, fat 0 to 10 g, carbs 40 to 80 g.
    expect(
      built.asset.split('\n'),
      contains(
        'c001\tDish\tMón\tMakanan\tPlato\tPrato\t129.0-316.1\t6.5-12.9\t'
        '0.0-6.5\t25.8-51.6\ttyp:155',
      ),
    );
    expect(built.sheet, contains('**190–490 kcal**'));
    // Only the rows the recipes use are kept.
    expect(built.ingredients, isNot(contains('Unused')));
  });

  group('approval', () {
    test('a pending dish never reaches the asset', () {
      final built = _one();
      expect(parseFoodTable(built.asset).rows, isEmpty);
      expect(built.sheet, contains('Trạng thái: chờ duyệt'));
    });

    test('a change to anything reviewed drops an approved dish', () {
      final approval = _approve(_one().sheet);
      expect(parseFoodTable(_one(approval: approval).asset).rows, hasLength(1));
      for (final built in [
        _one(approval: approval, recipes: _recipes.replaceFirst('200', '201')),
        _one(
          approval: approval,
          recipes: _recipes.replaceFirst('base', 'other'),
        ),
        _one(
          approval: approval,
          ingredients: _ingredients.replaceFirst('900.0', '899.0'),
        ),
      ]) {
        expect(parseFoodTable(built.asset).rows, isEmpty);
        expect(built.sheet, contains('chờ duyệt lại'));
      }
    });

    test('an approval that cannot be read stops the build', () {
      for (final bad in ['ok', 'An 2026-12-24', 'An today 0123abcd']) {
        expect(() => _one(approval: bad), _fails('approval'), reason: bad);
      }
    });

    test('the asset holds only approved ids', () {
      final approved = {
        for (final d in parseDishes(_read('tool/foods/dishes.tsv')))
          if (d.approval != kPending) d.id,
      };
      final shipped = parseFoodTable(
        _read('assets/foods/${kDishSource.file}'),
      ).rows.map((r) => r.id);
      expect(approved.containsAll(shipped), isTrue);
    });
  });

  group('the committed files', () {
    test('rebuilding gives the same asset, sheet and ingredient snapshot, '
        'byte for byte', () {
      final built = _committed();
      for (final (path, text) in [
        ('assets/foods/${kDishSource.file}', built.asset),
        ('docs/foods/dish-review.md', built.sheet),
        ('tool/foods/ingredients.tsv', built.ingredients),
      ]) {
        expect(File(path).readAsBytesSync(), utf8.encode(text), reason: path);
      }
    });

    test('the USDA ingredient values are the ones of the USDA table', () {
      final usda = {
        for (final r in parseFoodTable(
          _read('assets/foods/${kUsdaSource.file}'),
        ).rows)
          r.id: r,
      };
      for (final i in parseIngredients(
        _read('tool/foods/ingredients.tsv'),
      ).values) {
        if (!i.id.startsWith('u')) continue;
        final r = usda[i.id]!;
        expect(
          [i.name, i.kcal, i.protein, i.fat, i.carbs],
          [r.names['en'], r.kcal.low, r.protein.low, r.fat.low, r.carbs.low],
          reason: i.id,
        );
      }
    });

    test('all 50 dishes, approved, are at least +-20% wide and storable', () {
      final rows = _allApproved();
      expect(rows.map((r) => r.id), [
        for (var i = 1; i <= 50; i++) 'c${'$i'.padLeft(3, '0')}',
      ]);
      for (final row in rows) {
        expect(row.names.keys, kFoodLanguages, reason: row.id);
        final grams = row.portions.single.grams;
        expect(grams, lessThanOrEqualTo(maxGramsFor(row)), reason: row.id);
        final t = foodMeal(row, grams, name: row.names['en']!).totals;
        for (final NutrientRange r in [t.kcal, t.protein, t.carbs, t.fat]) {
          expect(
            (r.high - r.low) / 2,
            greaterThanOrEqualTo(0.2 * r.mid - 1e-9),
            reason: row.id,
          );
        }
      }
    });
  });

  group('the build stops on', () {
    test('an energy range wider than 2.5 times', () {
      expect(
        () => _one(recipes: 'c001\tu1\t40\t200\tbase\n'),
        _fails('too wide'),
      );
    });

    test('an unknown or repeated ingredient', () {
      expect(
        () => _one(recipes: 'c001\tu9\t1\t2\tx\n'),
        _fails('unknown ingredient'),
      );
      expect(
        () => _one(recipes: '${_recipes}c001\tu1\t1\t2\tx\n'),
        _fails('twice'),
      );
    });

    test('energy per 100 g that no dish has', () {
      expect(
        () => _one(recipes: 'c001\tu3\t100\t150\tx\n'),
        _fails('per 100 g'),
      );
      expect(() => _one(recipes: 'c001\tu2\t10\t20\tx\n'), _fails('per 100 g'));
    });

    test('a bad amount, a missing recipe or a recipe without a dish', () {
      expect(
        () => _one(recipes: 'c001\tu1\t200\t100\tx\n'),
        _fails('bad amount'),
      );
      expect(
        () => _one(recipes: 'c001\tu1\t-1\t100\tx\n'),
        _fails('bad number'),
      );
      expect(() => _one(recipes: ''), _fails('no recipe'));
      expect(
        () => _one(recipes: '${_recipes}c002\tu1\t1\t2\tx\n'),
        _fails('unknown dish'),
      );
    });
  });
}
