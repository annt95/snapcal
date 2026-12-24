import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/features/food_search/domain/food_row.dart';
import 'package:snapcal/features/food_search/domain/food_search.dart';

import '../../../tool/foods/committed_dishes.dart';

IndexedFood food(String id, String en, {String? vi, String? pt}) => IndexedFood(
  FoodRow(
    id: id,
    names: {'en': en, 'vi': ?vi, 'pt': ?pt},
    kcal: NutrientRange.zero,
    protein: NutrientRange.zero,
    fat: NutrientRange.zero,
    carbs: NutrientRange.zero,
  ),
);

List<String> ids(
  List<IndexedFood> foods,
  String query, [
  String language = 'en',
]) => [for (final f in searchFoods(foods, query, language).foods) f.id];

void main() {
  // Each rank test lists the winner second, with the higher id, so id order
  // alone would fail it.
  test('a name in the UI language ranks first', () {
    final foods = [
      food('u1', 'Com'),
      food('u2', 'Rice plate special', vi: 'Cơm tấm đặc biệt'),
    ];
    expect(ids(foods, 'com', 'vi'), ['u2', 'u1']);
    expect(ids(foods, 'com', 'en'), ['u1', 'u2']);
  });

  test('a query with diacritics prefers names that have them', () {
    final foods = [food('u1', 'x', vi: 'Bò'), food('u2', 'y', vi: 'Bơ')];
    expect(ids(foods, 'bơ', 'vi'), ['u2', 'u1']);
    expect(ids(foods, 'bo', 'vi'), ['u1', 'u2']);
  });

  test('a name starting with the first word ranks first', () {
    final foods = [food('u1', 'Fried rice'), food('u2', 'Rice, fried')];
    expect(ids(foods, 'rice'), ['u2', 'u1']);
  });

  test('whole words rank before prefixes', () {
    final foods = [food('u1', 'Hamburger'), food('u2', 'Ham, sliced, smoked')];
    expect(ids(foods, 'ham'), ['u2', 'u1']);
  });

  test('then the shorter name, then the id', () {
    final foods = [
      food('u1', 'Apple juice'),
      food('u3', 'Apple pie'),
      food('u2', 'Apple pie'),
    ];
    expect(ids(foods, 'apple'), ['u2', 'u3', 'u1']);
  });

  test('every word must match one and the same name', () {
    final foods = [food('u1', 'Chicken soup', vi: 'Canh gà')];
    expect(ids(foods, 'soup chick'), ['u1']);
    expect(ids(foods, 'chicken rice'), isEmpty);
    expect(ids(foods, 'chicken canh'), isEmpty);
    // A prefix, not a substring.
    expect(ids(foods, 'icken'), isEmpty);
    // English works in every UI language.
    expect(ids(foods, 'soup', 'vi'), ['u1']);
  });

  test('one character finds nothing', () {
    final foods = [food('u1', 'Apple')];
    expect(ids(foods, 'a'), isEmpty);
    expect(ids(foods, ' a, '), isEmpty);
    expect(ids(foods, 'ap'), ['u1']);
  });

  test('odd queries: punctuation, emoji and very long input find nothing '
      'without failing; decomposed and digit queries still match', () {
    final foods = [
      food('u1', 'Milk, reduced fat (2%)', vi: 'S\u1eefa b\u00e9o'),
    ];
    for (final query in ['', '   ', '!!', '%()', '\u{1F35A}\u{1F35A}', '2%']) {
      expect(ids(foods, query), isEmpty, reason: query);
    }
    expect(ids(foods, 'rice ' * 2000), isEmpty);
    expect(ids(foods, 'milk ' * 2000), ['u1']);
    expect(ids(foods, 'milk 2%'), ['u1']);
    expect(ids(foods, 'milk \u{1F95B}'), ['u1']);
    // "sua beo" as a decomposed keyboard sends it.
    expect(ids(foods, 'su\u031b\u0303a be\u0301o', 'vi'), ['u1']);
  });

  test('a plural finds the singular, as the same whole word', () {
    final foods = [
      food('u1', 'Chef salad with eggs'),
      food('u2', 'Eggplant'),
      food('u3', 'Egg, whole, boiled'),
    ];
    expect(ids(foods, 'eggs'), ['u3', 'u1', 'u2']);
    expect(ids([food('u1', 'Banana, raw')], 'bananas'), ['u1']);
    expect(ids([food('u1', "Reese's Pieces")], 'reeses'), ['u1']);
    // Three letters are left alone.
    expect(ids([food('u1', 'Ga')], 'gas'), isEmpty);
  });

  test('the singular never pushes a food holding the word itself down', () {
    final foods = [food('u1', 'Peach'), food('u2', 'Chicken and peas')];
    expect(ids(foods, 'peas'), ['u2', 'u1']);
    for (final word in ['hummus', 'molasses', 'swiss', 'asparagus']) {
      final named = [food('u1', 'Soup with $word'), food('u2', word)];
      expect(ids(named, word), ['u2', 'u1'], reason: word);
    }
  });

  test('decomposed diacritics rank like composed ones', () {
    final foods = [
      food('u1', 'x', vi: 'Bò'),
      food('u2', 'y', vi: 'Bơ'),
      food('u3', 'z', vi: 'Pho mát'),
      food('u4', 'w', vi: 'Phở'),
    ];
    // "bơ" and "phở" with combining marks, the second in both mark orders.
    expect(ids(foods, 'bo\u031b', 'vi'), ids(foods, 'bơ', 'vi'));
    expect(ids(foods, 'bo\u031b', 'vi').first, 'u2');
    for (final query in ['pho\u031b\u0309', 'pho\u0309\u031b']) {
      expect(ids(foods, query, 'vi'), ids(foods, 'phở', 'vi'));
      expect(ids(foods, query, 'vi').first, 'u4');
    }
  });

  test('one singular form is shared by both numbers', () {
    const pairs = {
      'peach': 'peaches',
      'mango': 'mangoes',
      'strawberry': 'strawberries',
      'cherry': 'cherries',
      'potato': 'potatoes',
      'sandwich': 'sandwiches',
      'cookie': 'cookies',
      'brownie': 'brownies',
      'smoothie': 'smoothies',
      'glass': 'glasses',
      'egg': 'eggs',
      'pea': 'peas',
    };
    for (final e in pairs.entries) {
      expect(singular(e.value), singular(e.key), reason: e.value);
    }
    for (final word in [
      'hummus',
      'swiss',
      'asparagus',
      'couscous',
      'gas',
      'pie',
      'anis',
    ]) {
      expect(singular(word), word);
    }
  });

  test('the noun of an English name ranks before a longer phrase', () {
    final foods = [food('u1', 'Pea salad'), food('u2', 'Green peas, raw')];
    expect(ids(foods, 'peas'), ['u2', 'u1']);
    expect(ids(foods, 'pea'), ['u2', 'u1']);
  });

  test('a table food ties before a dish, unless the dish is named in full', () {
    final foods = [
      food('c001', 'x', vi: 'Cơm gà (đĩa)'),
      food('u1', 'y', vi: 'Cơm trắng'),
      food('u2', 'z', vi: 'Bún chả cá'),
      food('c002', 'w', vi: 'Bún chả'),
    ];
    expect(ids(foods, 'cơm', 'vi'), ['u1', 'c001']);
    expect(ids(foods, 'com ga', 'vi'), ['c001']);
    expect(ids(foods, 'bun cha', 'vi'), ['c002', 'u2']);
  });

  test('a name opening with the words beats one with them scattered', () {
    final foods = [
      food('u1', 'x', vi: 'Nước cốt dừa'),
      food('u2', 'y', vi: 'Nước dừa không đường'),
    ];
    expect(ids(foods, 'nước dừa', 'vi'), ['u2', 'u1']);
  });

  test('a table food can be asked in full with or without parentheses', () {
    final foods = [
      food('u1', 'x', vi: 'Cá thu'),
      food('u2', 'y', vi: 'Cá (nướng)'),
    ];
    expect(ids(foods, 'cá', 'vi'), ['u2', 'u1']);
    final chicken = [
      food('u1', 'x', vi: 'Thịt gà xay'),
      food('u2', 'y', vi: 'Gà (thịt gà)'),
    ];
    expect(ids(chicken, 'thịt gà', 'vi'), ['u2', 'u1']);
    expect(ids([food('u1', 'x', vi: 'Bắp (ngô)')], 'ngô', 'vi'), ['u1']);
  });

  test('a dish is found by its name with the left-out wording', () {
    final foods = [
      food('c001', 'x', vi: 'Cá kho (chưa gồm cơm)'),
      food('c002', 'Sayur (tanpa nasi)'),
    ];
    for (final query in [
      'Cá kho (chưa gồm cơm)',
      'cá kho chưa gồm cơm',
      'ca kho chua gom com',
    ]) {
      expect(ids(foods, query, 'vi'), ['c001'], reason: query);
    }
    expect(ids(foods, 'sayur tanpa nasi'), ['c002']);
    // Not what this dish leaves out, and nothing but the wording.
    for (final query in [
      'sayur tanpa santan',
      'tanpa nasi',
      'tanpa',
      '(tanpa nasi)',
      'a tanpa nasi',
    ]) {
      expect(ids(foods, query), isEmpty, reason: query);
    }
  });

  test('one letter before the left-out wording is not a search', () {
    final foods = [food('c001', 'Ayam (tanpa nasi)')];
    expect(ids(foods, 'a tanpa nasi'), isEmpty);
    expect(ids(foods, 'ay tanpa nasi'), ['c001']);
  });

  test('what a dish leaves out does not find it', () {
    const names = {
      'vi': 'Cá kho (chưa gồm cơm)',
      'en': 'Braised fish, without rice',
      'pt': 'Peixe (sem arroz)',
    };
    final dish = [
      food('c001', names['en']!, vi: names['vi'], pt: names['pt']),
      food('c002', 'Soup (without rice)'),
    ];
    for (final query in ['cơm', 'rice', 'arroz', 'without', 'gồm']) {
      expect(ids(dish, query, 'vi'), isEmpty, reason: query);
    }
    expect(ids(dish, 'cá kho', 'vi'), ['c001']);
    // A table food's words are all searchable.
    expect(ids([food('u1', 'Beans without salt')], 'salt'), ['u1']);
  });

  test('left-out wording is cut from dish names only', () {
    final foods = [
      food('u1', 'Milk, without lactose'),
      food('u2', 'x', vi: 'Kopi (tanpa gula)'),
    ];
    expect(ids(foods, 'lactose'), ['u1']);
    expect(ids(foods, 'gula', 'vi'), ['u2']);
  });

  test('parentheses do not name a dish in full', () {
    final foods = [
      food('c001', 'x', vi: 'Cơm gà (cơm)'),
      food('u1', 'y', vi: 'Cơm trắng'),
    ];
    expect(ids(foods, 'cơm', 'vi'), ['u1', 'c001']);
  });

  group('the bundled table puts the plain food in the first five', () {
    late final List<IndexedFood> table;
    setUpAll(() {
      table = [
        for (final row in parseFoodTable(
          File('assets/foods/usda.tsv').readAsStringSync(),
        ).rows)
          IndexedFood(row),
      ];
    });

    List<String> top(String query) => [
      for (final f in searchFoods(table, query, 'en').foods.take(5))
        f.names['en']!,
    ];

    // FNDDS has no food called just "Egg" or "Peas": the closest are listed.
    const plain = {
      'peach peaches': 'Peach, raw',
      'mango mangoes': 'Mango, raw',
      'strawberr strawberri strawberrie strawberry strawberries':
          'Strawberries, raw',
      'cherr cherry cherries': 'Cherries, raw',
      'potato potatoes': 'Potato',
      'sandwich sandwiches': 'Sandwich',
      'egg eggs': 'Egg, whole, raw',
      'banana bananas': 'Banana, raw',
      'tomato tomatoes': 'Tomatoes, raw',
      'cookie cookies': 'Cookie',
      'pea peas': 'Green peas, raw',
      'bean beans': 'Beans',
      'brownie brownies': 'Cookie, brownie',
      'smoothie smoothies': 'Fruit smoothie',
      'hummus': 'Hummus, plain',
      'molasses': 'Molasses',
      'chicken': 'Chicken',
      'swiss': 'Cheese, Swiss',
      'asparagus': 'Asparagus, raw',
      'couscous': 'Couscous, plain, cooked',
    };
    for (final e in plain.entries) {
      for (final query in e.key.split(' ')) {
        test('"$query" finds ${e.value}', () {
          expect(top(query), contains(e.value));
        });
      }
    }
  });

  group('the bundled tables find the plain food first in each language', () {
    late final List<IndexedFood> table;
    setUpAll(() {
      table = [
        for (final file in ['usda', 'taco'])
          for (final row in parseFoodTable(
            File('assets/foods/$file.tsv').readAsStringSync(),
          ).rows)
            IndexedFood(row),
      ];
    });

    test('a translated food shows the UI language; a TACO food stays '
        'Portuguese and says so', () {
      FoodRow row(String id) => table.firstWhere((f) => f.row.id == id).row;
      const rice = {
        'en': 'Rice, white, cooked',
        'vi': 'Cơm trắng',
        'id': 'Nasi putih',
        'es': 'Arroz blanco',
        'pt': 'Arroz branco',
      };
      for (final language in kFoodLanguages) {
        expect(foodName(row('u56205001'), language), (
          name: rice[language],
          language: language,
        ));
        expect(foodName(row('t540'), language), (
          name: 'Feijoada',
          language: 'pt',
        ));
      }
    });

    const first = {
      'en': {'rice': 'Rice, fried'},
      'vi': {
        'cơm trắng': 'Cơm trắng',
        'com trang': 'Cơm trắng',
        'trứng': 'Trứng luộc',
        'chuối': 'Chuối',
        'gà': 'Gà (thịt gà)',
        'thịt gà': 'Gà (thịt gà)',
        'cơm': 'Cơm trắng',
        'com': 'Cơm trắng',
        'nước dừa': 'Nước dừa không đường',
        'tôm': 'Tôm (luộc hoặc hấp)',
        'cá': 'Cá (nướng)',
        'bún': 'Bún, bánh phở (đã nấu chín)',
        'bánh mì': 'Bánh mì Pháp',
        'nước cốt dừa': 'Nước cốt dừa',
        'phở': 'Phở',
        'pho': 'Phở',
        'bơ': 'Bơ',
        'bò': 'Thịt bò',
        'tao': 'Táo',
      },
      'id': {
        'nasi putih': 'Nasi putih',
        'telur': 'Telur rebus',
        'pisang': 'Pisang',
        'ayam': 'Ayam (daging ayam)',
        'daging ayam': 'Ayam (daging ayam)',
        'nasi': 'Nasi putih',
        'babi': 'Daging babi',
        'roti': 'Roti bulat',
        'nasi goreng': 'Nasi goreng',
        'udang': 'Udang (rebus atau kukus)',
        'ikan': 'Ikan (panggang)',
        'santan': 'Santan',
        'mie': 'Mie rebus matang',
      },
      'es': {
        'arroz': 'Arroz blanco',
        'huevo': 'Huevo frito',
        'plátano': 'Plátano (banana)',
        'platano': 'Plátano (banana)',
        'banana': 'Plátano (banana)',
        'pollo': 'Pollo',
        'manzana': 'Manzana',
      },
      'pt': {
        'arroz': 'Arroz branco',
        'ovo': 'Ovo frito',
        'feijoada': 'Feijoada',
        'frango': 'Frango',
        'café': 'Café, infusão 10%',
        'maçã': 'Maçã',
        'maca': 'Maçã',
        'feijao': 'Feijão',
      },
    };
    for (final language in first.entries) {
      for (final e in language.value.entries) {
        test('${language.key} "${e.key}" finds ${e.value}', () {
          final food = searchFoods(table, e.key, language.key).foods.first;
          expect(foodName(food, language.key), (
            name: e.value,
            language: language.key,
          ));
        });
      }
    }

    group('and still with all 50 dishes approved', () {
      late final List<IndexedFood> all;
      setUpAll(() {
        all = [...table, for (final r in allApprovedDishes()) IndexedFood(r)];
      });

      // "bò" is left to the dishes: their names open with it, "Thịt bò" not.
      for (final language in first.entries) {
        for (final e in language.value.entries) {
          if (e.key == 'bò' || e.key == 'nasi goreng') continue;
          test('${language.key} "${e.key}" finds ${e.value}', () {
            final food = searchFoods(all, e.key, language.key).foods.first;
            expect(foodName(food, language.key).name, e.value);
          });
        }
      }

      test('"chá" finds an infusion first', () {
        for (final foods in [table, all]) {
          final first = searchFoods(foods, 'chá', 'pt').foods.first;
          expect(foodName(first, 'pt').name, startsWith('Chá, '));
          expect(foodName(first, 'pt').name, contains('infusão'));
        }
      });

      test('every dish is first for its displayed name, typed with or '
          'without parentheses', () {
        final dishes = allApprovedDishes();
        for (final dish in dishes) {
          for (final language in kFoodLanguages) {
            final name = dish.names[language]!;
            for (final query in {name, name.replaceAll(RegExp('[(),]'), '')}) {
              expect(
                searchFoods(all, query, language).foods.firstOrNull?.id,
                dish.id,
                reason: '$language $query',
              );
            }
          }
        }
      });

      test('a dish asked for by its full name comes first', () {
        for (final (query, language, id) in [
          ('nasi goreng', 'id', 'c028'),
          ('bún chả', 'vi', 'c003'),
          ('bánh mì thịt', 'vi', 'c001'),
        ]) {
          expect(
            searchFoods(all, query, language).foods.first.id,
            id,
            reason: query,
          );
        }
      });

      test('"cơm", "nasi" and "rice" find no dish for what it lacks', () {
        for (final (query, language) in [
          ('cơm', 'vi'),
          ('nasi', 'id'),
          ('rice', 'en'),
        ]) {
          final found = searchFoods(all, query, language).foods;
          // Rendang: "without rice" in every language.
          expect(found.map((f) => f.id), isNot(contains('c032')));
        }
      });
    });
  });

  test('the best 50 are returned, and it says when there are more', () {
    final foods = [for (var i = 100; i < 151; i++) food('u$i', 'Rice $i')];
    final capped = searchFoods(foods, 'rice', 'en');
    expect(capped.foods, hasLength(kMaxResults));
    expect(capped.more, isTrue);
    expect(searchFoods(foods.sublist(1), 'rice', 'en').more, isFalse);
  });

  test(
    'the shown name is the UI language, else English, else the only one',
    () {
      final both = food('u1', 'Rice', vi: 'Cơm').row;
      expect(foodName(both, 'vi'), (name: 'Cơm', language: 'vi'));
      expect(foodName(both, 'id'), (name: 'Rice', language: 'en'));
      const only = FoodRow(
        id: 't1',
        names: {'pt': 'Arroz'},
        kcal: NutrientRange.zero,
        protein: NutrientRange.zero,
        fat: NutrientRange.zero,
        carbs: NutrientRange.zero,
      );
      expect(foodName(only, 'vi'), (name: 'Arroz', language: 'pt'));
    },
  );
}
