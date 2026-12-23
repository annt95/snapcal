import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/features/estimate/presentation/meal_result_screen.dart';
import 'package:snapcal/features/estimate/presentation/range_format.dart';
import 'package:snapcal/features/meal_log/domain/favourite.dart';
import 'package:snapcal/features/meal_log/presentation/favourites_controller.dart';
import 'package:snapcal/features/meal_log/presentation/meal_log_controller.dart';
import 'package:snapcal/l10n/app_localizations.dart';

/// Quick add: the saved favourites, each one tap away from today's log.
Future<void> showFavouritesSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const _FavouritesSheet(),
    );

class _FavouritesSheet extends ConsumerStatefulWidget {
  const _FavouritesSheet();

  @override
  ConsumerState<_FavouritesSheet> createState() => _FavouritesSheetState();
}

class _FavouritesSheetState extends ConsumerState<_FavouritesSheet> {
  bool _busy = false;

  /// Shown inside the sheet: a SnackBar would be hidden behind it.
  bool _failed = false;

  /// Runs one write at a time, so a double tap cannot add a meal twice.
  Future<bool> _write(Future<void> Function() action) async {
    if (_busy) return false;
    setState(() {
      _busy = true;
      _failed = false;
    });
    var ok = true;
    try {
      await action();
    } on Object {
      ok = false;
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _failed = !ok;
      });
    }
    return ok;
  }

  Future<void> _addAgain(Favourite favourite) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final log = ref.read(mealLogTodayProvider.notifier);
    final ok = await _write(() => log.save(favourite.meal));
    if (!ok) return;
    messenger.showSnackBar(SnackBar(content: Text(l.logSaved)));
    if (mounted) navigator.pop();
  }

  Future<void> _rename(Favourite favourite) async {
    final controller = ref.read(favouritesProvider.notifier);
    final name = await askName(context, favourite.name);
    if (name == null || !mounted) return;
    await _write(() => controller.rename(favourite.id, name));
  }

  Future<void> _remove(Favourite favourite) async {
    final l = AppLocalizations.of(context);
    final controller = ref.read(favouritesProvider.notifier);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(l.favouriteRemoveConfirmTitle),
        content: Text(l.favouriteRemoveConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.estimateCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.itemRemove),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _write(() => controller.remove(favourite.id));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final fmt = RangeFormatter(
      l,
      Localizations.localeOf(context).toLanguageTag(),
      hidden: ref.watch(hideNumbersProvider),
    );
    final favourites = ref.watch(favouritesProvider);
    final list = favourites.valueOrNull;
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      children: [
        Text(l.favouritesTitle, style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        if (_failed) Text(l.logSaveFailed),
        if (list == null && favourites.hasError)
          Text(l.favouritesLoadFailed)
        else if (list != null && list.isEmpty)
          Text(l.favouritesEmpty),
        // Newest first.
        for (final favourite in (list ?? const <Favourite>[]).reversed)
          Card(
            key: ValueKey(favourite.id),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Stacked: name, range and buttons do not share a row at
                  // large text sizes.
                  Text(favourite.name, style: theme.textTheme.titleMedium),
                  if (fmt.kcal(favourite.meal.totals.kcal)
                      case final kcal?) ...[
                    Text(kcal),
                    Text(l.estimateLabel, style: theme.textTheme.bodySmall),
                  ],
                  Wrap(
                    spacing: 8,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: _busy ? null : () => _addAgain(favourite),
                        icon: const Icon(Icons.add),
                        label: Text(l.favouriteAddAgain),
                      ),
                      TextButton.icon(
                        onPressed: _busy ? null : () => _rename(favourite),
                        icon: const Icon(Icons.edit_outlined),
                        label: Text(l.itemRename),
                      ),
                      TextButton.icon(
                        onPressed: _busy ? null : () => _remove(favourite),
                        icon: const Icon(Icons.delete_outline),
                        label: Text(l.itemRemove),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
