import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/features/estimate/presentation/range_format.dart';
import 'package:snapcal/features/summary/domain/daily_summary.dart';
import 'package:snapcal/l10n/app_localizations.dart';

/// Today's total as ranges, labelled as an estimate. Neutral by design: no
/// "left" or "over" figure, no progress bar, and the colours do not change
/// whatever the total or the target is.
class TodayCard extends ConsumerWidget {
  const TodayCard({super.key, required this.summary, this.targetKcal});

  final DailySummary summary;

  /// Shown as plain text only; never compared with the total. Null until the
  /// user has set one.
  final int? targetKcal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final fmt = RangeFormatter(
      l,
      Localizations.localeOf(context).toLanguageTag(),
      hidden: ref.watch(hideNumbersProvider),
    );
    final neutral = theme.colorScheme.onSurface;
    final totals = summary.totals;
    final empty = summary.mealCount == 0;
    final kcal = empty ? null : fmt.kcal(totals.kcal);
    final target = targetKcal == null ? null : fmt.number(targetKcal!);
    String? macro(String label, String? range) =>
        range == null ? null : '$label $range';
    final macros = empty
        ? <String>[]
        : [
            macro(l.estimateProtein, fmt.grams(totals.protein)),
            macro(l.estimateCarbs, fmt.grams(totals.carbs)),
            macro(l.estimateFat, fmt.grams(totals.fat)),
          ].whereType<String>().toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Chip(label: Text(l.estimateLabel)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l.summaryTodayTitle,
                    style: theme.textTheme.labelLarge,
                  ),
                ),
              ],
            ),
            if (kcal != null) ...[
              const SizedBox(height: 8),
              Text(
                kcal,
                style: theme.textTheme.headlineMedium?.copyWith(color: neutral),
              ),
            ],
            if (macros.isNotEmpty) ...[
              const SizedBox(height: 4),
              Wrap(spacing: 16, children: [for (final m in macros) Text(m)]),
            ],
            const SizedBox(height: 8),
            Text(
              l.summaryMeals(summary.mealCount),
              style: theme.textTheme.bodyMedium,
            ),
            if (target != null) ...[
              const SizedBox(height: 4),
              Text(
                l.summaryTarget(target),
                style: theme.textTheme.bodyMedium?.copyWith(color: neutral),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
