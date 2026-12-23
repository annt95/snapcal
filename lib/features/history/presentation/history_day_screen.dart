import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/features/estimate/presentation/range_format.dart';
import 'package:snapcal/features/history/presentation/history_providers.dart';
import 'package:snapcal/features/history/presentation/history_screen.dart';
import 'package:snapcal/features/meal_log/domain/meal_entry.dart';
import 'package:snapcal/features/meal_log/presentation/meal_title.dart';
import 'package:snapcal/features/summary/domain/daily_summary.dart';
import 'package:snapcal/l10n/app_localizations.dart';

/// The meals of one past (or current) day. A meal opens in the same screen
/// Home uses, so it can be edited or deleted there.
class HistoryDayScreen extends ConsumerWidget {
  const HistoryDayScreen({super.key, required this.dateKey});

  final String dateKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final fmt = RangeFormatter(
      l,
      locale,
      hidden: ref.watch(hideNumbersProvider),
    );
    final month = ref.watch(historyMonthProvider(monthOfDateKey(dateKey)));
    final all = month.valueOrNull;
    final entries = [
      if (all != null)
        for (final e in all)
          if (e.dateKey == dateKey) e,
    ];
    final total = fmt.kcal(summarise(entries, dateKey).totals.kcal);
    return Scaffold(
      appBar: AppBar(
        title: Text(DateFormat.yMMMEd(locale).format(dateOfKey(dateKey))),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (all == null && month.hasError)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(l.logLoadFailed, style: theme.textTheme.bodyLarge),
              ),
            )
          else if (all != null) ...[
            Row(
              children: [
                Chip(label: Text(l.estimateLabel)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    [l.summaryMeals(entries.length), ?total].join(' · '),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final entry in entries)
              Card(
                child: ListTile(
                  title: Text(mealTitle(l, entry), maxLines: 2),
                  subtitle: switch (fmt.kcal(entry.meal.totals.kcal)) {
                    final kcal? => Text(kcal),
                    null => null,
                  },
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () =>
                      context.push('/meal/entry/${entry.id}?d=$dateKey'),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
