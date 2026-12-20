import 'package:intl/intl.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/l10n/app_localizations.dart';

/// The one place that turns a range into text ("450–600 kcal"): every screen
/// shows estimates through here, never as a single number.
///
/// With [hidden] (the "Hide calorie numbers" setting) every method returns
/// null and the caller renders nothing, so no screen can show a number the
/// user chose not to see.
class RangeFormatter {
  RangeFormatter(this._l, String locale, {this.hidden = false})
    : _numbers = NumberFormat.decimalPattern(locale);

  final AppLocalizations _l;
  final NumberFormat _numbers;
  final bool hidden;

  String? kcal(NutrientRange r) => hidden
      ? null
      : _l.kcalRange(_numbers.format(r.low), _numbers.format(r.high));

  String? grams(NutrientRange r) {
    if (hidden) return null;
    return r.high == 0
        ? _l.gramsZero
        : _l.gramsRange(_numbers.format(r.low), _numbers.format(r.high));
  }

  /// A plain whole number such as a target in kcal; null when hidden.
  String? number(int value) => hidden ? null : _numbers.format(value);
}
