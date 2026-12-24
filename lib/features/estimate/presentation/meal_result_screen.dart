import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/core/widgets/medical_disclaimer.dart';
import 'package:snapcal/features/capture/domain/prepared_photo.dart';
import 'package:snapcal/features/estimate/domain/estimate_bounds.dart';
import 'package:snapcal/features/estimate/domain/estimate_failure.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/domain/portion.dart';
import 'package:snapcal/features/estimate/presentation/estimate_controller.dart';
import 'package:snapcal/features/estimate/presentation/estimate_error_text.dart';
import 'package:snapcal/features/estimate/presentation/meal_edit_controller.dart';
import 'package:snapcal/features/estimate/presentation/range_format.dart';
import 'package:snapcal/features/meal_log/domain/favourite.dart';
import 'package:snapcal/features/meal_log/domain/meal_entry.dart';
import 'package:snapcal/features/meal_log/presentation/favourites_controller.dart';
import 'package:snapcal/features/meal_log/presentation/meal_log_controller.dart';
import 'package:snapcal/features/meal_log/presentation/meal_title.dart';
import 'package:snapcal/features/pro/domain/paywall_source.dart';
import 'package:snapcal/features/pro/presentation/open_paywall.dart';
import 'package:snapcal/l10n/app_localizations.dart';

/// Photo, then the estimate for it: loading with Cancel, a failure with Retry,
/// or the ranges, which the user can correct (portion, grams, name, remove).
/// "Save to log" is the only thing that stores the meal; the photo is never
/// stored.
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
      // Pro users are never sent to the paywall for reaching fair use.
      if (next is EstimateFailed &&
          next.kind == EstimateFailureKind.quota &&
          next.quota != QuotaReason.proFairUse) {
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
            // A tall photo must not push the result off the screen.
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: media.size.height * 0.4),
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
          ),
          const SizedBox(height: 16),
          switch (state) {
            EstimateLoading() => _Loading(
              onCancel: () {
                ref.read(provider.notifier).cancel();
                Navigator.of(context).maybePop();
              },
            ),
            EstimateFailed(:final kind, :final quota) => _Failure(
              kind: kind,
              quota: quota,
              onRetry: _run,
            ),
            EstimateReady(:final estimate) => _Result(
              estimate: estimate,
              actions: (edit) => [
                _ActionButton(
                  label: l.logSave,
                  onPressed: (ref) async {
                    await ref
                        .read(mealLogTodayProvider.notifier)
                        .save(edit.edited);
                    return true;
                  },
                  successText: l.logSaved,
                ),
                const SizedBox(height: 8),
                _FavouriteButton(meal: edit.edited),
              ],
            ),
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
  const _Failure({
    required this.kind,
    required this.quota,
    required this.onRetry,
  });

  final EstimateFailureKind kind;
  final QuotaReason? quota;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      children: [
        Text(
          estimateErrorText(l, kind, quota: quota),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const SizedBox(height: 12),
        // Nothing to retry in a build without an estimator, or at the Pro fair
        // use limit (a retry button would make it look like a fault).
        if (kind != EstimateFailureKind.unavailable &&
            quota != QuotaReason.proFairUse)
          FilledButton(onPressed: onRetry, child: Text(l.actionRetry)),
      ],
    );
  }
}

class _Result extends ConsumerWidget {
  const _Result({required this.estimate, required this.actions});

  final MealEstimate estimate;

  /// Buttons under the items; they see the user's current edits.
  final List<Widget> Function(MealEditState edit) actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final fmt = RangeFormatter(
      l,
      Localizations.localeOf(context).toLanguageTag(),
      hidden: ref.watch(hideNumbersProvider),
    );
    final provider = mealEditControllerProvider(estimate);
    final edit = ref.watch(provider);
    final controller = ref.read(provider.notifier);
    final meal = edit.edited;
    final totals = meal.totals;
    final kcal = fmt.kcal(totals.kcal);
    final macros = [
      for (final (label, range) in [
        (l.estimateProtein, totals.protein),
        (l.estimateCarbs, totals.carbs),
        (l.estimateFat, totals.fat),
      ])
        // A manual meal stores a macro the user skipped as zero.
        if (!meal.isManual || range.high > 0)
          if (fmt.grams(range) case final text?) '$label $text',
    ];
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
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Chip(label: Text(sourceLabel(l, meal))),
                    Text(l.estimateTotal, style: theme.textTheme.labelLarge),
                  ],
                ),
                if (kcal != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    kcal,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
                if (macros.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 16,
                    children: [for (final m in macros) Text(m)],
                  ),
                ],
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
            hidden: fmt.hidden,
            manual: meal.isManual,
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
        ...actions(edit),
        const SizedBox(height: 12),
        const MedicalDisclaimer(),
      ],
    );
  }
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({
    required this.item,
    required this.hidden,
    required this.manual,
    required this.canRemove,
    required this.onPortion,
    required this.onGrams,
    required this.onRename,
    required this.onRemove,
  });

  final EstimatedItem item;
  final bool hidden;

  /// Typed in by the user: there is no weight to show or set.
  final bool manual;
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
      hidden: hidden,
    );
    final kcal = fmt.kcal(item.kcal);
    final grams = manual ? null : fmt.grams(item.grams);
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
            if (kcal != null) Text(kcal, style: theme.textTheme.titleMedium),
            if (grams != null) Text(grams),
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
                if (!manual)
                  TextButton.icon(
                    onPressed: () async {
                      final grams = await _askGrams(
                        context,
                        item,
                        hidden: hidden,
                      );
                      if (grams != null) onGrams(grams);
                    },
                    icon: const Icon(Icons.scale_outlined),
                    label: Text(l.portionGrams),
                  ),
                TextButton.icon(
                  onPressed: () async {
                    final name = await askName(context, item.name);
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

/// With numbers hidden the field starts empty: a pre-filled value would show
/// the very number the user chose not to see.
Future<double?> _askGrams(
  BuildContext context,
  EstimatedItem item, {
  required bool hidden,
}) async {
  final text = await showDialog<String>(
    context: context,
    builder: (_) => _TextDialog(
      initial: hidden ? '' : item.grams.mid.round().toString(),
      numeric: true,
    ),
  );
  return text == null ? null : double.tryParse(text);
}

/// The rename dialog, also used for favourites. Null when cancelled.
Future<String?> askName(BuildContext context, String current) =>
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

/// A saved meal, opened from Home: the same editable ranges as the result
/// screen, with "Save changes" and "Delete" in place of "Save to log".
class MealEntryScreen extends ConsumerStatefulWidget {
  const MealEntryScreen({super.key, required this.entryId, this.dateKey});

  final String entryId;

  /// The entry's day when it is not necessarily today (opened from History).
  /// Null: look in today's list.
  final String? dateKey;

  @override
  ConsumerState<MealEntryScreen> createState() => _MealEntryScreenState();
}

class _MealEntryScreenState extends ConsumerState<MealEntryScreen> {
  // Taken once: the edit controller is keyed by this exact estimate object, so
  // it must not change when the log list is rebuilt under us.
  MealEntry? _entry;
  MealEstimate? _base;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (_entry == null) {
      final day = widget.dateKey;
      final AsyncValue<MealEntry?> entries = day == null
          ? ref
                .watch(mealLogTodayProvider)
                .whenData(
                  (list) =>
                      list.where((e) => e.id == widget.entryId).firstOrNull,
                )
          : ref.watch(mealEntryProvider((id: widget.entryId, dateKey: day)));
      final found = entries.valueOrNull;
      if (found != null) {
        _entry = found;
        // Portion choices are relative to the meal as saved ("Regular" = as
        // saved): the original, un-scaled amounts are not stored.
        _base = found.meal.withItems([
          for (final i in found.meal.items) i.copyWith(portion: 1.0),
        ]);
      } else if (!entries.isLoading) {
        // Deleted, or not from the day it says: nothing to edit.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          if (day != null && context.canPop()) {
            context.pop();
          } else {
            context.go('/');
          }
        });
      }
    }
    final entry = _entry;
    return Scaffold(
      appBar: AppBar(title: Text(l.mealPreviewTitle)),
      body: entry == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _Result(
                  estimate: _base!,
                  actions: (edit) => [
                    _ActionButton(
                      label: l.logSaveChanges,
                      onPressed: edit.isEdited
                          ? (ref) => ref
                                .read(mealLogTodayProvider.notifier)
                                .saveChanges(entry.copyWith(meal: edit.edited))
                          : null,
                    ),
                    const SizedBox(height: 8),
                    _FavouriteButton(meal: edit.edited),
                    const SizedBox(height: 8),
                    _ActionButton(
                      label: l.logDelete,
                      icon: Icons.delete_outline,
                      outlined: true,
                      confirm: true,
                      onPressed: (ref) =>
                          ref.read(mealLogTodayProvider.notifier).delete(entry),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}

/// A button that runs a log write, then closes the screen. A failed write
/// keeps the screen open and says so; a write that finds its entry gone
/// (false) says so and closes; the button is off while it runs so a
/// double tap cannot save twice.
class _ActionButton extends ConsumerStatefulWidget {
  const _ActionButton({
    required this.label,
    required this.onPressed,
    this.successText,
    this.icon,
    this.outlined = false,
    this.confirm = false,
  });

  final String label;

  /// Null disables the button. Returns false when the entry no longer exists.
  final Future<bool> Function(WidgetRef ref)? onPressed;
  final String? successText;
  final IconData? icon;
  final bool outlined;

  /// Ask "Delete this meal?" first.
  final bool confirm;

  @override
  ConsumerState<_ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends ConsumerState<_ActionButton> {
  bool _busy = false;

  Future<void> _press() async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    if (widget.confirm) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (_) => const _ConfirmDeleteDialog(),
      );
      if (ok != true || !mounted) return;
    }
    setState(() => _busy = true);
    final bool done;
    try {
      done = await widget.onPressed!(ref);
    } on Object {
      if (mounted) setState(() => _busy = false);
      messenger.showSnackBar(SnackBar(content: Text(l.logSaveFailed)));
      return;
    }
    final text = done ? widget.successText : l.logEntryGone;
    if (text != null) messenger.showSnackBar(SnackBar(content: Text(text)));
    if (mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final onPressed = widget.onPressed == null || _busy ? null : _press;
    final icon = widget.icon;
    final label = Text(widget.label);
    if (widget.outlined) {
      return icon == null
          ? OutlinedButton(onPressed: onPressed, child: label)
          : OutlinedButton.icon(
              onPressed: onPressed,
              icon: Icon(icon),
              label: label,
            );
    }
    return FilledButton(onPressed: onPressed, child: label);
  }
}

/// Keeps the meal as shown (with the user's edits) as a favourite. Unlike the
/// log buttons it leaves the screen open. It is off while this exact meal is
/// among the favourites: checked by content, because this button's own state is
/// lost when it scrolls away or the screen is reopened.
class _FavouriteButton extends ConsumerStatefulWidget {
  const _FavouriteButton({required this.meal});

  final MealEstimate meal;

  @override
  ConsumerState<_FavouriteButton> createState() => _FavouriteButtonState();
}

class _FavouriteButtonState extends ConsumerState<_FavouriteButton> {
  bool _busy = false;

  Future<void> _press() async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final meal = widget.meal;
    setState(() => _busy = true);
    String text;
    try {
      await ref.read(favouritesProvider.notifier).add(meal);
      text = l.favouriteSaved;
    } on FavouritesFullException {
      text = l.favouritesFull(kMaxFavourites);
    } on Object {
      text = l.logSaveFailed;
    }
    messenger.showSnackBar(SnackBar(content: Text(text)));
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final favourites = ref.watch(favouritesProvider).valueOrNull;
    final saved = favourites?.any((f) => f.holds(widget.meal)) ?? false;
    return OutlinedButton.icon(
      onPressed: saved || _busy ? null : _press,
      icon: Icon(saved ? Icons.favorite : Icons.favorite_border),
      label: Text(saved ? l.favouriteSaved : l.favouriteSave),
    );
  }
}

class _ConfirmDeleteDialog extends StatelessWidget {
  const _ConfirmDeleteDialog();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l.logDeleteConfirmTitle),
      content: Text(l.logDeleteConfirmBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l.estimateCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l.logDelete),
        ),
      ],
    );
  }
}
