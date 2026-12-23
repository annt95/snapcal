import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/features/food_search/domain/food_row.dart';
import 'package:snapcal/features/food_search/domain/food_search.dart';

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
