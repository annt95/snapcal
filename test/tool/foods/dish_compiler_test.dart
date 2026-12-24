import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/estimate/domain/estimate_bounds.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/features/food_search/domain/food_meal.dart';
import 'package:snapcal/features/food_search/domain/food_row.dart';
import 'package:snapcal/features/food_search/domain/food_source.dart';

import '../../../tool/foods/dish_compiler.dart';
import '../../../tool/foods/usda_source.dart';
import 'committed_dishes.dart';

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

    test('an edited name, low amount or macro also drops the dish', () {
      final approval = _approve(_one().sheet);
      for (final name in ['Dish', 'M\u00f3n', 'Makanan', 'Plato', 'Prato']) {
        final built = compileDishes(
          dishes: 'c001\tDish\tM\u00f3n\tMakanan\tPlato\tPrato\t$approval\n'
              .replaceFirst(name, '$name x'),
          recipes: _recipes,
          ingredients: _ingredients,
        );
        expect(parseFoodTable(built.asset).rows, isEmpty, reason: name);
      }
      for (final built in [
        _one(approval: approval, recipes: _recipes.replaceFirst('100', '101')),
        _one(
          approval: approval,
          ingredients: _ingredients.replaceFirst('\t10.0\t', '\t11.0\t'),
        ),
        _one(
          approval: approval,
          ingredients: _ingredients.replaceFirst('100.0', '99.0'),
        ),
        _one(
          approval: approval,
          ingredients: _ingredients.replaceFirst('40.0', '41.0'),
        ),
        _one(approval: approval, recipes: 'c001\tu1\t100\t200\tbase\n'),
      ]) {
        expect(parseFoodTable(built.asset).rows, isEmpty);
      }
    });

    test('an approval that cannot be read stops the build', () {
      for (final bad in ['ok', 'An 2026-12-24', 'An today 0123abcd']) {
        expect(() => _one(approval: bad), _fails('approval'), reason: bad);
      }
    });

    test('the asset holds only approved ids', () {
      final approved = {
        for (final d in parseDishes(readRepoFile('tool/foods/dishes.tsv')))
          if (d.approval != kPending) d.id,
      };
      final shipped = parseFoodTable(
        readRepoFile('assets/foods/${kDishSource.file}'),
      ).rows.map((r) => r.id);
      expect(approved.containsAll(shipped), isTrue);
    });
  });

  group('the committed files', () {
    test('rebuilding gives the same asset, sheet and ingredient snapshot, '
        'byte for byte', () {
      final built = committedDishes();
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
          readRepoFile('assets/foods/${kUsdaSource.file}'),
        ).rows)
          r.id: r,
      };
      for (final i in parseIngredients(
        readRepoFile('tool/foods/ingredients.tsv'),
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
      final rows = allApprovedDishes();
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

  // The words a reader relies on in the names. Both are about the committed
  // files, so a recipe edit that adds pork or rice has to touch the name too.
  group('the dish names', () {
    final dishes = parseDishes(readRepoFile('tool/foods/dishes.tsv'));
    final ingredients = parseIngredients(
      readRepoFile('tool/foods/ingredients.tsv'),
    );
    final recipes = parseRecipes(readRepoFile('tool/foods/recipes.tsv'));
    bool uses(Dish dish, RegExp ingredient) => recipes.any(
      (l) =>
          l.dish == dish.id &&
          ingredient.hasMatch(ingredients[l.ingredient]!.name),
    );

    test('say "babi" in Indonesian when the recipe has pork', () {
      final pork = RegExp(
        r'\b(pork|ham|pate|bacon|lard|sausage|chorizo|pig)\b',
        caseSensitive: false,
      );
      final withPork = dishes.where((d) => uses(d, pork)).toList();
      expect(withPork, isNotEmpty);
      for (final d in withPork) {
        expect(d.names['id']!.toLowerCase(), contains('babi'), reason: d.id);
      }
    });

    // Shrimp chips and oyster sauce are left out on purpose: a cracker on the
    // side or a seasoning is not the shellfish the dish is made with.
    test('name the shrimp or crab in id, es and pt', () {
      for (final (ingredient, words) in [
        (
          RegExp(r'^Shrimp(?! chips)'),
          {'id': 'udang', 'es': 'camarón', 'pt': 'camarão'},
        ),
        (
          RegExp(r'^Crab'),
          {'id': 'kepiting', 'es': 'cangrejo', 'pt': 'caranguejo'},
        ),
      ]) {
        final found = dishes.where((d) => uses(d, ingredient)).toList();
        expect(found, isNotEmpty);
        for (final d in found) {
          for (final e in words.entries) {
            expect(d.names[e.key], contains(e.value), reason: d.id);
          }
        }
      }
    });

    // Shrimp paste has no row, so a fish sauce line stands in for it and the
    // note is the only trace.
    test('name the shrimp where the paste has a stand-in', () {
      final marked = {
        for (final l in recipes)
          if (l.note.contains('(có tôm)')) l.dish,
      };
      expect(marked, ['c004', 'c005', 'c007']);
      for (final d in dishes.where((d) => marked.contains(d.id))) {
        for (final (language, word) in [
          // "mắm ruốc", "mắm tôm": the paste, not whole shrimp in the bowl.
          ('vi', 'mắm'),
          ('en', 'shrimp'),
          ('id', 'udang'),
          ('es', 'camarón'),
          ('pt', 'camarão'),
        ]) {
          expect(d.names[language], contains(word), reason: d.id);
        }
      }
    });

    test('say in every language what is left out, and then leave rice out', () {
      const without = {
        'vi': 'chưa gồm',
        'id': 'tanpa',
        'en': 'without',
        'es': '(sin ',
        'pt': '(sem ',
      };
      for (final d in dishes) {
        final said = {
          for (final e in without.entries) d.names[e.key]!.contains(e.value),
        };
        expect(said, hasLength(1), reason: d.id);
        if (said.single) {
          expect(uses(d, RegExp('^Rice, white')), isFalse, reason: d.id);
        }
      }
    });

    // The test above only compares the languages with each other: a name that
    // lost the words in all five would still pass it.
    test('keep saying what these dishes leave out', () {
      final said = [
        for (final d in dishes)
          if (d.names['en']!.contains('without')) d.id,
      ];
      expect(said, [
        for (var i = 19; i <= 25; i++) 'c0$i',
        'c032',
        'c033',
        'c035',
        for (var i = 38; i <= 44; i++) 'c0$i',
      ]);
    });

    test(
      'leave out the bread and noodles that the beef stew name excludes',
      () {
        final stew = dishes.singleWhere((d) => d.id == 'c024');
        expect(stew.names['en'], contains('without bread or noodles'));
        expect(
          uses(stew, RegExp(r'^Bread\b|noodles', caseSensitive: false)),
          isFalse,
        );
      },
    );

    test('fit the meal log without being cut', () {
      for (final d in dishes) {
        for (final name in d.names.values) {
          expect(name.length, lessThanOrEqualTo(kMaxNameLength), reason: name);
        }
      }
    });
  });

  // SR Legacy is not in the app's tables, so nothing else would notice a hand
  // edit of these values. Compare new rows with the download before adding them.
  test('golden SR Legacy rows', () {
    final rows = [
      for (final line in readRepoFile('tool/foods/ingredients.tsv').split('\n'))
        if (line.startsWith('s')) line,
    ];
    expect(rows, _goldenSr);
  });

  test('a different computed row changes the hash', () {
    final dish = parseDishes(
      'c001\tDish\tMón\tMakanan\tPlato\tPrato\tpending\n',
    );
    final lines = parseRecipes(_recipes);
    final values = parseIngredients(_ingredients);
    FoodRow row(String kcal) =>
        parseFoodRow('c001\tDish\t\t\t\t\t$kcal\t1.0\t1.0\t1.0\ttyp:155');
    expect(
      dishHash(dish.single, lines, values, row('100.0-200.0')),
      isNot(dishHash(dish.single, lines, values, row('100.0-201.0'))),
    );
  });

  group('the build stops on', () {
    test('text that could hide or format something on the sheet', () {
      for (final bad in ['a\u200Bb', 'a\u0007b', '<b>', '[x](y)', 'a`b']) {
        for (final build in [
          () => _one(recipes: 'c001\tu1\t100\t200\t$bad\n'),
          () => _one(ingredients: _ingredients.replaceFirst('Flour food', bad)),
          () => compileDishes(
            dishes: 'c001\t$bad\tMón\tMakanan\tPlato\tPrato\tpending\n',
            recipes: _recipes,
            ingredients: _ingredients,
          ),
          () => _one(approval: '$bad 2026-12-24 0123abcd'),
        ]) {
          expect(build, throwsA(isA<BuildException>()), reason: bad);
        }
      }
    });

    test('an energy range wider than 2.5 times', () {
      expect(
        () => _one(recipes: 'c001\tu1\t40\t200\tbase\n'),
        _fails('too wide'),
      );
    });

    test('an energy range just over 2.5 times, not one of exactly 2.5', () {
      expect(_one(recipes: 'c001\tu1\t100\t250\tx\n').asset, isNotEmpty);
      expect(
        () => _one(recipes: 'c001\tu1\t100\t251\tx\n'),
        _fails('too wide'),
      );
    });

    test('a serving too large to be saved', () {
      expect(
        () => _one(recipes: 'c001\tu1\t2000\t3000\tx\n'),
        _fails('too large'),
      );
    });

    test('a negative amount of anything but water, or no weight left', () {
      const water = 'u94000100\tWater\t0.0\t0.0\t0.0\t0.0\n';
      expect(
        _one(
          recipes: '${_recipes}c001\tu94000100\t-30\t-10\tdried\n',
          ingredients: '$_ingredients$water',
        ).asset,
        isNotEmpty,
      );
      expect(
        () => _one(
          recipes: 'c001\tu1\t1\t2\tx\nc001\tu94000100\t-9\t-9\tdried\n',
          ingredients: '$_ingredients$water',
        ),
        _fails('no weight left'),
      );
    });

    test('a water line that is negative at one end only', () {
      const water = 'u94000100\tWater\t0.0\t0.0\t0.0\t0.0\n';
      expect(
        () => _one(
          recipes: '${_recipes}c001\tu94000100\t-10\t10\tx\n',
          ingredients: '$_ingredients$water',
        ),
        _fails('bad amount'),
      );
    });

    test('a water row that holds something', () {
      for (final values in [
        '1.0\t0.0\t0.0\t0.0',
        '0.0\t0.1\t0.0\t0.0',
        '0.0\t0.0\t0.0\t0.1',
      ]) {
        expect(
          () => _one(ingredients: '${_ingredients}u94000100\tWater\t$values\n'),
          _fails('water with a value'),
          reason: values,
        );
      }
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

const _goldenSr = [
  's10173\tPork, fresh, variety meats and by-products, feet, cooked, simmered\t238.0\t21.94\t16.05\t0.0',
  's11008\tArtichokes, (globe or french), cooked, boiled, drained, without salt\t53.0\t2.89\t0.34\t11.95',
  's11504\tWater convolvulus, cooked, boiled, drained, without salt\t20.0\t2.08\t0.24\t3.7',
  's11677\tShallots, raw\t72.0\t2.5\t0.1\t16.8',
  's12104\tNuts, coconut meat, raw\t354.0\t3.33\t33.49\t15.23',
  's12115\tNuts, coconut cream, raw (liquid expressed from grated meat)\t330.0\t3.63\t34.68\t6.65',
  's12131\tNuts, macadamia nuts, raw\t718.0\t7.91\t75.77\t13.82',
  's16081\tMung beans, mature seeds, cooked, boiled, without salt\t105.0\t7.02\t0.38\t19.15',
  's16174\tTempeh, cooked\t195.0\t19.91\t11.38\t7.62',
  's18368\tWonton wrappers (includes egg roll wrappers)\t291.0\t9.8\t1.5\t57.9',
  's20027\tCornstarch\t381.0\t0.26\t0.05\t91.27',
  's20054\tRice, white, glutinous, unenriched, uncooked\t370.0\t6.81\t0.55\t81.68',
  's20061\tRice flour, white, unenriched\t366.0\t5.95\t1.42\t80.13',
  's20081\tWheat flour, white, all-purpose, enriched, bleached\t364.0\t10.33\t0.98\t76.31',
  's6170\tSoup, stock, beef, home-prepared\t13.0\t1.97\t0.09\t1.2',
  's6172\tSoup, stock, chicken, home-prepared\t36.0\t2.52\t1.2\t3.53',
  's7029\tHam, sliced, regular (approximately 11% fat)\t164.0\t16.6\t8.8\t3.63',
];
