import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snapcal/features/capture/domain/prepared_photo.dart';
import 'package:snapcal/features/estimate/domain/estimate_failure.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/features/estimate/presentation/estimate_controller.dart';
import 'package:snapcal/features/estimate/presentation/estimate_error_text.dart';
import 'package:snapcal/features/estimate/presentation/range_format.dart';
import 'package:snapcal/features/pro/domain/paywall_source.dart';
import 'package:snapcal/features/pro/presentation/open_paywall.dart';
import 'package:snapcal/l10n/app_localizations.dart';

/// Photo, then the estimate for it: loading with Cancel, a failure with Retry,
/// or the ranges. Read-only until SNC-08 adds editing.
class MealResultScreen extends ConsumerStatefulWidget {
  const MealResultScreen({super.key, required this.photo});

  final PreparedPhoto photo;

  @override
  ConsumerState<MealResultScreen> createState() => _MealResultScreenState();
}

class _MealResultScreenState extends ConsumerState<MealResultScreen> {
  @override
  void initState() {
    super.initState();
    // Needs the locale from the context, which is not ready in initState.
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  void _run() {
    if (!mounted) return;
    final locale = Localizations.localeOf(context).toLanguageTag();
    unawaited(
      ref
          .read(estimateControllerProvider(widget.photo).notifier)
          .run(locale: locale),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    // widget.photo is the controller's family key: it must stay the same
    // object across builds (never rebuilt from the bytes here), or every build
    // would start a new estimate.
    final provider = estimateControllerProvider(widget.photo);
    final media = MediaQuery.of(context);
    // Decode at screen size, not at the photo's ~1024 px, to keep memory low.
    final cacheWidth = (media.size.width * media.devicePixelRatio).round();
    ref.listen(provider, (previous, next) {
      if (next is EstimateFailed && next.kind == EstimateFailureKind.quota) {
        unawaited(openPaywall(context, PaywallSource.scanLimit));
      }
    });
    final state = ref.watch(provider);
    return Scaffold(
      appBar: AppBar(title: Text(l.mealPreviewTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(
              widget.photo.jpeg,
              cacheWidth: cacheWidth,
              fit: BoxFit.cover,
              semanticLabel: l.mealPhotoSemantics,
              errorBuilder: (_, _, _) => const SizedBox(
                height: 200,
                child: Center(child: Icon(Icons.broken_image_outlined)),
              ),
            ),
          ),
          const SizedBox(height: 16),
          switch (state) {
            EstimateLoading() => _Loading(
              onCancel: () {
                ref.read(provider.notifier).cancel();
                Navigator.of(context).maybePop();
              },
            ),
            EstimateFailed(:final kind) => _Failure(kind: kind, onRetry: _run),
            EstimateReady(:final estimate) => _Result(estimate: estimate),
          },
        ],
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading({required this.onCancel});

  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      children: [
        const CircularProgressIndicator(),
        const SizedBox(height: 12),
        Text(l.estimateLoading),
        const SizedBox(height: 8),
        TextButton(onPressed: onCancel, child: Text(l.estimateCancel)),
      ],
    );
  }
}

class _Failure extends StatelessWidget {
  const _Failure({required this.kind, required this.onRetry});

  final EstimateFailureKind kind;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      children: [
        Text(
          estimateErrorText(l, kind),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const SizedBox(height: 12),
        // Nothing to retry in a build without an estimator.
        if (kind != EstimateFailureKind.unavailable)
          FilledButton(onPressed: onRetry, child: Text(l.actionRetry)),
      ],
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({required this.estimate});

  final MealEstimate estimate;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final fmt = RangeFormatter(
      l,
      Localizations.localeOf(context).toLanguageTag(),
    );
    final totals = estimate.totals;
    String macro(String label, NutrientRange r) => '$label ${fmt.grams(r)}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Chip(label: Text(l.estimateLabel)),
        const SizedBox(height: 8),
        Text(fmt.kcal(totals.kcal), style: theme.textTheme.headlineMedium),
        const SizedBox(height: 4),
        Wrap(
          spacing: 16,
          children: [
            Text(macro(l.estimateProtein, totals.protein)),
            Text(macro(l.estimateCarbs, totals.carbs)),
            Text(macro(l.estimateFat, totals.fat)),
          ],
        ),
        const SizedBox(height: 16),
        for (final item in estimate.items)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(item.name),
            subtitle: Text(fmt.grams(item.grams)),
            trailing: Text(fmt.kcal(item.kcal)),
          ),
        const SizedBox(height: 12),
        Text(l.disclaimerShort, style: theme.textTheme.bodySmall),
      ],
    );
  }
}
