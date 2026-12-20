import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/domain/portion.dart';
import 'package:snapcal/features/meal_log/domain/meal_entry.dart';
import 'package:snapcal/features/meal_log/domain/meal_log_file.dart';

import '../../../helpers/fakes.dart';

MealEntry entry(String id, {String dateKey = '2026-12-20', DateTime? at}) {
  final t = at ?? DateTime.utc(2026, 12, 20, 12);
  return MealEntry(
    id: id,
    eatenAt: t,
    dateKey: dateKey,
    meal: ScriptedMealEstimator.meal(),
    updatedAt: t,
  );
}

List<MealEntry> ok(MealLogDecode d) => (d as MealLogOk).entries;

void main() {
  test('an entry holds no photo or image bytes', () {
    final json = entry('a').toJson();
    expect(json.keys.toSet(), {
      'id',
      'eatenAt',
      'dateKey',
      'meal',
      'updatedAt',
    });
    final text = jsonEncode(json).toLowerCase();
    for (final word in ['photo', 'image', 'bytes', 'base64', 'thumbnail']) {
      expect(text, isNot(contains(word)));
    }
  });

  test('encode then decode keeps every entry', () {
    final a = entry('a');
    final b = entry('b', at: DateTime.utc(2026, 12, 20, 18));
    final decoded = ok(decodeMonth(encodeMonth([a, b])));
    expect([for (final e in decoded) e.toJson()], [a.toJson(), b.toJson()]);
  });

  test('a user-edited meal round-trips unchanged', () {
    final base = ScriptedMealEstimator.meal();
    final scaled = scaleItem(base.items.first, 1.25);
    final meal = renameItem(
      removeItem(
        MealEstimate(
          items: [scaled, ...base.items.skip(1)],
          confidence: EstimateConfidence.low,
        ),
        base.items.length - 1,
      ),
      0,
      'My pho',
    );
    final e = entry('a').copyWith(meal: meal);
    final back = ok(decodeMonth(encodeMonth([e]))).single;
    expect(back.meal.toJson(), meal.toJson());
    expect(back.meal.totals.kcal, meal.totals.kcal);
    expect(back.meal.items.first.portion, 1.25);
  });

  test('the file is {"v":1,"meals":[...]}', () {
    final json = jsonDecode(encodeMonth([entry('a')])) as Map<String, dynamic>;
    expect(json['v'], kMealLogSchemaVersion);
    expect(json['meals'], hasLength(1));
  });

  test('v:2 is newerVersion', () {
    expect(
      decodeMonth('{"v":2,"meals":[{"anything":1}]}'),
      isA<MealLogNewerVersion>(),
    );
  });

  for (final raw in [
    '',
    'not json',
    '{"v":1,"meals":[',
    '[]',
    '"x"',
    '{}',
    '{"v":"1","meals":[]}',
    '{"v":0,"meals":[]}',
    '{"v":1}',
    '{"v":1,"meals":{}}',
  ]) {
    test('garbage ${jsonEncode(raw)} is corrupt', () {
      expect(decodeMonth(raw), isA<MealLogCorrupt>());
    });
  }

  test('one bad entry is dropped, the others are kept', () {
    final good = entry('good').toJson();
    final noMeal = entry('nomeal').toJson()..remove('meal');
    final badDate = entry('baddate').toJson()..['dateKey'] = '2026-02-30';
    final badId = entry('x').toJson()..['id'] = '../evil';
    final badKcal = entry('badkcal').toJson();
    ((badKcal['meal'] as Map)['items'] as List).first['kcal'] = [-5, 10];
    final raw = jsonEncode({
      'v': 1,
      'meals': [noMeal, good, 'str', 7, badDate, badId, badKcal],
    });
    expect([for (final e in ok(decodeMonth(raw))) e.id], ['good']);
  });

  test('unknown fields are ignored and repeated ids keep the first', () {
    final a = entry('a').toJson()..['future'] = {'x': 1};
    final dup = entry('a', at: DateTime.utc(2026, 12, 21)).toJson();
    final raw = jsonEncode({
      'v': 1,
      'extra': true,
      'meals': [a, dup],
    });
    final entries = ok(decodeMonth(raw));
    expect(entries, hasLength(1));
    expect(entries.single.eatenAt, DateTime.utc(2026, 12, 20, 12));
  });

  test('monthOfDateKey and newMealId', () {
    expect(monthOfDateKey('2026-12-31'), '2026-12');
    final id = newMealId(DateTime.utc(2026, 12, 20));
    expect(RegExp(r'^[a-z0-9]+-[a-z0-9]+$').hasMatch(id), isTrue);
    expect(newMealId(DateTime.utc(2026, 12, 20)), isNot(id));
  });
}
