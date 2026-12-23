import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snapcal/features/history/domain/week_summary.dart';
import 'package:snapcal/features/meal_log/domain/meal_entry.dart';
import 'package:snapcal/features/meal_log/presentation/meal_log_controller.dart';

/// One month file, read once and reused while History is browsed back and
/// forth: moving between weeks never reads or decodes a month twice. Any write
/// through the log controller (it replaces today's state) invalidates it, so an
/// edit or delete shows up on the next read. A provider that is not watched
/// does no work, so months nobody looks at cost nothing. A failed read is not
/// kept: it is dropped once nothing shows it, so the next visit reads again.
final historyMonthProvider = FutureProvider.autoDispose
    .family<List<MealEntry>, String>((ref, month) async {
      ref.watch(mealLogTodayProvider);
      final cache = ref.keepAlive();
      try {
        return await ref.watch(mealLogStoreProvider).month(month);
      } on Object {
        cache.close();
        rethrow;
      }
    });

typedef HistoryWeekKey = ({String weekStart, String todayKey});

/// The week at [HistoryWeekKey.weekStart], built from the cached month files
/// it touches (one, or two across a month end).
final historyWeekProvider = Provider.autoDispose
    .family<AsyncValue<WeekSummary>, HistoryWeekKey>((ref, key) {
      final entries = <MealEntry>[];
      for (final month in monthsOfWeek(key.weekStart)) {
        final loaded = ref.watch(historyMonthProvider(month));
        if (loaded.hasError && !loaded.hasValue) {
          return AsyncValue.error(
            loaded.error!,
            loaded.stackTrace ?? StackTrace.empty,
          );
        }
        final value = loaded.valueOrNull;
        if (value == null) return const AsyncValue.loading();
        entries.addAll(value);
      }
      return AsyncValue.data(
        summariseWeek(key.weekStart, entries, key.todayKey),
      );
    });
