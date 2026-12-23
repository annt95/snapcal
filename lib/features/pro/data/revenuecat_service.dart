import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:snapcal/features/pro/domain/entitlement.dart';
import 'package:snapcal/features/pro/domain/paywall_source.dart';

/// Public RevenueCat Android SDK key supplied via `--dart-define=RC_ANDROID_KEY=...`.
/// Empty by default: the app runs cleanly in free mode without a key.
const kRevenueCatAndroidKey = String.fromEnvironment('RC_ANDROID_KEY');

/// Build version supplied via `--dart-define=APP_VERSION=...` (fallback for
/// `package_info_plus`, which is not an approved dependency).
const kAppVersion = String.fromEnvironment('APP_VERSION', defaultValue: 'dev');

/// Offline with an empty SDK cache, `getOfferings()` can hang for tens of
/// seconds; the paywall gives up after this and offers Retry (FPX-04n).
const kOfferingsTimeout = Duration(seconds: 8);

/// Upper bound on `Purchases.configure()` at startup so a stalled SDK init
/// never leaves callers waiting forever (FPX-04f).
const kConfigureTimeout = Duration(seconds: 10);

/// Upper bound on `Purchases.getCustomerInfo()` so a stalled SDK fetch never
/// keeps a refresh in flight forever (FPX-04c).
const kFetchStatusTimeout = Duration(seconds: 10);

enum PlanKind { weekly, yearly, lifetime }

/// One purchasable plan shown on the paywall; [priceString] and trial terms
/// always come from Google Play via RevenueCat and are never hardcoded
/// (FR-ENT-01, FPX-04d).
class PaywallPackage {
  const PaywallPackage({
    required this.id,
    required this.kind,
    required this.priceString,
    bool? hasFreeTrial,
    this.trialDays,
  }) : assert(trialDays == null || trialDays > 0),
       assert(hasFreeTrial != false || trialDays == null),
       hasFreeTrial = hasFreeTrial ?? (trialDays != null);

  final String id;
  final PlanKind kind;
  final String priceString;

  /// Whether the store's default option includes a free trial phase.
  final bool hasFreeTrial;

  /// Length of the free trial in days when the store gives days or weeks;
  /// `null` when there is no free trial or when the trial period is in months
  /// or years (the UI then shows a generic trial label).
  final int? trialDays;

  @override
  bool operator ==(Object other) =>
      other is PaywallPackage &&
      other.id == id &&
      other.kind == kind &&
      other.priceString == priceString &&
      other.hasFreeTrial == hasFreeTrial &&
      other.trialDays == trialDays;

  @override
  int get hashCode =>
      Object.hash(id, kind, priceString, hasFreeTrial, trialDays);
}

class PaywallOffering {
  const PaywallOffering(this.packages);

  final List<PaywallPackage> packages;

  PaywallPackage? byKind(PlanKind kind) {
    for (final p in packages) {
      if (p.kind == kind) return p;
    }
    return null;
  }

  /// Yearly is preselected whenever present (FR-PAY-01), else the first plan.
  PaywallPackage? get defaultPackage =>
      byKind(PlanKind.yearly) ?? (packages.isEmpty ? null : packages.first);
}

class StatusSnapshot {
  const StatusSnapshot({required this.status, this.managementUrl});

  final ProStatus status;
  final String? managementUrl;
}

enum PurchaseOutcome {
  purchased,
  cancelled,
  pending,
  alreadyOwned,
  noEntitlement,
  unconfirmed,
  failed,
}

class PurchaseResponse {
  const PurchaseResponse({
    required this.outcome,
    this.status,
    this.managementUrl,
  });

  final PurchaseOutcome outcome;
  final ProStatus? status;
  final String? managementUrl;
}

enum RestoreOutcome { restored, nothingFound, failed }

class RestoreResponse {
  const RestoreResponse({
    required this.outcome,
    this.status,
    this.managementUrl,
  });

  final RestoreOutcome outcome;
  final ProStatus? status;
  final String? managementUrl;
}

/// The only file in the app that imports `package:purchases_flutter/`
/// (enforced by `architecture_test.dart`).
class RevenueCatService {
  RevenueCatService({
    String apiKey = kRevenueCatAndroidKey,
    @visibleForTesting
    Future<void> Function(PurchasesConfiguration)? configureSdk,
    @visibleForTesting Duration configureTimeout = kConfigureTimeout,
    @visibleForTesting Future<CustomerInfo> Function()? getCustomerInfo,
    @visibleForTesting Future<String> Function()? getAppUserId,
    @visibleForTesting Duration fetchStatusTimeout = kFetchStatusTimeout,
    @visibleForTesting Future<Offerings> Function()? getOfferings,
    @visibleForTesting Duration offeringsTimeout = kOfferingsTimeout,
    // Lets tests reach the configured code paths without the platform channel.
    @visibleForTesting bool configuredForTest = false,
    @visibleForTesting
    Future<void> Function(CustomPaywallImpressionParams params)?
    trackImpression,
    @visibleForTesting
    Future<void> Function(Map<String, String>)? setAttributes,
    @visibleForTesting
    Future<PurchaseResult> Function(PurchaseParams)? purchasePackage,
    @visibleForTesting Future<CustomerInfo> Function()? restorePurchases,
    @visibleForTesting
    void Function(CustomerInfoUpdateListener)? addCustomerInfoUpdateListener,
    @visibleForTesting
    void Function(CustomerInfoUpdateListener)? removeCustomerInfoUpdateListener,
  }) : _apiKey = apiKey,
       _configured = configuredForTest,
       _configureSdk = configureSdk ?? Purchases.configure,
       _configureTimeout = configureTimeout,
       _getCustomerInfo = getCustomerInfo ?? Purchases.getCustomerInfo,
       _fetchStatusTimeout = fetchStatusTimeout,
       _getAppUserId = getAppUserId ?? (() => Purchases.appUserID),
       _getOfferings = getOfferings ?? Purchases.getOfferings,
       _offeringsTimeout = offeringsTimeout,
       _trackImpression =
           trackImpression ??
           ((p) => Purchases.trackCustomPaywallImpression(params: p)),
       _setAttributes = setAttributes ?? Purchases.setAttributes,
       _purchasePackage = purchasePackage ?? Purchases.purchase,
       _restorePurchases = restorePurchases ?? Purchases.restorePurchases,
       _addCustomerInfoUpdateListener =
           addCustomerInfoUpdateListener ??
           Purchases.addCustomerInfoUpdateListener,
       _removeCustomerInfoUpdateListener =
           removeCustomerInfoUpdateListener ??
           Purchases.removeCustomerInfoUpdateListener {
    if (_configured) _configuredCompleter.complete();
  }

  final String _apiKey;
  final Future<void> Function(PurchasesConfiguration) _configureSdk;
  final Duration _configureTimeout;
  final Future<CustomerInfo> Function() _getCustomerInfo;
  final Duration _fetchStatusTimeout;
  final Future<String> Function() _getAppUserId;
  final Future<Offerings> Function() _getOfferings;
  final Duration _offeringsTimeout;
  final Future<void> Function(CustomPaywallImpressionParams) _trackImpression;
  final Future<void> Function(Map<String, String>) _setAttributes;
  final Future<PurchaseResult> Function(PurchaseParams) _purchasePackage;
  final Future<CustomerInfo> Function() _restorePurchases;
  final void Function(CustomerInfoUpdateListener)
  _addCustomerInfoUpdateListener;
  final void Function(CustomerInfoUpdateListener)
  _removeCustomerInfoUpdateListener;

  bool _configured;
  Future<void>? _configureFuture;
  final Completer<void> _configuredCompleter = Completer<void>();
  final Map<String, Package> _packages = {};
  final Map<void Function(StatusSnapshot), CustomerInfoUpdateListener?>
  _statusListeners = {};

  /// The raw offering behind [_packages]; the impression names it.
  Offering? _rcOffering;

  /// Whether an API key was supplied at build time. False means a free-only
  /// build; true means purchases are enabled even while [ensureConfigured] is
  /// still running or timed out (FPX-04f).
  bool get hasApiKey => _apiKey.isNotEmpty;

  bool get isConfigured => _configured;

  /// Completes once RevenueCat has been configured, including when a slow SDK
  /// init finishes after [kConfigureTimeout] (FPX-04f). Never completes with
  /// an error.
  Future<void> get whenConfigured => _configuredCompleter.future;

  /// Configures RevenueCat once per process when an API key was supplied at
  /// build time (FPX-04f). Concurrent callers share one in-flight call. Never
  /// throws: an empty key, timeout ([kConfigureTimeout]), or platform error
  /// leaves the app in free mode for that call. On error (sync, async, or late
  /// after timeout), the memo is cleared so a later call (e.g. Retry) tries
  /// again; while a timed-out call is still running the memo is kept, and a
  /// late success flips [isConfigured] and completes [whenConfigured].
  Future<void> ensureConfigured() {
    if (_configured || _apiKey.isEmpty) return Future<void>.value();
    final existing = _configureFuture;
    if (existing != null) return existing;

    final Future<void> call;
    try {
      call = _configureSdk(PurchasesConfiguration(_apiKey));
    } catch (_) {
      return Future<void>.value();
    }

    late final Future<void> attempt;
    // Listen directly on the SDK call so a late success after timeout still
    // flips `_configured` and notifies `whenConfigured`, while an async or
    // late error clears the memo (never unhandled) so Retry can try again.
    final tracked = call.then<void>(
      (_) {
        _configured = true;
        if (!_configuredCompleter.isCompleted) {
          _configuredCompleter.complete();
        }
        _attachPendingListeners();
      },
      onError: (Object _) {
        if (identical(_configureFuture, attempt)) {
          _configureFuture = null;
        }
      },
    );
    attempt = _awaitConfigure(tracked);
    _configureFuture = attempt;
    return attempt;
  }

  Future<void> _awaitConfigure(Future<void> tracked) async {
    try {
      await tracked.timeout(_configureTimeout);
    } on TimeoutException {
      // Stay in free mode for this call; keep the memo while the underlying
      // SDK call is still running so we never double-configure. `tracked`
      // handles late success or clears the memo on late error.
    }
  }

  /// Thin alias for [ensureConfigured].
  Future<void> configure() => ensureConfigured();

  /// Subscribes [listener] to RevenueCat CustomerInfo updates mapped through
  /// [_snapshotFrom] (FPX-04c). Never registers with the SDK until
  /// [ensureConfigured] succeeds; a listener added earlier attaches as soon as
  /// configuration completes (unless removed first). Duplicate registrations of
  /// the same [listener] are ignored.
  void addStatusListener(void Function(StatusSnapshot) listener) {
    if (_statusListeners.containsKey(listener)) return;
    if (!_configured) {
      if (_apiKey.isEmpty) return;
      _statusListeners[listener] = null;
      return;
    }
    _attachListener(listener);
  }

  /// Unsubscribes [listener] from RevenueCat CustomerInfo updates (FPX-04c).
  /// Safe to call even if [listener] was never registered or already removed.
  void removeStatusListener(void Function(StatusSnapshot) listener) {
    final sdkListener = _statusListeners.remove(listener);
    if (sdkListener != null) {
      _removeCustomerInfoUpdateListener(sdkListener);
    }
  }

  void _attachListener(void Function(StatusSnapshot) listener) {
    void sdkListener(CustomerInfo info) {
      try {
        listener(_snapshotFrom(info));
      } catch (_) {}
    }

    _statusListeners[listener] = sdkListener;
    _addCustomerInfoUpdateListener(sdkListener);
  }

  void _attachPendingListeners() {
    final pending = [
      for (final entry in _statusListeners.entries)
        if (entry.value == null) entry.key,
    ];
    for (final listener in pending) {
      if (_statusListeners.containsKey(listener) &&
          _statusListeners[listener] == null) {
        _attachListener(listener);
      }
    }
  }

  /// Fetches CustomerInfo. Returns `null` when unconfigured, slower than
  /// [kFetchStatusTimeout] (FPX-04c), or the SDK call throws; the caller then
  /// re-applies the offline rule to its cache (FR-ENT-02). Note: when offline,
  /// the SDK may return its cached CustomerInfo with an older `requestDate`.
  Future<StatusSnapshot?> fetchStatus() async {
    await ensureConfigured();
    if (!_configured) return null;
    try {
      final info = await _getCustomerInfo().timeout(_fetchStatusTimeout);
      return _snapshotFrom(info);
    } catch (_) {
      return null;
    }
  }

  /// The RevenueCat app user ID the proxy looks the entitlement up by, or
  /// `null` when unconfigured or unreadable. Never log it.
  Future<String?> appUserId() async {
    await ensureConfigured();
    if (!_configured) return null;
    try {
      final id = await _getAppUserId().timeout(_fetchStatusTimeout);
      return id.isEmpty ? null : id;
    } catch (_) {
      return null;
    }
  }

  /// Fetches the current RevenueCat Offering. Returns `null` when unconfigured,
  /// offline, slower than [kOfferingsTimeout] (FPX-04n), or no offering is
  /// configured.
  Future<PaywallOffering?> currentOffering() async {
    await ensureConfigured();
    if (!_configured) return null;
    try {
      final offerings = await _getOfferings().timeout(_offeringsTimeout);
      final current = offerings.current;
      if (current == null) {
        _rcOffering = null;
        return null;
      }

      _packages.clear();
      _rcOffering = current;
      final mapped = <PaywallPackage>[];
      void addIfPresent(Package? pkg, PlanKind kind) {
        if (pkg == null) return;
        _packages[pkg.identifier] = pkg;
        final freePhase = pkg.storeProduct.defaultOption?.freePhase;
        mapped.add(
          PaywallPackage(
            id: pkg.identifier,
            kind: kind,
            priceString: pkg.storeProduct.priceString,
            hasFreeTrial: freePhase != null,
            trialDays: freePhase == null ? null : _trialDaysFrom(freePhase),
          ),
        );
      }

      addIfPresent(current.weekly, PlanKind.weekly);
      addIfPresent(current.annual, PlanKind.yearly);
      addIfPresent(current.lifetime, PlanKind.lifetime);
      if (mapped.isEmpty) {
        _rcOffering = null;
        return null;
      }
      return PaywallOffering(mapped);
    } catch (_) {
      _rcOffering = null;
      return null;
    }
  }

  /// Returns the trial length in days when [freePhase] is expressed in days or
  /// weeks; returns `null` for month/year/unknown or invalid periods so the UI
  /// falls back to a generic trial label (FPX-04d).
  static int? _trialDaysFrom(PricingPhase freePhase) {
    final period = freePhase.billingPeriod;
    if (period == null || period.value <= 0) return null;
    final rawCycles = freePhase.billingCycleCount;
    final cycles = rawCycles != null && rawCycles > 1 ? rawCycles : 1;
    return switch (period.unit) {
      PeriodUnit.day => period.value * cycles,
      PeriodUnit.week => period.value * 7 * cycles,
      PeriodUnit.month || PeriodUnit.year || PeriodUnit.unknown => null,
    };
  }

  /// Records one custom paywall impression (FR-TRK-02). Never throws; a no-op
  /// when unconfigured or when no offering is loaded. Callers do not await it
  /// on the UI path.
  Future<void> trackPaywallImpression(PaywallSource source) async {
    final offering = _rcOffering;
    if (!_configured || offering == null) return;
    try {
      await _trackImpression(
        CustomPaywallImpressionParams(
          paywallId: paywallIdFor(source),
          offering: offering,
        ),
      );
    } catch (_) {}
  }

  Future<PurchaseResponse> purchase(
    String packageId, {
    PaywallSource? source,
  }) async {
    await ensureConfigured();
    if (!_configured) {
      return const PurchaseResponse(outcome: PurchaseOutcome.failed);
    }
    final pkg = _packages[packageId];
    if (pkg == null) {
      return const PurchaseResponse(outcome: PurchaseOutcome.failed);
    }
    if (source != null) _recordPurchaseSource(source);
    try {
      final result = await _purchasePackage(PurchaseParams.package(pkg));
      final snapshot = _snapshotFrom(result.customerInfo);
      return PurchaseResponse(
        outcome: snapshot.status.isPro
            ? PurchaseOutcome.purchased
            : PurchaseOutcome.noEntitlement,
        status: snapshot.status,
        managementUrl: snapshot.managementUrl,
      );
    } on PlatformException catch (e) {
      return PurchaseResponse(
        outcome: mapPurchaseErrorCode(PurchasesErrorHelper.getErrorCode(e)),
      );
    } catch (_) {
      return const PurchaseResponse(outcome: PurchaseOutcome.unconfirmed);
    }
  }

  /// Fire-and-forget (FR-TRK-04 AC3): channel calls reach the native side in
  /// order, so this lands before the purchase without being awaited.
  void _recordPurchaseSource(PaywallSource source) {
    try {
      final call = _setAttributes({kPaywallSourceAttributeKey: source.wire});
      unawaited(call.then<void>((_) {}, onError: (Object _) {}));
    } catch (_) {}
  }

  /// Maps a RevenueCat SDK error code to our UI outcome (FR-PAY-03, FPX-04e).
  static PurchaseOutcome mapPurchaseErrorCode(PurchasesErrorCode code) =>
      switch (code) {
        PurchasesErrorCode.purchaseCancelledError => PurchaseOutcome.cancelled,
        PurchasesErrorCode.paymentPendingError => PurchaseOutcome.pending,
        PurchasesErrorCode.productAlreadyPurchasedError =>
          PurchaseOutcome.alreadyOwned,
        PurchasesErrorCode.networkError ||
        PurchasesErrorCode.unknownError ||
        PurchasesErrorCode.storeProblemError ||
        PurchasesErrorCode.receiptAlreadyInUseError ||
        PurchasesErrorCode.receiptInUseByOtherSubscriberError =>
          PurchaseOutcome.unconfirmed,
        _ => PurchaseOutcome.failed,
      };

  Future<RestoreResponse> restore() async {
    await ensureConfigured();
    if (!_configured) {
      return const RestoreResponse(outcome: RestoreOutcome.failed);
    }
    try {
      final info = await _restorePurchases();
      final snapshot = _snapshotFrom(info);
      return RestoreResponse(
        outcome: snapshot.status.isPro
            ? RestoreOutcome.restored
            : RestoreOutcome.nothingFound,
        status: snapshot.status,
        managementUrl: snapshot.managementUrl,
      );
    } catch (_) {
      return const RestoreResponse(outcome: RestoreOutcome.failed);
    }
  }

  StatusSnapshot _snapshotFrom(CustomerInfo info) {
    final entitlement = info.entitlements.active[kProEntitlementId];
    final checkedAt =
        DateTime.tryParse(info.requestDate)?.toUtc() ?? DateTime.utc(1970);
    return StatusSnapshot(
      status: proStatusFromEntitlement(
        isActive: entitlement != null && entitlement.isActive,
        expirationDate: entitlement?.expirationDate,
        productIdentifier: entitlement?.productIdentifier,
        willRenew: entitlement?.willRenew ?? false,
        checkedAt: checkedAt,
      ),
      managementUrl: info.managementURL,
    );
  }
}

/// Maps the `pro` entitlement fields RevenueCat returns to a [ProStatus].
///
/// A missing [expirationDate] means lifetime. An expiry that is present but
/// cannot be parsed fails closed (free), so it never turns into
/// `expiresAt: null`, which the offline rule reads as lifetime (FPX-04l).
ProStatus proStatusFromEntitlement({
  required bool isActive,
  required String? expirationDate,
  required String? productIdentifier,
  required bool willRenew,
  required DateTime checkedAt,
}) {
  final expiresAt = expirationDate == null
      ? null
      : DateTime.tryParse(expirationDate)?.toUtc();
  final unreadableExpiry = expirationDate != null && expiresAt == null;
  return ProStatus(
    isPro: isActive && !unreadableExpiry,
    expiresAt: expiresAt,
    checkedAt: checkedAt.toUtc(),
    planId: productIdentifier,
    willRenew: willRenew,
  );
}

final revenueCatServiceProvider = Provider<RevenueCatService>(
  (ref) => RevenueCatService(),
);
