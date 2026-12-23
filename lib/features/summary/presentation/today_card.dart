import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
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
    // A zero total is not shown: meals typed in without macros add nothing, and
    // "0 g" would claim something nobody measured.
    String? macro(String label, NutrientRange range) {
      final text = range.high == 0 ? null : fmt.grams(range);
      return text == null ? null : '$label $text';
    }

    final macros = empty
        ? <String>[]
        : [
            macro(l.estimateProtein, totals.protein),
            macro(l.estimateCarbs, totals.carbs),
            macro(l.estimateFat, totals.fat),
          ].whereType<String>().toList();
    // With no meal carrying macros there are no macro figures to qualify.
    final partial =
        summary.mealsWithMacros > 0 &&
        summary.mealsWithMacros < summary.mealCount;
    return Card(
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
                Text(l.summaryTodayTitle, style: theme.textTheme.labelLarge),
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
            if (partial) ...[
              const SizedBox(height: 4),
              Text(
                fmt.hidden
                    ? l.summaryMacrosPartialHidden
                    : l.summaryMacrosPartial(
                        summary.mealsWithMacros,
                        summary.mealCount,
                      ),
                style: theme.textTheme.bodySmall,
              ),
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
