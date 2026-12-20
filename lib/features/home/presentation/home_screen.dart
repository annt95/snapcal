import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:snapcal/core/killable_isolate.dart';
import 'package:snapcal/core/platform/picker_service.dart';
import 'package:snapcal/features/capture/data/photo_prep_service.dart';
import 'package:snapcal/features/capture/domain/prepared_photo.dart';
import 'package:snapcal/features/pro/domain/free_limits.dart';
import 'package:snapcal/features/pro/domain/paywall_source.dart';
import 'package:snapcal/features/pro/presentation/open_paywall.dart';
import 'package:snapcal/features/pro/presentation/pro_controller.dart';
import 'package:snapcal/l10n/app_localizations.dart';

/// Today's summary and the "Snap a meal" entry point. A picked photo opens the
/// estimate screen; the meal log is a later ticket.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _snapMeal(BuildContext context, WidgetRef ref) async {
    final isPro = ref.read(proProvider).isPro;
    final left = ref.read(scanCounterProvider.notifier).remainingToday();
    if (!isAllowed(ProFeature.unlimitedScans, isPro: isPro) && left == 0) {
      await openPaywall(context, PaywallSource.scanLimit);
      return;
    }
    final source = await showModalBottomSheet<MealPhotoSource>(
      context: context,
      builder: (context) => const _PhotoSourceSheet(),
    );
    if (source == null || !context.mounted) return;
    final path = await ref.read(pickerServiceProvider).pickMealPhoto(source);
    // Nothing chosen: stay on Home, say nothing.
    if (path == null || !context.mounted) return;
    final prepared = await _prepare(context, ref, path);
    if (prepared == null || !context.mounted) return;
    await context.push('/meal', extra: prepared);
  }

  /// Shrinks and cleans the photo in the worker isolate behind a progress
  /// dialog. Null (with a SnackBar) when the photo cannot be used.
  Future<PreparedPhoto?> _prepare(
    BuildContext context,
    WidgetRef ref,
    String path,
  ) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context, rootNavigator: true);
    final token = CancelToken();
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _PreparingDialog(onCancel: token.cancel),
      ),
    );
    try {
      return await ref
          .read(photoPrepServiceProvider)
          .prepare(path, token: token);
    } on CancelledException {
      // The user backed out: back to Home, no message.
      return null;
    } on PhotoPrepException catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(switch (e.failure) {
            PhotoPrepFailure.unreadable => l.captureUnreadable,
            PhotoPrepFailure.tooLarge => l.captureTooLarge,
          }),
        ),
      );
      return null;
    } on Object {
      // Worker died or anything unexpected: never show the raw error.
      messenger.showSnackBar(SnackBar(content: Text(l.captureUnreadable)));
      return null;
    } finally {
      navigator.pop();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isPro = ref.watch(proProvider).isPro;
    // Watched so the line below follows the counter.
    ref.watch(scanCounterProvider);
    final left = ref.read(scanCounterProvider.notifier).remainingToday();

    return Scaffold(
      appBar: AppBar(
        title: Text(l.appTitle),
        actions: [
          if (!isPro)
            TextButton(
              onPressed: () => openPaywall(context, PaywallSource.home),
              child: Text(l.homeGoPro),
            ),
          IconButton(
            tooltip: l.actionSettings,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l.homeTodayTitle, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(l.homeNoMeals, style: theme.textTheme.bodyLarge),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: const ButtonStyle(
              minimumSize: WidgetStatePropertyAll(Size(0, 56)),
            ),
            onPressed: () => _snapMeal(context, ref),
            icon: const Icon(Icons.photo_camera_outlined),
            label: Text(l.homeSnapMeal),
          ),
          if (!isPro) ...[
            const SizedBox(height: 8),
            Text(
              l.homeScansLeft(left),
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }
}

/// Camera or gallery. Returns the choice, or null when dismissed.
class _PhotoSourceSheet extends StatelessWidget {
  const _PhotoSourceSheet();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: Text(l.homeTakePhoto),
            onTap: () => Navigator.of(context).pop(MealPhotoSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: Text(l.homeChooseFromGallery),
            onTap: () => Navigator.of(context).pop(MealPhotoSource.gallery),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
            child: Text(
              l.photoUploadNotice,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

/// Blocking progress while the photo is prepared (a second or less).
class _PreparingDialog extends StatelessWidget {
  const _PreparingDialog({required this.onCancel});

  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
            const SizedBox(width: 16),
            Expanded(child: Text(l.capturePreparing)),
          ],
        ),
        actions: [
          TextButton(onPressed: onCancel, child: Text(l.captureCancel)),
        ],
      ),
    );
  }
}
