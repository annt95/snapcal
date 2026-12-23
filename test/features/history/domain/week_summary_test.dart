import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/history/domain/week_summary.dart';
import 'package:snapcal/features/meal_log/domain/meal_entry.dart';

import '../../../helpers/fakes.dart';

MealEntry entryOn(String id, String dateKey) => MealEntry(
  id: id,
  eatenAt: DateTime.utc(2026, 12, 20, 12),
  dateKey: dateKey,
  meal: ScriptedMealEstimator.meal(),
  updatedAt: DateTime.utc(2026, 12, 20, 12),
);

void main() {
  group('week arithmetic on local date keys', () {
    test('a week starts on Monday', () {
      // 2026-12-20 is a Sunday, 2026-12-14 the Monday before it.
      expect(weekStartKey('2026-12-20'), '2026-12-14');
      expect(weekStartKey('2026-12-14'), '2026-12-14');
      expect(weekStartKey('2026-12-17'), '2026-12-14');
      expect(weekStartKey('2026-12-21'), '2026-12-21');
    });

    test('adding days crosses month and year ends', () {
      expect(addDaysToKey('2026-12-30', 3), '2027-01-02');
      expect(addDaysToKey('2027-01-01', -1), '2026-12-31');
      expect(addDaysToKey('2028-02-28', 1), '2028-02-29');
      expect(addDaysToKey('2026-03-01', -1), '2026-02-28');
    });

    test('a week across a month end touches two month files', () {
      expect(monthsOfWeek('2026-12-28'), ['2026-12', '2027-01']);
      expect(monthsOfWeek('2026-12-14'), ['2026-12']);
    });

    test('week start of a date in a new year goes back into the old one', () {
      expect(weekStartKey('2027-01-01'), '2026-12-28');
    });
  });

  test('QA: every day of 2026-2028 steps by one calendar day (DST safe)', () {
    var key = '2026-01-01';
    for (var i = 0; i < 3 * 365 + 1; i++) {
      final next = addDaysToKey(key, 1);
      final a = DateTime.parse('${key}T00:00:00Z');
      final b = DateTime.parse('${next}T00:00:00Z');
      expect(b.difference(a).inDays, 1, reason: key);
      expect(
        DateTime.parse('${weekStartKey(key)}T00:00:00Z').weekday,
        DateTime.monday,
        reason: key,
      );
      key = next;
    }
  });

  group('summariseWeek', () {
    test('seven days, Monday first, empty days have no meals', () {
      final week = summariseWeek('2026-12-14', const [], '2026-12-20');
      expect(week.days.map((d) => d.dateKey), [
        '2026-12-14',
        '2026-12-15',
        '2026-12-16',
        '2026-12-17',
        '2026-12-18',
        '2026-12-19',
        '2026-12-20',
      ]);
      expect(week.days.every((d) => !d.hasMeals), isTrue);
      expect(week.days.every((d) => d.kcal.high == 0), isTrue);
    });

    test('sums the ranges of a day and ignores other weeks', () {
      final week = summariseWeek('2026-12-14', [
        entryOn('a', '2026-12-15'),
        entryOn('b', '2026-12-15'),
        entryOn('c', '2026-12-13'),
        entryOn('d', '2026-12-21'),
      ], '2026-12-20');
      final tue = week.days[1];
      expect(tue.mealCount, 2);
      // The scripted meal is 540-820 kcal, twice.
      expect(tue.kcal.low, 1080);
      expect(tue.kcal.high, 1640);
      expect(week.days.where((d) => d.hasMeals), hasLength(1));
    });

    test('a partial week marks the days after today as future', () {
      final week = summariseWeek('2026-12-14', const [], '2026-12-16');
      expect(week.days.map((d) => d.isFuture), [
        false,
        false,
        false,
        true,
        true,
        true,
        true,
      ]);
    });

    test('a week over a month end reads entries of both months', () {
      final week = summariseWeek('2026-12-28', [
        entryOn('a', '2026-12-31'),
        entryOn('b', '2027-01-01'),
      ], '2027-01-03');
      expect(week.days[3].dateKey, '2026-12-31');
      expect(week.days[3].mealCount, 1);
      expect(week.days[4].dateKey, '2027-01-01');
      expect(week.days[4].mealCount, 1);
    });

    test('uses the stored local date, not the UTC time of the entry', () {
      // Eaten at 23:30 local on the 15th, which is already the 16th in UTC.
      final late = MealEntry(
        id: 'late',
        eatenAt: DateTime.utc(2026, 12, 16, 1),
        dateKey: '2026-12-15',
        meal: ScriptedMealEstimator.meal(),
        updatedAt: DateTime.utc(2026, 12, 16, 1),
      );
      final week = summariseWeek('2026-12-14', [late], '2026-12-20');
      expect(week.days[1].mealCount, 1);
      expect(week.days[2].mealCount, 0);
    });
  });
}
