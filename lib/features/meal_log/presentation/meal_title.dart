import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/meal_log/domain/meal_entry.dart';
import 'package:snapcal/l10n/app_localizations.dart';

/// Names of the first two items, then "+N more". Shared by every list of
/// saved meals (Home, History).
String mealTitle(AppLocalizations l, MealEntry entry) {
  final items = entry.meal.items;
  final names = items.take(2).map((i) => i.name).join(', ');
  return items.length > 2
      ? '$names ${l.logMoreItems(items.length - 2)}'
      : names;
}

/// The chip over a meal's numbers: typed values are not called an AI estimate.
String sourceLabel(AppLocalizations l, MealEstimate meal) =>
    meal.isManual ? l.manualLabel : l.estimateLabel;
