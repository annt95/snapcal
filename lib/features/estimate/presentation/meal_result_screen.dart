import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snapcal/core/widgets/medical_disclaimer.dart';
import 'package:snapcal/features/capture/domain/prepared_photo.dart';
import 'package:snapcal/features/estimate/domain/estimate_bounds.dart';
import 'package:snapcal/features/estimate/domain/estimate_failure.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/features/estimate/domain/portion.dart';
import 'package:snapcal/features/estimate/presentation/estimate_controller.dart';
import 'package:snapcal/features/estimate/presentation/estimate_error_text.dart';
import 'package:snapcal/features/estimate/presentation/meal_edit_controller.dart';
import 'package:snapcal/features/estimate/presentation/range_format.dart';
import 'package:snapcal/features/pro/domain/paywall_source.dart';
import 'package:snapcal/features/pro/presentation/open_paywall.dart';
import 'package:snapcal/l10n/app_localizations.dart';

/// Photo, then the estimate for it: loading with Cancel, a failure with Retry,
/// or the ranges, which the user can correct (portion, grams, name, remove).
/// Nothing is saved from here.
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

class _Result extends ConsumerWidget {
  const _Result({required this.estimate});

  final MealEstimate estimate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final fmt = RangeFormatter(
      l,
      Localizations.localeOf(context).toLanguageTag(),
    );
    final provider = mealEditControllerProvider(estimate);
    final edit = ref.watch(provider);
    final controller = ref.read(provider.notifier);
    final meal = edit.edited;
    final totals = meal.totals;
    String macro(String label, NutrientRange r) => '$label ${fmt.grams(r)}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Neutral colours only: the total is not a score and has no "good" or
        // "bad" side.
        Card(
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
                        l.estimateTotal,
                        style: theme.textTheme.labelLarge,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  fmt.kcal(totals.kcal),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 16,
                  children: [
                    Text(macro(l.estimateProtein, totals.protein)),
                    Text(macro(l.estimateCarbs, totals.carbs)),
                    Text(macro(l.estimateFat, totals.fat)),
                  ],
                ),
                if (meal.confidence == EstimateConfidence.low) ...[
                  const SizedBox(height: 8),
                  Text(l.confidenceLow, style: theme.textTheme.bodySmall),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < meal.items.length; i++)
          _ItemCard(
            item: meal.items[i],
            canRemove: meal.items.length > 1,
            onPortion: (size) => controller.setPortion(i, size),
            onGrams: (grams) => controller.setGrams(i, grams),
            onRename: (name) => controller.rename(i, name),
            onRemove: () => controller.remove(i),
          ),
        if (edit.isEdited)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: controller.resetAll,
              icon: const Icon(Icons.undo),
              label: Text(l.editReset),
            ),
          ),
        const SizedBox(height: 12),
        const MedicalDisclaimer(),
      ],
    );
  }
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({
    required this.item,
    required this.canRemove,
    required this.onPortion,
    required this.onGrams,
    required this.onRename,
    required this.onRemove,
  });

  final EstimatedItem item;
  final bool canRemove;
  final ValueChanged<PortionSize> onPortion;
  final ValueChanged<double> onGrams;
  final ValueChanged<String> onRename;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final fmt = RangeFormatter(
      l,
      Localizations.localeOf(context).toLanguageTag(),
    );
    // No segment is selected once the user has typed their own grams.
    final selected = PortionSize.values
        .where((s) => s.factor == item.portion)
        .toSet();
    String label(PortionSize s) => switch (s) {
      PortionSize.small => l.portionSmall,
      PortionSize.regular => l.portionRegular,
      PortionSize.large => l.portionLarge,
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Stacked, not side by side: a long name and a range do not fit in
            // one row at large text sizes.
            Text(item.name, style: theme.textTheme.titleMedium),
            Text(fmt.kcal(item.kcal), style: theme.textTheme.titleMedium),
            Text(fmt.grams(item.grams)),
            const SizedBox(height: 8),
            // Chips in a Wrap, not a SegmentedButton: three labels in one row
            // overflow at large text sizes.
            Wrap(
              spacing: 8,
              children: [
                for (final s in PortionSize.values)
                  ChoiceChip(
                    label: Text(label(s)),
                    selected: selected.contains(s),
                    onSelected: (_) => onPortion(s),
                  ),
              ],
            ),
            Wrap(
              children: [
                TextButton.icon(
                  onPressed: () async {
                    final grams = await _askGrams(context, item);
                    if (grams != null) onGrams(grams);
                  },
                  icon: const Icon(Icons.scale_outlined),
                  label: Text(l.portionGrams),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final name = await _askName(context, item.name);
                    if (name != null) onRename(name);
                  },
                  icon: const Icon(Icons.edit_outlined),
                  label: Text(l.itemRename),
                ),
                TextButton.icon(
                  onPressed: canRemove ? onRemove : null,
                  icon: const Icon(Icons.delete_outline),
                  label: Text(l.itemRemove),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<double?> _askGrams(BuildContext context, EstimatedItem item) async {
  final text = await showDialog<String>(
    context: context,
    builder: (_) =>
        _TextDialog(initial: item.grams.mid.round().toString(), numeric: true),
  );
  return text == null ? null : double.tryParse(text);
}

Future<String?> _askName(BuildContext context, String current) =>
    showDialog<String>(
      context: context,
      builder: (_) => _TextDialog(initial: current, numeric: false),
    );

/// One text field with Cancel / Done, for the grams and rename edits. Owns its
/// controller so it is disposed only after the dialog has animated away.
class _TextDialog extends StatefulWidget {
  const _TextDialog({required this.initial, required this.numeric});

  final String initial;
  final bool numeric;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  late final TextEditingController _field = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.numeric ? l.portionGrams : l.itemRename),
      content: TextField(
        controller: _field,
        autofocus: true,
        keyboardType: widget.numeric ? TextInputType.number : null,
        inputFormatters: widget.numeric
            ? [FilteringTextInputFormatter.digitsOnly]
            : null,
        maxLength: widget.numeric ? 4 : kMaxNameLength,
        textCapitalization: widget.numeric
            ? TextCapitalization.none
            : TextCapitalization.sentences,
        decoration: widget.numeric
            ? InputDecoration(labelText: l.portionGramsHint)
            : null,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.estimateCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_field.text),
          child: Text(l.actionDone),
        ),
      ],
    );
  }
}
