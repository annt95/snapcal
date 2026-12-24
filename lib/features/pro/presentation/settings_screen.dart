import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/core/platform/url_opener.dart';
import 'package:snapcal/core/widgets/medical_disclaimer.dart';
import 'package:snapcal/features/estimate/presentation/range_format.dart';
import 'package:snapcal/features/food_search/domain/food_source.dart';
import 'package:snapcal/features/food_search/presentation/food_search_providers.dart';
import 'package:snapcal/features/meal_log/presentation/export_log_tile.dart';
import 'package:snapcal/features/onboarding/domain/help_resources.dart';
import 'package:snapcal/features/onboarding/presentation/target_dialog.dart';
import 'package:snapcal/features/pro/data/revenuecat_service.dart';
import 'package:snapcal/features/pro/domain/paywall_source.dart';
import 'package:snapcal/features/pro/presentation/open_paywall.dart';
import 'package:snapcal/features/pro/presentation/paywall_screen.dart';
import 'package:snapcal/features/pro/presentation/pro_controller.dart';
import 'package:snapcal/l10n/app_localizations.dart';

/// Settings / Pro status screen (FR-SET-01).
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _restoring = false;

  Future<void> _setHideNumbers(bool value) async {
    final saved = await ref.read(hideNumbersProvider.notifier).set(value);
    if (saved || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).settingsSaveFailed)),
    );
  }

  Future<void> _restore() async {
    if (_restoring) return;
    setState(() => _restoring = true);
    final pro = ref.read(proProvider.notifier);
    final response = await ref.read(revenueCatServiceProvider).restore();
    if (response.outcome == RestoreOutcome.restored &&
        response.status != null) {
      await pro.applyStatus(
        response.status!,
        managementUrl: response.managementUrl,
      );
    }
    if (!mounted) return;
    setState(() => _restoring = false);
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    switch (response.outcome) {
      case RestoreOutcome.restored:
        messenger.showSnackBar(
          SnackBar(content: Text(l.paywallRestoreSuccess)),
        );
      case RestoreOutcome.nothingFound:
        messenger.showSnackBar(
          SnackBar(content: Text(l.paywallRestoreNothing)),
        );
      case RestoreOutcome.failed:
        messenger.showSnackBar(SnackBar(content: Text(l.paywallRestoreFailed)));
    }
  }

  Future<void> _openHelp() async {
    final opened = await ref.read(urlOpenerProvider).openUrl(kHelpResourcesUrl);
    if (opened || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).settingsHelpOpenFailed),
      ),
    );
  }

  void _showDisclaimer() {
    final l = AppLocalizations.of(context);
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.settingsDisclaimer),
        content: const SingleChildScrollView(
          child: MedicalDisclaimer(long: true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l.closeLabel),
          ),
        ],
      ),
    );
  }

  void _showFoodSources() {
    final l = AppLocalizations.of(context);
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.foodSourcesTitle),
        content: const SingleChildScrollView(child: _FoodSources()),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l.closeLabel),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final target = ref.watch(onboardingProvider).target;
    final targetText = target == null
        ? l.settingsTargetNone
        : RangeFormatter(
            l,
            Localizations.localeOf(context).toLanguageTag(),
            hidden: ref.watch(hideNumbersProvider),
          ).number(target);
    final pro = ref.watch(proProvider);
    final status = pro.status;

    String? dateLine;
    if (pro.isPro) {
      final expires = status?.expiresAt;
      if (expires == null) {
        dateLine = l.settingsLifetimeAccess;
      } else {
        final formatted = DateFormat.yMMMd(
          l.localeName,
        ).format(expires.toLocal());
        dateLine = status!.willRenew
            ? l.settingsRenewsOn(formatted)
            : l.settingsExpiresOn(formatted);
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text(l.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l.settingsPlanSection, style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    pro.isPro ? l.settingsStatusPro : l.settingsStatusFree,
                    style: theme.textTheme.titleMedium,
                  ),
                  if (pro.isPro && status?.planId != null) ...[
                    const SizedBox(height: 4),
                    Text(l.settingsPlanDetail(status!.planId!)),
                  ],
                  if (dateLine != null) ...[
                    const SizedBox(height: 4),
                    Text(dateLine, style: theme.textTheme.bodyMedium),
                  ],
                  if (!pro.isPro) ...[
                    const SizedBox(height: 12),
                    FilledButton(
                      style: const ButtonStyle(
                        minimumSize: WidgetStatePropertyAll(Size(0, 48)),
                      ),
                      onPressed: () =>
                          openPaywall(context, PaywallSource.settings),
                      child: Text(l.settingsUpgradeToPro),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.restore),
            title: Text(l.paywallRestore),
            enabled: !_restoring,
            onTap: _restore,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.subscriptions_outlined),
            title: Text(l.paywallManageSubscription),
            onTap: () => openManageSubscription(context, ref),
          ),
          const Divider(height: 24),
          Text(l.settingsLogSection, style: theme.textTheme.labelLarge),
          const SizedBox(height: 4),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.visibility_off_outlined),
            title: Text(l.settingsHideNumbersTitle),
            subtitle: Text(l.settingsHideNumbersSubtitle),
            value: ref.watch(hideNumbersProvider),
            onChanged: _setHideNumbers,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.flag_outlined),
            title: Text(l.settingsTarget),
            subtitle: targetText == null ? null : Text(targetText),
            onTap: () => showTargetDialog(context),
          ),
          const ExportLogTile(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.info_outline),
            title: Text(l.settingsDisclaimer),
            onTap: _showDisclaimer,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.support_outlined),
            title: Text(l.settingsHelpResources),
            subtitle: Text(l.settingsHelpResourcesSubtitle),
            onTap: _openHelp,
          ),
          const Divider(height: 24),
          Text(l.settingsAboutSection, style: theme.textTheme.labelLarge),
          const SizedBox(height: 4),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.insights_outlined),
            title: Text(l.settingsPaywallStatsTitle),
            subtitle: Text(l.settingsPaywallStatsSubtitle),
            value: ref.watch(paywallStatsProvider),
            onChanged: (v) => ref.read(paywallStatsProvider.notifier).set(v),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.menu_book_outlined),
            title: Text(l.foodSourcesTitle),
            onTap: _showFoodSources,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text(l.paywallPrivacyPolicy),
            onTap: () => context.push('/privacy'),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.info_outline),
            title: Text(l.settingsVersion),
            subtitle: Text(kAppVersion),
          ),
        ],
      ),
    );
  }
}

/// Citations of the sources that have foods in the bundled tables: a source
/// whose file is still empty is not cited.
class _FoodSources extends ConsumerWidget {
  const _FoodSources();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final table = ref.watch(foodTableProvider);
    final foods = table.valueOrNull;
    if (foods == null && !table.hasError) {
      return const Center(child: CircularProgressIndicator());
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final source in kFoodSources)
          // Unreadable tables: cite everything rather than nothing.
          if (foods == null ||
              foods.any((f) => f.row.id.startsWith(source.prefix))) ...[
            Text(source.citation ?? l.foodSourceCalculated),
            const SizedBox(height: 12),
          ],
        Text(l.foodSourcesNote),
      ],
    );
  }
}
