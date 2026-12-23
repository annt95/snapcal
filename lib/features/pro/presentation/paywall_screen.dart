import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:snapcal/core/platform/url_opener.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/features/pro/data/revenuecat_service.dart';
import 'package:snapcal/features/pro/domain/free_limits.dart';
import 'package:snapcal/features/pro/domain/paywall_source.dart';
import 'package:snapcal/features/pro/presentation/pro_controller.dart';
import 'package:snapcal/l10n/app_localizations.dart';

/// Helper shared by Paywall and Settings to open Google Play subscription
/// management, or show fallback instructions when no browser/store answers
/// (OQ-N8).
Future<void> openManageSubscription(BuildContext context, WidgetRef ref) async {
  final url = ref.read(proProvider).managementUrl ?? kPlaySubscriptionsUrl;
  final opened = await ref.read(urlOpenerProvider).openUrl(url);
  if (opened || !context.mounted) return;
  final l = AppLocalizations.of(context);
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(l.manageSubscriptionFallback)));
}

class PaywallScreen extends ConsumerStatefulWidget {
  const PaywallScreen({super.key, this.source = PaywallSource.unknown});

  /// Why the screen was opened (FR-TRK-03); reported with the impression.
  final PaywallSource source;

  @override
  ConsumerState<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends ConsumerState<PaywallScreen> {
  PaywallOffering? _offering;
  String? _selectedId;
  bool _loading = true;
  bool _busy = false;
  String? _statusMessage;

  /// One impression per display: set on the first successful load even when
  /// the switch is off, so Retry or a later switch change never adds one.
  bool _impressionSent = false;

  /// THE tracking gate (FR-TRK-05): null means "record nothing". Read, not
  /// watched, so toggling the switch never rebuilds the paywall.
  PaywallSource? get _trackedSource =>
      ref.read(paywallStatsProvider) ? widget.source : null;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadOffering);
  }

  Future<void> _loadOffering() async {
    if (!mounted) return;
    if (!_loading) setState(() => _loading = true);
    final loaded = await ref.read(revenueCatServiceProvider).currentOffering();
    if (!mounted) return;
    // No lifetime plan at launch, even if the store offering still has one.
    // Lifetime entitlements already bought still count and restore.
    final offering = loaded == null
        ? null
        : PaywallOffering([
            for (final p in loaded.packages)
              if (p.kind != PlanKind.lifetime) p,
          ]);
    setState(() {
      _offering = offering;
      _selectedId = offering?.defaultPackage?.id;
      _loading = false;
    });
    if (!_impressionSent && offering != null && offering.packages.isNotEmpty) {
      _impressionSent = true;
      final source = _trackedSource;
      if (source != null) {
        // The service never throws; the catchError keeps a future change
        // there from surfacing as an unhandled error on the paywall.
        unawaited(
          ref
              .read(revenueCatServiceProvider)
              .trackPaywallImpression(source)
              .catchError((Object _) {}),
        );
      }
    }
  }

  Future<void> _purchase() async {
    final id = _selectedId;
    if (id == null || _busy) return;
    setState(() {
      _busy = true;
      _statusMessage = null;
    });
    // Capture before await: even if the user navigates back while Play Billing
    // completes, a verified Pro purchase must still be applied and cached.
    final pro = ref.read(proProvider.notifier);
    final response = await ref
        .read(revenueCatServiceProvider)
        .purchase(id, source: _trackedSource);
    if (response.outcome == PurchaseOutcome.purchased &&
        response.status != null) {
      await pro.applyStatus(
        response.status!,
        managementUrl: response.managementUrl,
      );
    }
    if (!mounted) return;
    final l = AppLocalizations.of(context);
    switch (response.outcome) {
      case PurchaseOutcome.purchased:
        context.pop(true);
      case PurchaseOutcome.cancelled:
        // FR-PAY-03: user cancel shows no error.
        setState(() => _busy = false);
      case PurchaseOutcome.pending:
        setState(() {
          _busy = false;
          _statusMessage = l.paywallPurchasePending;
        });
      case PurchaseOutcome.alreadyOwned:
        setState(() => _busy = false);
        await _promptRestore(
          title: l.paywallAlreadyOwnedTitle,
          message: l.paywallAlreadyOwnedBody,
        );
      case PurchaseOutcome.noEntitlement:
        setState(() => _busy = false);
        await _promptRestore(
          title: l.paywallNoEntitlementTitle,
          message: l.paywallNoEntitlementBody,
        );
      case PurchaseOutcome.unconfirmed:
        setState(() => _busy = false);
        await _promptRestore(
          title: l.paywallUnconfirmedTitle,
          message: l.paywallUnconfirmedBody,
        );
      case PurchaseOutcome.failed:
        setState(() {
          _busy = false;
          _statusMessage = l.paywallPurchaseFailed;
        });
    }
  }

  /// Explains an "already owned", missing-entitlement or unconfirmed purchase
  /// and lets the user choose Restore purchases; never restores on its own
  /// (FPX-04e).
  Future<void> _promptRestore({
    required String title,
    required String message,
  }) async {
    final l = AppLocalizations.of(context);
    final shouldRestore = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l.actionClose),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l.paywallRestore),
          ),
        ],
      ),
    );
    if (shouldRestore == true && mounted) {
      await _restore();
    }
  }

  Future<void> _restore() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _statusMessage = null;
    });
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
    final l = AppLocalizations.of(context);
    switch (response.outcome) {
      case RestoreOutcome.restored:
        context.pop(true);
      case RestoreOutcome.nothingFound:
        setState(() {
          _busy = false;
          _statusMessage = l.paywallRestoreNothing;
        });
      case RestoreOutcome.failed:
        setState(() {
          _busy = false;
          _statusMessage = l.paywallRestoreFailed;
        });
    }
  }

  String _planTitle(AppLocalizations l, PlanKind kind) => switch (kind) {
    PlanKind.weekly => l.paywallPlanWeekly,
    PlanKind.yearly => l.paywallPlanYearly,
    PlanKind.lifetime => l.paywallPlanLifetime,
  };

  String _planPriceLine(AppLocalizations l, PaywallPackage pkg) {
    final base = switch (pkg.kind) {
      PlanKind.weekly => l.paywallWeeklyPrice(pkg.priceString),
      PlanKind.yearly => l.paywallYearlyPrice(pkg.priceString),
      PlanKind.lifetime => l.paywallLifetimePrice(pkg.priceString),
    };
    if (!pkg.hasFreeTrial) return base;
    final days = pkg.trialDays;
    if (days != null) return l.paywallTrialDaysPrice(days, base);
    return l.paywallTrialGenericPrice(base);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final offering = _offering;

    final benefits = [
      l.paywallBenefitMoreScans(kProScansPerDay, kProScansPerMonth),
      l.paywallBenefitMacros,
    ];

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(l.paywallTitle),
        actions: [
          IconButton(
            tooltip: l.actionClose,
            icon: const Icon(Icons.close),
            onPressed: _busy ? null : () => context.pop(false),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l.paywallSubtitle, style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          for (final benefit in benefits)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.check_circle_outline,
                    size: 20,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(benefit)),
                ],
              ),
            ),
          const SizedBox(height: 16),
          if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            )
          else if (offering == null || offering.packages.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                // A build with an API key that got no plans was offline or
                // timed out (configuring or loading): offer Retry (FPX-04n,
                // FPX-04f). Only a build without a key is free-only.
                child: ref.read(revenueCatServiceProvider).hasApiKey
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l.paywallOffersLoadFailed),
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: _loadOffering,
                            child: Text(l.actionRetry),
                          ),
                        ],
                      )
                    : Text(l.paywallUnavailable),
              ),
            )
          else ...[
            for (final pkg in offering.packages)
              _PlanCard(
                key: ValueKey(pkg.id),
                title: _planTitle(l, pkg.kind),
                subtitle: _planPriceLine(l, pkg),
                selected: _selectedId == pkg.id,
                onTap: _busy
                    ? null
                    : () => setState(() => _selectedId = pkg.id),
              ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: const ButtonStyle(
                  minimumSize: WidgetStatePropertyAll(Size(0, 48)),
                ),
                onPressed: _busy || _selectedId == null ? null : _purchase,
                child: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(l.paywallContinue),
              ),
            ),
          ],
          if (_statusMessage != null) ...[
            const SizedBox(height: 12),
            Text(
              _statusMessage!,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Center(
            child: TextButton(
              onPressed: _busy ? null : _restore,
              child: Text(l.paywallRestore),
            ),
          ),
          const SizedBox(height: 8),
          Text(l.paywallAutoRenewNote, style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            alignment: WrapAlignment.center,
            children: [
              TextButton(
                onPressed: () => context.push('/privacy'),
                child: Text(l.paywallPrivacyPolicy),
              ),
              TextButton(
                onPressed: () => openManageSubscription(context, ref),
                child: Text(l.paywallManageSubscription),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: Card(
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: selected ? scheme.primary : scheme.outline,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 2),
                      Text(subtitle, style: theme.textTheme.bodyMedium),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
