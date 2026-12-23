import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/features/estimate/presentation/range_format.dart';
import 'package:snapcal/features/history/domain/week_summary.dart';
import 'package:snapcal/features/history/presentation/history_providers.dart';
import 'package:snapcal/features/history/presentation/week_bar_chart.dart';
import 'package:snapcal/features/meal_log/presentation/meal_log_controller.dart';
import 'package:snapcal/features/pro/domain/free_limits.dart';
import 'package:snapcal/l10n/app_localizations.dart';

/// The date key as a local date at noon (see [addDaysToKey] for why noon).
DateTime dateOfKey(String key) => DateTime(
  int.parse(key.substring(0, 4)),
  int.parse(key.substring(5, 7)),
  int.parse(key.substring(8, 10)),
  12,
);

/// One week of estimates: a bar chart and the days under it, with arrows to
/// move between weeks. Neutral on purpose: no target line, no colour that
/// depends on a value, no streaks, no verdict on a day.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  String? _weekStart;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final todayKey = localDateKey(ref.watch(mealLogClockProvider)());
    final thisWeek = weekStartKey(todayKey);
    final weekStart = _weekStart ?? thisWeek;
    final week = ref.watch(
      historyWeekProvider((weekStart: weekStart, todayKey: todayKey)),
    );
    final dayFormat = DateFormat.MMMd(locale);
    final range =
        '${dayFormat.format(dateOfKey(weekStart))} – '
        '${dayFormat.format(dateOfKey(addDaysToKey(weekStart, 6)))}';
    return Scaffold(
      appBar: AppBar(title: Text(l.historyTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              IconButton(
                tooltip: l.historyPrevWeek,
                icon: const Icon(Icons.chevron_left),
                onPressed: () =>
                    setState(() => _weekStart = addDaysToKey(weekStart, -7)),
              ),
              Expanded(
                child: Text(
                  range,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: l.historyNextWeek,
                icon: const Icon(Icons.chevron_right),
                onPressed: weekStart.compareTo(thisWeek) >= 0
                    ? null
                    : () => setState(
                        () => _weekStart = addDaysToKey(weekStart, 7),
                      ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (week.valueOrNull case final summary?)
            _WeekBody(summary: summary)
          else if (week.hasError)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  l.logLoadFailed,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _WeekBody extends ConsumerWidget {
  const _WeekBody({required this.summary});

  final WeekSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final hidden = ref.watch(hideNumbersProvider);
    final fmt = RangeFormatter(l, locale, hidden: hidden);
    final weekday = DateFormat.EEEE(locale);
    final initial = DateFormat.EEEEE(locale);
    final rowDate = DateFormat.MMMEd(locale);

    String barLabel(DayTotal d) {
      final day = weekday.format(dateOfKey(d.dateKey));
      // A day still to come is not a day without meals: name it only.
      if (!d.hasMeals) return d.isFuture ? day : l.historyBarNone(day);
      final range = fmt.kcal(d.kcal);
      // Hidden: say that meals exist, with no figure and no digit.
      return range == null
          ? l.historyBarMeals(day)
          : l.historyBarShown(day, range);
    }

    // A future day is listed only if it has meals (logged before travelling to
    // an earlier time zone): whatever the chart shows must be reachable.
    final listedDays = [
      for (final d in summary.days.reversed)
        if (!d.isFuture || d.hasMeals) d,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Chip(label: Text(l.estimateLabel)),
                    Text(
                      l.historyChartTitle,
                      style: theme.textTheme.labelLarge,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                WeekBarChart(
                  days: summary.days,
                  label: barLabel,
                  dayInitial: (d) => initial.format(dateOfKey(d.dateKey)),
                ),
                const SizedBox(height: 8),
                Text(l.historyChartNote, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ),
        for (final d in listedDays)
          Card(
            child: ListTile(
              title: Text(rowDate.format(dateOfKey(d.dateKey))),
              subtitle: Text(
                [
                  l.summaryMeals(d.mealCount),
                  if (d.hasMeals) ?fmt.kcal(d.kcal),
                ].join(' · '),
              ),
              trailing: d.hasMeals ? const Icon(Icons.chevron_right) : null,
              onTap: d.hasMeals
                  ? () => context.push('/history/day/${d.dateKey}')
                  : null,
            ),
          ),
      ],
    );
  }
}
