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
