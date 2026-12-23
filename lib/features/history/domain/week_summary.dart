import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/features/meal_log/domain/meal_entry.dart';
import 'package:snapcal/features/pro/domain/free_limits.dart';
import 'package:snapcal/features/summary/domain/daily_summary.dart';

/// Noon, not midnight: some time zones skip 00:00 on a DST day, noon always
/// exists, so adding days never lands on the wrong date.
DateTime _noon(String dateKey) => DateTime(
  int.parse(dateKey.substring(0, 4)),
  int.parse(dateKey.substring(5, 7)),
  int.parse(dateKey.substring(8, 10)),
  12,
);

/// The date key [days] after [dateKey] (negative: before), by calendar days.
String addDaysToKey(String dateKey, int days) {
  final t = _noon(dateKey);
  return localDateKey(DateTime(t.year, t.month, t.day + days, 12));
}

/// The Monday of the week that holds [dateKey].
String weekStartKey(String dateKey) =>
    addDaysToKey(dateKey, 1 - _noon(dateKey).weekday);

/// The `yyyy-MM` months a week touches: one, or two across a month end.
List<String> monthsOfWeek(String weekStart) => {
  monthOfDateKey(weekStart),
  monthOfDateKey(addDaysToKey(weekStart, 6)),
}.toList();

/// One calendar day in a week view.
class DayTotal {
  const DayTotal({
    required this.dateKey,
    required this.mealCount,
    required this.kcal,
    required this.isFuture,
  });

  final String dateKey;
  final int mealCount;

  /// The day's calorie range (the sum of its meals' ranges).
  final NutrientRange kcal;

  /// After today: nothing can be logged there yet, so it is not a day without
  /// meals.
  final bool isFuture;

  bool get hasMeals => mealCount > 0;
}

/// Seven days, Monday first.
class WeekSummary {
  const WeekSummary({required this.weekStart, required this.days});

  final String weekStart;
  final List<DayTotal> days;
}

/// The week starting [weekStart] (a Monday key). Day totals come from
/// [summarise], the one authority for daily sums; entries of other weeks in
/// [entries] are ignored. Dates are the entries' stored local dates, never
/// recomputed from timestamps.
WeekSummary summariseWeek(
  String weekStart,
  Iterable<MealEntry> entries,
  String todayKey,
) {
  final list = entries.toList();
  return WeekSummary(
    weekStart: weekStart,
    days: [
      for (var i = 0; i < 7; i++)
        () {
          final key = addDaysToKey(weekStart, i);
          final day = summarise(list, key);
          return DayTotal(
            dateKey: key,
            mealCount: day.mealCount,
            kcal: day.totals.kcal,
            // Keys are zero-padded, so string order is date order.
            isFuture: key.compareTo(todayKey) > 0,
          );
        }(),
    ],
  );
}
