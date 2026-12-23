import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/estimate/domain/estimate_bounds.dart';
import 'package:snapcal/features/estimate/domain/manual_entry.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/features/estimate/domain/portion.dart';
import 'package:snapcal/features/meal_log/domain/meal_entry.dart';
import 'package:snapcal/features/meal_log/domain/meal_log_file.dart';

ManualAmount _parse(String a, [String b = '', bool macro = false]) =>
    parseManualAmount(
      a,
      b,
      max: macro ? kMaxMacroGramsPerItem : kMaxKcalPerItem,
      step: macro ? kMacroRoundStep : kKcalRoundStep,
    );

void main() {
  test('every whole value stays in bounds and at least +-20% wide', () {
    for (final macro in [false, true]) {
      final max = macro ? kMaxMacroGramsPerItem : kMaxKcalPerItem;
      for (var v = 0; v <= max; v++) {
        final r = _parse('$v', '', macro).range!;
        expect(r.low <= r.high && r.high <= max, isTrue, reason: '$v $r');
        expect(r.low <= v && v <= r.high, isTrue, reason: '$v $r');
        expect((r.high - r.low) / 2, greaterThanOrEqualTo(0.2 * r.mid - 1e-9));
      }
    }
  });

  test('refused input', () {
    for (final s in [
      '\u0665\u0660', // Arabic-Indic digits
      '\uFF15\uFF10', // full-width digits
      '1.234',
      '+5',
      'NaN',
      'Infinity',
      '1,2,3',
      ',5',
    ]) {
      expect(_parse(s).error, ManualAmountError.notNumber, reason: s);
    }
    for (final s in ['5000.01', '9' * 400]) {
      expect(_parse(s).error, ManualAmountError.outOfRange);
    }
  });

  test('maximum values survive save, reload and portion edits', () {
    final meal = manualMeal(
      name: 'Big',
      kcal: _parse('5000').range!,
      protein: _parse('500', '', true).range,
      carbs: _parse('0', '500', true).range,
      fat: _parse('499,99', '', true).range,
    );
    for (final size in PortionSize.values) {
      final edited = meal.withItems([
        scaleItem(meal.items.single, size.factor),
      ]);
      final entry = MealEntry(
        id: 'a',
        eatenAt: DateTime.utc(2026, 12, 23),
        dateKey: '2026-12-23',
        meal: edited,
        updatedAt: DateTime.utc(2026, 12, 23),
      );
      final back = decodeMonth(encodeMonth([entry])) as MealLogOk;
      expect(back.entries.single.meal.source, MealSource.manual);
      expect(back.entries.single.meal.totals.kcal, edited.totals.kcal);
      expect(edited.items.single.grams, NutrientRange.zero);
    }
  });
}
