import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/meal_log/data/meal_log_store.dart';
import 'package:snapcal/features/meal_log/domain/meal_entry.dart';
import 'package:snapcal/features/pro/domain/free_limits.dart';

/// Overridden in `main` after `getApplicationSupportDirectory()`.
final mealLogStoreProvider = Provider<MealLogStore>(
  (ref) => throw UnimplementedError('override in main'),
);

/// The device clock; tests replace it to cross midnight and month ends.
final mealLogClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// Today's meals, oldest first. Today is the device-local calendar day; the
/// list is read once and then follows this controller's own writes.
class MealLogController extends AsyncNotifier<List<MealEntry>> {
  @override
  Future<List<MealEntry>> build() => _readToday();

  Future<List<MealEntry>> _readToday() async {
    final today = localDateKey(ref.read(mealLogClockProvider)());
    final month = await ref
        .read(mealLogStoreProvider)
        .month(monthOfDateKey(today));
    return [
      for (final e in month)
        if (e.dateKey == today) e,
    ];
  }

  /// Saves [meal] as a new entry eaten now. Throws [MealLogWriteException]
  /// when it cannot be written; the log is then unchanged.
  Future<MealEntry> save(MealEstimate meal) async {
    final now = ref.read(mealLogClockProvider)();
    final entry = MealEntry(
      id: newMealId(now),
      eatenAt: now.toUtc(),
      dateKey: localDateKey(now),
      meal: meal,
      updatedAt: now.toUtc(),
    );
    await ref.read(mealLogStoreProvider).upsert(entry);
    state = AsyncData(await _readToday());
    return entry;
  }

  /// Replaces an entry's meal (same id, same day). Not `update`: that name
  /// belongs to AsyncNotifier.
  Future<void> saveChanges(MealEntry entry) async {
    final now = ref.read(mealLogClockProvider)();
    await ref
        .read(mealLogStoreProvider)
        .upsert(entry.copyWith(updatedAt: now.toUtc()));
    state = AsyncData(await _readToday());
  }

  /// Deletes one of today's entries; an unknown id changes nothing.
  Future<void> delete(String id) async {
    final entries = await future;
    for (final e in entries) {
      if (e.id != id) continue;
      await ref
          .read(mealLogStoreProvider)
          .delete(id, monthOfDateKey(e.dateKey));
      state = AsyncData(await _readToday());
      return;
    }
  }
}

final mealLogTodayProvider =
    AsyncNotifierProvider<MealLogController, List<MealEntry>>(
      MealLogController.new,
    );
