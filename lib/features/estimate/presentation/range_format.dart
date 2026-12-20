import 'package:intl/intl.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/l10n/app_localizations.dart';

/// The one place that turns a range into text ("450–600 kcal"): every screen
/// shows estimates through here, never as a single number.
class RangeFormatter {
  RangeFormatter(this._l, String locale)
    : _numbers = NumberFormat.decimalPattern(locale);

  final AppLocalizations _l;
  final NumberFormat _numbers;

  String kcal(NutrientRange r) =>
      _l.kcalRange(_numbers.format(r.low), _numbers.format(r.high));

  String grams(NutrientRange r) => r.high == 0
      ? _l.gramsZero
      : _l.gramsRange(_numbers.format(r.low), _numbers.format(r.high));
}
