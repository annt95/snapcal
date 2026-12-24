/// Turns the recipes of the calculated dishes into `dishes.tsv` (approved
/// dishes only) and the review sheet. Pure functions of the three committed
/// TSV files, so CI can rebuild both and compare.
library;

import 'dart:convert';

import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/features/food_search/domain/food_meal.dart';
import 'package:snapcal/features/food_search/domain/food_row.dart';
import 'package:snapcal/features/food_search/domain/food_source.dart';

import 'usda_source.dart';

/// A dish whose highest energy is more than this many times its lowest is too
/// vague to help anyone.
const double kMaxDishKcalRatio = 2.5;

/// Believable energy of a cooked dish per 100 g.
const double kMinDishKcalPer100 = 20;
const double kMaxDishKcalPer100 = 600;

const String kPending = 'pending';

/// A note starting with this puts the dish on the sheet's "least sure" list.
const String kUnsureMark = 'CHƯA CHẮC';

/// Tap water. Alone it may have a negative amount: water that cooks off takes
/// weight out of a serving and nothing else.
const String kWaterId = 'u94000100';

/// Values per 100 g of one row of the USDA ("u" + food code) or SR Legacy
/// ("s" + NDB number) tables.
class Ingredient {
  const Ingredient({
    required this.id,
    required this.name,
    required this.kcal,
    required this.protein,
    required this.fat,
    required this.carbs,
  });

  final String id;
  final String name;
  final double kcal;
  final double protein;
  final double fat;
  final double carbs;
}

typedef Dish = ({String id, Map<String, String> names, String approval});

typedef RecipeLine = ({
  String dish,
  String ingredient,
  double low,
  double high,
  String note,
});

final _markup = RegExp(r'[<\[`]');

/// Text that goes on the review sheet must not hide anything from the reviewer
/// or turn into a link or markup there.
void _checkText(String text, String where) {
  if (invisibleCharacters.hasMatch(text) || _markup.hasMatch(text)) {
    throw BuildException('$where: unsafe text "${text.trim()}"');
  }
}

/// The lines of a tool TSV file without comments, each split into [columns].
List<List<String>> _table(String file, String text, int columns) {
  final rows = <List<String>>[];
  for (final line in const LineSplitter().convert(text)) {
    if (line.isEmpty || line.startsWith('#')) continue;
    final c = line.split('\t');
    if (c.length != columns || c.any((v) => v.isEmpty || v.trim() != v)) {
      throw BuildException('$file: bad line "$line"');
    }
    rows.add(c);
  }
  return rows;
}

double _amount(String text, String where, {bool negative = false}) {
  final value = double.tryParse(text);
  if (value == null || !value.isFinite || (value < 0 && !negative)) {
    throw BuildException('$where: bad number "$text"');
  }
  return value;
}

final _dishId = RegExp('^${kDishSource.prefix}\\d{3}\$');
final _ingredientId = RegExp(r'^[us]\d+$');

List<Dish> parseDishes(String text) {
  final dishes = <String, Dish>{};
  for (final c in _table('dishes.tsv', text, 7)) {
    final id = c[0];
    if (!_dishId.hasMatch(id)) throw BuildException('bad dish id "$id"');
    final names = {
      for (var i = 0; i < kFoodLanguages.length; i++)
        kFoodLanguages[i]: c[i + 1],
    };
    for (final name in names.values) {
      checkFoodName(name);
      _checkText(name, id);
    }
    _checkText(c[6], id);
    if (dishes.containsKey(id)) throw BuildException('dish $id twice');
    dishes[id] = (id: id, names: names, approval: c[6]);
  }
  // Ids have the same width, so this is their numeric order.
  return dishes.values.toList()..sort((a, b) => a.id.compareTo(b.id));
}

List<RecipeLine> parseRecipes(String text) {
  final lines = <RecipeLine>[];
  for (final c in _table('recipes.tsv', text, 5)) {
    _checkText(c[4], 'recipe ${c[0]}');
    final water = c[1] == kWaterId;
    lines.add((
      dish: c[0],
      ingredient: c[1],
      low: _amount(c[2], 'recipe ${c[0]}', negative: water),
      high: _amount(c[3], 'recipe ${c[0]}', negative: water),
      note: c[4],
    ));
  }
  return lines;
}

Map<String, Ingredient> parseIngredients(String text) {
  final found = <String, Ingredient>{};
  for (final c in _table('ingredients.tsv', text, 6)) {
    final id = c[0];
    if (!_ingredientId.hasMatch(id)) {
      throw BuildException('bad ingredient id "$id"');
    }
    if (found.containsKey(id)) throw BuildException('ingredient $id twice');
    _checkText(c[1], id);
    final kcal = _amount(c[2], id);
    final macros = [for (final v in c.skip(3)) _amount(v, id)];
    // Water lines may be negative, which is only harmless while it holds
    // nothing.
    if (id == kWaterId && (kcal != 0 || macros.any((m) => m != 0))) {
      throw BuildException('ingredient $id: water with a value');
    }
    if (kcal > 902 || macros.any((m) => m > 100)) {
      throw BuildException('ingredient $id: impossible value');
    }
    found[id] = Ingredient(
      id: id,
      name: c[1],
      kcal: kcal,
      protein: macros[0],
      fat: macros[1],
      carbs: macros[2],
    );
  }
  return found;
}

/// The snapshot file of exactly these ingredients.
String formatIngredients(Iterable<Ingredient> ingredients) {
  final sorted = ingredients.toList()..sort((a, b) => a.id.compareTo(b.id));
  return [
    '# Generated by tool/foods/build.dart from USDA FNDDS 2024-10-31 ("u" + food',
    '# code) and USDA SR Legacy 2018-04 ("s" + NDB number). Do not edit.',
    '# id\tname\tkcal\tprotein_g\tfat_g\tcarbs_g (per 100 g)',
    for (final i in sorted)
      [i.id, i.name, i.kcal, i.protein, i.fat, i.carbs].join('\t'),
    '',
  ].join('\n');
}

/// FNV-1a, 32 bit, over everything a reviewer approved: names, recipe lines, the
/// values of their ingredients and the row computed from them, so that a change
/// to the calculation cancels an approval too.
String dishHash(
  Dish dish,
  List<RecipeLine> lines,
  Map<String, Ingredient> ingredients,
  FoodRow row,
) {
  final text = [
    [dish.id, for (final l in kFoodLanguages) dish.names[l]].join('\t'),
    for (final line in lines)
      if (ingredients[line.ingredient] case final i?)
        [
          i.id,
          line.low,
          line.high,
          line.note,
          i.kcal,
          i.protein,
          i.fat,
          i.carbs,
        ].join('\t'),
    formatFoodRow(row),
  ].join('\n');
  var hash = 0x811c9dc5;
  for (final byte in utf8.encode(text)) {
    hash = ((hash ^ byte) * 0x01000193) & 0xffffffff;
  }
  return hash.toRadixString(16).padLeft(8, '0');
}

final _approval = RegExp(r'^(\S.*?) (\d{4}-\d{2}-\d{2}) ([0-9a-f]{8})$');

/// Which dishes may ship: the only place that decides it. A dish is approved
/// when its approval carries the hash of what it is now, so an edit after the
/// review takes it out again. A malformed approval stops the build rather than
/// being read either way.
bool isApproved(String approval, String hash) {
  if (approval == kPending) return false;
  final match = _approval.firstMatch(approval);
  if (match == null) throw BuildException('bad approval "$approval"');
  return match[3] == hash;
}

/// One dish with its row as the app would read it.
typedef _Compiled = ({
  Dish dish,
  List<RecipeLine> lines,
  FoodRow row,
  String hash,
  bool approved,
});

FoodRow _row(
  Dish dish,
  List<RecipeLine> lines,
  Map<String, Ingredient> ingredients,
) {
  Never fail(String why) => throw BuildException('dish ${dish.id}: $why');
  var weight = 0.0;
  var low = (kcal: 0.0, protein: 0.0, fat: 0.0, carbs: 0.0);
  var high = low;
  ({double kcal, double protein, double fat, double carbs}) add(
    ({double kcal, double protein, double fat, double carbs}) sum,
    Ingredient i,
    double grams,
  ) => (
    kcal: sum.kcal + i.kcal * grams / 100,
    protein: sum.protein + i.protein * grams / 100,
    fat: sum.fat + i.fat * grams / 100,
    carbs: sum.carbs + i.carbs * grams / 100,
  );
  final seen = <String>{};
  for (final line in lines) {
    final ingredient = ingredients[line.ingredient];
    if (ingredient == null) fail('unknown ingredient ${line.ingredient}');
    if (!seen.add(line.ingredient)) fail('${line.ingredient} twice');
    // A negative water line is negative at both ends.
    if (line.low > line.high ||
        line.high == 0 ||
        (line.low < 0 && line.high > 0)) {
      fail('bad amount of ${line.ingredient}');
    }
    weight += (line.low + line.high) / 2;
    low = add(low, ingredient, line.low);
    high = add(high, ingredient, line.high);
  }
  if (lines.isEmpty) fail('no recipe');
  if (weight < 1) fail('no weight left');
  if (high.kcal > low.kcal * kMaxDishKcalRatio) {
    fail('energy range too wide (${low.kcal.round()}-${high.kcal.round()})');
  }
  // The serving weight becomes the "typical amount"; values are per 100 g.
  final grams = weight.roundToDouble();
  NutrientRange per100(double a, double b) =>
      NutrientRange(a * 100 / grams, b * 100 / grams);
  final kcal = per100(low.kcal, high.kcal);
  if (kcal.low < kMinDishKcalPer100 || kcal.high > kMaxDishKcalPer100) {
    fail('${kcal.low.round()}-${kcal.high.round()} kcal per 100 g');
  }
  // Through the file format, so the sheet shows what the app will read.
  final row = parseFoodRow(
    formatFoodRow(
      FoodRow(
        id: dish.id,
        names: dish.names,
        kcal: kcal,
        protein: per100(low.protein, high.protein),
        fat: per100(low.fat, high.fat),
        carbs: per100(low.carbs, high.carbs),
        portions: [(unit: FoodUnit.typ, grams: grams)],
      ),
    ),
  );
  if (grams > maxGramsFor(row)) fail('a serving is too large to save');
  return row;
}

/// The asset, the review sheet and the ingredient snapshot (only the rows the
/// recipes use), from the text of the three TSV files.
({String asset, String sheet, String ingredients}) compileDishes({
  required String dishes,
  required String recipes,
  required String ingredients,
}) {
  final values = parseIngredients(ingredients);
  final lines = parseRecipes(recipes);
  final list = parseDishes(dishes);
  final known = {for (final d in list) d.id};
  for (final line in lines) {
    if (!known.contains(line.dish)) {
      throw BuildException('recipe for unknown dish ${line.dish}');
    }
  }

  final compiled = <_Compiled>[];
  for (final dish in list) {
    final own = [
      for (final line in lines)
        if (line.dish == dish.id) line,
    ];
    final row = _row(dish, own, values);
    final hash = dishHash(dish, own, values, row);
    compiled.add((
      dish: dish,
      lines: own,
      row: row,
      hash: hash,
      approved: isApproved(dish.approval, hash),
    ));
  }

  final shipped = [
    for (final c in compiled)
      if (c.approved) formatFoodRow(c.row),
  ];
  final used = {for (final line in lines) line.ingredient};
  return (
    asset: [
      '#source SnapCal calculated dishes',
      '#version 1',
      '#license Recipes by SnapCal; ingredient values from USDA (CC0 1.0)',
      '#url docs/foods/dish-review.md',
      '#rows ${shipped.length}',
      ...shipped,
      '',
    ].join('\n'),
    sheet: _sheet(compiled, values),
    ingredients: formatIngredients([for (final id in used) values[id]!]),
  );
}

/// Grouped the way the app writes numbers in Vietnamese.
String _number(double value) => value.round().toString().replaceAllMapped(
  RegExp(r'\B(?=(\d{3})+$)'),
  (_) => '.',
);

String _range(NutrientRange r, String unit) =>
    r.high == 0 ? '0 $unit' : '${_number(r.low)}–${_number(r.high)} $unit';

String _plain(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toString();

const int _groupSize = 10;

/// The review sheet: Vietnamese, one short line per fact and no tables, to be
/// read on a phone.
String _sheet(List<_Compiled> dishes, Map<String, Ingredient> ingredients) {
  final approved = dishes.where((c) => c.approved).length;
  final unsure = [
    for (final c in dishes)
      if (c.lines.any((l) => l.note.startsWith(kUnsureMark))) c,
  ];
  String title(_Compiled c) {
    final names = c.dish.names;
    // Indonesian dishes are known by their Indonesian name.
    final local = int.parse(c.dish.id.substring(1)) <= 27 ? 'vi' : 'id';
    return [
      '${c.dish.id} ${names[local]}',
      if (local == 'id') names['vi']!,
      names['en']!,
    ].join(' / ');
  }

  final out = <String>[
    '# Phiếu duyệt 50 món Việt Nam và Indonesia',
    '',
    '<!-- File này do tool/foods/build.dart tạo ra. Đừng sửa tay. -->',
    '',
    'Đã duyệt: $approved / ${dishes.length} món.',
    '',
    '**Đây là số ước tính, được tính từ công thức thông thường.**',
    'Không phải số đo trong phòng thí nghiệm.',
    'Lượng nguyên liệu là do chúng tôi tự đánh giá cho một suất người lớn.',
    'Giá trị dinh dưỡng lấy từ bảng của Bộ Nông nghiệp Mỹ (USDA), nên tên',
    'nguyên liệu bằng tiếng Anh; phần trong ngoặc giải thích bằng tiếng Việt.',
    '',
    '**Món chưa được duyệt thì không có trong app.**',
    'Sửa công thức sau khi duyệt thì món đó phải duyệt lại.',
    '',
    '## Cách đọc',
    '',
    '- Khối lượng là khối lượng lúc ăn (đã nấu chín).',
    '- Ngoại lệ, tính khi còn sống hoặc khô: nếp, bột gạo, bột mì, bột năng,',
    '  bột bắp, bánh tráng khô và vỏ hoành thánh. Nước chúng hút vào, nếu có,',
    '  ghi ở dòng nước.',
    '- Số âm ở dòng nước là nước bay hơi khi nấu: chỉ làm suất nhẹ đi.',
    '- Tên món ghi "chưa gồm cơm" (hoặc bánh mì, bún, cơm nén) thì những thứ',
    '  đó không được tính.',
    '- Nước dùng: số thấp là uống một nửa, số cao là uống hết.',
    '- Nước chấm: từ chấm rất ít đến hết chén.',
    '- Các khoảng kcal, đạm, béo, bột đường giống hệt trên app.',
    '  App không bao giờ hiện khoảng hẹp hơn ±20%.',
    '',
    '## Xin bạn kiểm tra mỗi món',
    '',
    '1. Suất này có đúng cỡ người ta thường ăn không?',
    '2. Có thiếu nguyên liệu nào không?',
    '3. Lượng dầu mỡ và đường có hợp lý không?',
    '',
    'Bạn chỉ cần trả lời ngắn trong tin nhắn.',
    'Ví dụ: "c001-c010 ok; c004 thêm dầu".',
    '',
    '"Mã duyệt" dưới mỗi món bạn không cần gửi lại. Nó chỉ dùng để: nếu món',
    'bị sửa sau khi bạn đồng ý, lần duyệt đó tự mất hiệu lực.',
    '',
    '## Các món tôi ít chắc nhất',
    '',
    for (final c in unsure) '- ${title(c)}',
  ];
  for (var i = 0; i < dishes.length; i++) {
    if (i % _groupSize == 0) {
      final end = i + _groupSize > dishes.length
          ? dishes.length
          : i + _groupSize;
      out.addAll([
        '',
        '## Nhóm ${i ~/ _groupSize + 1}: '
            '${dishes[i].dish.id} đến ${dishes[end - 1].dish.id}',
      ]);
    }
    final c = dishes[i];
    final grams = c.row.portions.single.grams;
    final meal = foodMeal(c.row, grams, name: c.dish.names['vi']!).totals;
    out.addAll([
      '',
      '### ${title(c)}',
      '',
      'Tên trong app:',
      '',
      for (final language in kFoodLanguages.skip(1))
        '- $language: ${c.dish.names[language]}',
      '',
      if (c.approved)
        'Trạng thái: ĐÃ DUYỆT (${c.dish.approval})'
      else if (c.dish.approval == kPending)
        'Trạng thái: chờ duyệt'
      else
        'Trạng thái: công thức đã đổi sau khi duyệt, chờ duyệt lại',
      '',
      '- Một suất: ${_number(grams)} g',
      '- Năng lượng: **${_range(meal.kcal, 'kcal')}**',
      '- Đạm: ${_range(meal.protein, 'g')}',
      '- Bột đường: ${_range(meal.carbs, 'g')}',
      '- Chất béo: ${_range(meal.fat, 'g')}',
      '',
      'Nguyên liệu:',
      '',
      for (final line in c.lines)
        '- ${ingredients[line.ingredient]!.name}: '
            '${line.high < 0 ? 'trừ ${_plain(-line.high)}–${_plain(-line.low)}' : '${_plain(line.low)}–${_plain(line.high)}'} '
            'g (${line.note})',
      '',
      'Mã duyệt: `${c.hash}`',
    ]);
  }
  return '${out.join('\n')}\n';
}
