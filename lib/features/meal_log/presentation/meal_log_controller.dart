import 'dart:async';

import 'package:flutter/widgets.dart';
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
  /// The day [state] was read for.
  String? _day;
  Timer? _midnight;
  AppLifecycleListener? _lifecycle;

  @override
  Future<List<MealEntry>> build() {
    // The day on screen follows the device date: when the app comes back to
    // the front, and when midnight passes while it is open.
    try {
      _lifecycle = AppLifecycleListener(
        onStateChange: (s) {
          if (s == AppLifecycleState.resumed) unawaited(_followDate());
        },
      );
    } on FlutterError {
      // Plain unit tests have no WidgetsBinding to observe.
    }
    ref.onDispose(() {
      _lifecycle?.dispose();
      _midnight?.cancel();
    });
    return _readToday();
  }

  /// Re-reads the list when the local date is no longer the one loaded.
  Future<void> _followDate() async {
    final now = ref.read(mealLogClockProvider)();
    if (localDateKey(now) == _day) {
      // The timer fired early (clock change, DST): the day is the same, so
      // wait for the next midnight.
      _armMidnight(now);
      return;
    }
    try {
      state = AsyncData(await _readToday());
    } catch (_) {
      // Keep what is shown. `_day` is still the old day, so the next resume
      // tries again.
    }
  }

  void _armMidnight(DateTime now) {
    _midnight?.cancel();
    final next = DateTime(now.year, now.month, now.day + 1);
    // A second past midnight, so the clock has certainly crossed it.
    _midnight = Timer(next.difference(now) + const Duration(seconds: 1), () {
      unawaited(_followDate());
    });
  }

  Future<List<MealEntry>> _readToday() async {
    final now = ref.read(mealLogClockProvider)();
    final today = localDateKey(now);
    _armMidnight(now);
    final month = await ref
        .read(mealLogStoreProvider)
        .month(monthOfDateKey(today));
    // Only after the read worked: a failed read must not mark the new day as
    // loaded, or the next resume would think there is nothing to do.
    _day = today;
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
  /// belongs to AsyncNotifier. Acts on the entry's own month, not today's
  /// list, so a screen left open across midnight still works. Returns false
  /// when the entry is no longer in the log; nothing is written then.
  Future<bool> saveChanges(MealEntry entry) async {
    final store = ref.read(mealLogStoreProvider);
    if (!await _exists(entry)) return false;
    final now = ref.read(mealLogClockProvider)();
    await store.upsert(entry.copyWith(updatedAt: now.toUtc()));
    state = AsyncData(await _readToday());
    return true;
  }

  /// Deletes [entry] from its own day's month, whichever day that is. Returns
  /// false when it is no longer in the log.
  Future<bool> delete(MealEntry entry) async {
    if (!await _exists(entry)) return false;
    await ref
        .read(mealLogStoreProvider)
        .delete(entry.id, monthOfDateKey(entry.dateKey));
    state = AsyncData(await _readToday());
    return true;
  }

  Future<bool> _exists(MealEntry entry) async {
    final month = await ref
        .read(mealLogStoreProvider)
        .month(monthOfDateKey(entry.dateKey));
    return month.any((e) => e.id == entry.id);
  }
}

final mealLogTodayProvider =
    AsyncNotifierProvider<MealLogController, List<MealEntry>>(
      MealLogController.new,
    );

/// One saved entry of any day, read from its own month file. Today's list
/// only holds today; History opens older meals through this.
final mealEntryProvider = FutureProvider.autoDispose
    .family<MealEntry?, ({String id, String dateKey})>((ref, key) async {
      final month = await ref
          .read(mealLogStoreProvider)
          .month(monthOfDateKey(key.dateKey));
      return month
          .where((e) => e.id == key.id && e.dateKey == key.dateKey)
          .firstOrNull;
    });
