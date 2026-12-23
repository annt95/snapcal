import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:snapcal/features/pro/data/revenuecat_service.dart';
import 'package:snapcal/features/pro/domain/entitlement.dart';
import 'package:snapcal/features/pro/domain/paywall_source.dart';

PricingPhase _freePhase(Period? period, {int? cycles = 1}) => PricingPhase(
  period,
  RecurrenceMode.finiteRecurring,
  cycles,
  const Price('Free', 0, 'USD'),
  OfferPaymentMode.freeTrial,
);

SubscriptionOption _option(String id, {PricingPhase? freePhase}) =>
    SubscriptionOption(
      'opt_$id',
      '$id:base',
      id,
      [?freePhase],
      const [],
      freePhase == null,
      null,
      false,
      null,
      freePhase,
      null,
      null,
      null,
    );

Package _pkg(
  String id,
  PackageType type,
  String price, {
  SubscriptionOption? defaultOption,
}) => Package(
  id,
  type,
  StoreProduct(id, 'desc', id, 1, price, 'USD', defaultOption: defaultOption),
  const PresentedOfferingContext('default', null, null),
);

Offerings _offerings({
  SubscriptionOption? weeklyOption,
  SubscriptionOption? yearlyOption,
}) {
  final weekly = _pkg(
    'weekly',
    PackageType.weekly,
    r'$1.99',
    defaultOption: weeklyOption,
  );
  final yearly = _pkg(
    'yearly',
    PackageType.annual,
    r'$19.99',
    defaultOption: yearlyOption,
  );
  final lifetime = _pkg('lifetime', PackageType.lifetime, r'$39.99');
  final offering = Offering(
    'default',
    'Default',
    const {},
    [weekly, yearly, lifetime],
    weekly: weekly,
    annual: yearly,
    lifetime: lifetime,
  );
  return Offerings({'default': offering}, current: offering);
}

CustomerInfo _customerInfo({required String requestDate}) {
  const entitlement = EntitlementInfo(
    kProEntitlementId,
    true,
    true,
    '2026-12-01T00:00:00Z',
    '2026-12-01T00:00:00Z',
    'snapcal_yearly',
    false,
    expirationDate: '2026-12-10T00:00:00Z',
  );
  return CustomerInfo(
    const EntitlementInfos(
      {kProEntitlementId: entitlement},
      {kProEntitlementId: entitlement},
    ),
    const {},
    const ['snapcal_yearly'],
    const ['snapcal_yearly'],
    const [],
    '2026-12-01T00:00:00Z',
    'rc_anon_1',
    const {},
    requestDate,
  );
}

CustomerInfo _proCustomerInfo({String? managementUrl}) {
  const entitlement = EntitlementInfo(
    kProEntitlementId,
    true,
    true,
    '2026-12-01T00:00:00Z',
    '2026-12-01T00:00:00Z',
    'snapcal_yearly',
    false,
  );
  return CustomerInfo(
    const EntitlementInfos(
      {kProEntitlementId: entitlement},
      {kProEntitlementId: entitlement},
    ),
    const {},
    const ['snapcal_yearly'],
    const ['snapcal_yearly'],
    const [],
    '2026-12-01T00:00:00Z',
    'rc_anon_1',
    const {},
    '2026-12-01T00:00:00Z',
    managementURL: managementUrl,
  );
}

CustomerInfo _freeCustomerInfo() => const CustomerInfo(
  EntitlementInfos({}, {}),
  {},
  [],
  [],
  [],
  '2026-12-01T00:00:00Z',
  'rc_anon_1',
  {},
  '2026-12-01T00:00:00Z',
);

PurchaseResult _noEntitlementPurchaseResult({bool inactivePro = false}) {
  final active = inactivePro
      ? const {
          kProEntitlementId: EntitlementInfo(
            kProEntitlementId,
            false,
            false,
            '2026-12-01T00:00:00Z',
            '2026-12-01T00:00:00Z',
            'snapcal_yearly',
            false,
          ),
        }
      : const <String, EntitlementInfo>{};
  final info = CustomerInfo(
    EntitlementInfos(active, active),
    const {},
    const ['snapcal_yearly'],
    const ['snapcal_yearly'],
    const [],
    '2026-12-01T00:00:00Z',
    'rc_anon_1',
    const {},
    '2026-12-01T00:00:00Z',
  );
  return PurchaseResult(
    info,
    const StoreTransaction('tx_1', 'snapcal_yearly', '2026-12-01T00:00:00Z'),
  );
}

PurchaseResult _proPurchaseResult() => PurchaseResult(
  _proCustomerInfo(),
  const StoreTransaction('tx_1', 'snapcal_yearly', '2026-12-01T00:00:00Z'),
);

void main() {
  group('RevenueCatService unconfigured / empty key (FR-ENT-01)', () {
    test(
      'empty API key stays unconfigured and all operations degrade cleanly',
      () async {
        final service = RevenueCatService(apiKey: '');
        await service.configure();
        expect(service.isConfigured, isFalse);
        expect(await service.fetchStatus(), isNull);
        expect(await service.currentOffering(), isNull);
        expect(
          (await service.purchase('yearly')).outcome,
          PurchaseOutcome.failed,
        );
        expect((await service.restore()).outcome, RestoreOutcome.failed);
      },
    );
  });

  group('RevenueCatService.ensureConfigured (FPX-04f)', () {
    test('empty key completes at once and never calls the SDK', () async {
      final service = RevenueCatService(
        apiKey: '',
        configureSdk: (_) async => fail('must not be called'),
      );
      expect(service.hasApiKey, isFalse);
      await service.ensureConfigured();
      expect(service.isConfigured, isFalse);
    });

    test(
      'configure is called once even with concurrent and repeated callers',
      () async {
        var calls = 0;
        final gate = Completer<void>();
        final service = RevenueCatService(
          apiKey: 'test_key',
          configureSdk: (_) {
            calls++;
            return gate.future;
          },
        );
        expect(service.hasApiKey, isTrue);
        expect(service.isConfigured, isFalse);

        final f1 = service.ensureConfigured();
        final f2 = service.ensureConfigured();
        final f3 = service.configure();
        expect(calls, 1);
        expect(service.isConfigured, isFalse);

        gate.complete();
        await Future.wait([f1, f2, f3]);
        expect(service.isConfigured, isTrue);

        await service.ensureConfigured();
        expect(calls, 1);
      },
    );

    test('timeout leaves free mode and a late success flips isConfigured and '
        'completes whenConfigured', () async {
      var calls = 0;
      final gate = Completer<void>();
      final service = RevenueCatService(
        apiKey: 'test_key',
        configureSdk: (_) {
          calls++;
          return gate.future;
        },
        configureTimeout: const Duration(milliseconds: 20),
        getOfferings: () async => _offerings(),
      );
      var notified = false;
      unawaited(service.whenConfigured.then((_) => notified = true));

      await service.ensureConfigured();
      expect(calls, 1);
      expect(service.isConfigured, isFalse);
      expect(notified, isFalse);
      expect(await service.currentOffering(), isNull);
      expect(calls, 1);

      gate.complete();
      await Future<void>.delayed(Duration.zero);
      expect(service.isConfigured, isTrue);
      expect(notified, isTrue);
      expect(await service.currentOffering(), isNotNull);
      expect(calls, 1);
    });

    test('sync configure throw clears memo so next ensureConfigured or '
        'currentOffering succeeds', () async {
      var calls = 0;
      final service = RevenueCatService(
        apiKey: 'test_key',
        configureSdk: (_) {
          calls++;
          if (calls == 1) throw StateError('sync');
          return Future<void>.value();
        },
        getOfferings: () async => _offerings(),
      );

      await service.ensureConfigured();
      expect(service.isConfigured, isFalse);
      expect(calls, 1);

      final offering = await service.currentOffering();
      expect(offering, isNotNull);
      expect(service.isConfigured, isTrue);
      expect(calls, 2);

      // Once configured, subsequent calls reuse the memo.
      await service.ensureConfigured();
      expect(calls, 2);
    });

    test('async configure throw clears memo so next call retries, while '
        'concurrent callers share one call', () async {
      var calls = 0;
      final firstGate = Completer<void>();
      final service = RevenueCatService(
        apiKey: 'test_key',
        configureSdk: (_) {
          calls++;
          if (calls == 1) return firstGate.future;
          return Future<void>.value();
        },
        getOfferings: () async => _offerings(),
      );

      final f1 = service.ensureConfigured();
      final f2 = service.ensureConfigured();
      expect(calls, 1);

      firstGate.completeError(PlatformException(code: 'init'));
      await Future.wait([f1, f2]);
      expect(service.isConfigured, isFalse);
      expect(calls, 1);

      final offering = await service.currentOffering();
      expect(offering, isNotNull);
      expect(service.isConfigured, isTrue);
      expect(calls, 2);

      await service.ensureConfigured();
      expect(calls, 2);
    });

    test('late configure error after timeout keeps memo while running, then '
        'clears it so Retry succeeds', () async {
      var calls = 0;
      final firstGate = Completer<void>();
      final service = RevenueCatService(
        apiKey: 'test_key',
        configureSdk: (_) {
          calls++;
          if (calls == 1) return firstGate.future;
          return Future<void>.value();
        },
        configureTimeout: const Duration(milliseconds: 20),
        getOfferings: () async => _offerings(),
      );

      await service.ensureConfigured();
      expect(service.isConfigured, isFalse);
      expect(calls, 1);

      // Still running in the background: do not start a second call yet.
      await service.ensureConfigured();
      expect(calls, 1);

      // Underlying call errors late: clears memo, never throws unhandled.
      firstGate.completeError(PlatformException(code: 'late'));
      await Future<void>.delayed(Duration.zero);
      expect(service.isConfigured, isFalse);

      // Next Retry tries configure again and succeeds.
      final offering = await service.currentOffering();
      expect(offering, isNotNull);
      expect(service.isConfigured, isTrue);
      expect(calls, 2);
    });

    test('fetchStatus, currentOffering, purchase and restore wait for '
        'ensureConfigured', () async {
      final gate = Completer<void>();
      final log = <String>[];
      final service = RevenueCatService(
        apiKey: 'test_key',
        configureSdk: (_) {
          log.add('configure');
          return gate.future;
        },
        getCustomerInfo: () async {
          log.add('customerInfo');
          return _proCustomerInfo();
        },
        getOfferings: () async {
          log.add('offerings');
          return _offerings();
        },
        restorePurchases: () async {
          log.add('restore');
          return _proCustomerInfo();
        },
      );

      final statusFuture = service.fetchStatus();
      final offeringFuture = service.currentOffering();
      final restoreFuture = service.restore();
      var purchaseDone = false;
      final purchaseFuture = service.purchase('yearly').then((res) {
        purchaseDone = true;
        return res;
      });

      await Future<void>.delayed(Duration.zero);
      expect(log, ['configure']);
      expect(purchaseDone, isFalse);

      gate.complete();
      final status = await statusFuture;
      final offering = await offeringFuture;
      final restore = await restoreFuture;
      await purchaseFuture;

      expect(purchaseDone, isTrue);
      expect(status?.status.isPro, isTrue);
      expect(offering, isNotNull);
      expect(restore.outcome, RestoreOutcome.restored);
      expect(log.first, 'configure');
      expect(log.where((e) => e == 'configure'), hasLength(1));
      expect(
        log,
        containsAll(['configure', 'customerInfo', 'offerings', 'restore']),
      );
    });

    test('the production configure timeout is 10 seconds', () {
      expect(kConfigureTimeout, const Duration(seconds: 10));
    });
  });

  group('RevenueCatService.currentOffering timeout (FPX-04n)', () {
    test('a hanging getOfferings gives up and returns null', () async {
      final service = RevenueCatService(
        apiKey: 'test',
        getOfferings: () => Completer<Offerings>().future,
        offeringsTimeout: const Duration(milliseconds: 20),
        configuredForTest: true,
      );
      final watch = Stopwatch()..start();
      expect(await service.currentOffering(), isNull);
      expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
    });

    test('a failing getOfferings returns null', () async {
      final service = RevenueCatService(
        apiKey: 'test',
        getOfferings: () async => throw PlatformException(code: 'network'),
        configuredForTest: true,
      );
      expect(await service.currentOffering(), isNull);
    });

    test('the production timeout is 8 seconds', () {
      expect(kOfferingsTimeout, const Duration(seconds: 8));
    });
  });

  group('RevenueCatService.mapPurchaseErrorCode (FR-PAY-03)', () {
    test('maps cancelled, pending, and failed errors accurately', () {
      expect(
        RevenueCatService.mapPurchaseErrorCode(
          PurchasesErrorCode.purchaseCancelledError,
        ),
        PurchaseOutcome.cancelled,
      );
      expect(
        RevenueCatService.mapPurchaseErrorCode(
          PurchasesErrorCode.paymentPendingError,
        ),
        PurchaseOutcome.pending,
      );
      for (final code in const [
        PurchasesErrorCode.purchaseNotAllowedError,
        PurchasesErrorCode.purchaseInvalidError,
        PurchasesErrorCode.productNotAvailableForPurchaseError,
      ]) {
        expect(
          RevenueCatService.mapPurchaseErrorCode(code),
          PurchaseOutcome.failed,
          reason: '$code',
        );
      }
    });

    test('FPX-04e: maps productAlreadyPurchasedError to alreadyOwned', () {
      expect(
        RevenueCatService.mapPurchaseErrorCode(
          PurchasesErrorCode.productAlreadyPurchasedError,
        ),
        PurchaseOutcome.alreadyOwned,
      );
    });

    test('FPX-04e: maps post-charge ambiguous errors to unconfirmed', () {
      for (final code in const [
        PurchasesErrorCode.networkError,
        PurchasesErrorCode.unknownError,
        PurchasesErrorCode.storeProblemError,
        PurchasesErrorCode.receiptAlreadyInUseError,
        PurchasesErrorCode.receiptInUseByOtherSubscriberError,
      ]) {
        expect(
          RevenueCatService.mapPurchaseErrorCode(code),
          PurchaseOutcome.unconfirmed,
          reason: '$code',
        );
      }
    });
  });

  group('RevenueCatService.purchase outcomes (FPX-04e)', () {
    test('productAlreadyPurchasedError returns alreadyOwned', () async {
      final service = RevenueCatService(
        apiKey: 'test',
        getOfferings: () async => _offerings(),
        purchasePackage: (_) async => throw PlatformException(
          code: '${PurchasesErrorCode.productAlreadyPurchasedError.index}',
        ),
        configuredForTest: true,
      );
      await service.currentOffering();
      final res = await service.purchase('lifetime');
      expect(res.outcome, PurchaseOutcome.alreadyOwned);
      expect(res.status, isNull);
    });

    test('purchase without pro entitlement returns noEntitlement', () async {
      final service = RevenueCatService(
        apiKey: 'test',
        getOfferings: () async => _offerings(),
        purchasePackage: (_) async => _noEntitlementPurchaseResult(),
        configuredForTest: true,
      );
      await service.currentOffering();
      final res = await service.purchase('yearly');
      expect(res.outcome, PurchaseOutcome.noEntitlement);
      expect(res.status?.isPro, isFalse);
    });

    test(
      'purchase with inactive pro entitlement returns noEntitlement',
      () async {
        final service = RevenueCatService(
          apiKey: 'test',
          getOfferings: () async => _offerings(),
          purchasePackage: (_) async =>
              _noEntitlementPurchaseResult(inactivePro: true),
          configuredForTest: true,
        );
        await service.currentOffering();
        final res = await service.purchase('yearly');
        expect(res.outcome, PurchaseOutcome.noEntitlement);
        expect(res.status?.isPro, isFalse);
      },
    );

    test(
      'ambiguous store and network PlatformExceptions return unconfirmed',
      () async {
        for (final code in const [
          PurchasesErrorCode.networkError,
          PurchasesErrorCode.unknownError,
          PurchasesErrorCode.storeProblemError,
          PurchasesErrorCode.receiptAlreadyInUseError,
          PurchasesErrorCode.receiptInUseByOtherSubscriberError,
        ]) {
          final service = RevenueCatService(
            apiKey: 'test',
            getOfferings: () async => _offerings(),
            purchasePackage: (_) async =>
                throw PlatformException(code: '${code.index}'),
            configuredForTest: true,
          );
          await service.currentOffering();
          final res = await service.purchase('yearly');
          expect(res.outcome, PurchaseOutcome.unconfirmed, reason: '$code');
          expect(res.status, isNull);
        }
      },
    );

    test(
      'unexpected non-PlatformException error in purchase returns unconfirmed',
      () async {
        final service = RevenueCatService(
          apiKey: 'test',
          getOfferings: () async => _offerings(),
          purchasePackage: (_) async => throw StateError('unexpected'),
          configuredForTest: true,
        );
        await service.currentOffering();
        final res = await service.purchase('yearly');
        expect(res.outcome, PurchaseOutcome.unconfirmed);
        expect(res.status, isNull);
      },
    );

    test('pre-charge PlatformExceptions return failed', () async {
      for (final code in const [
        PurchasesErrorCode.purchaseNotAllowedError,
        PurchasesErrorCode.purchaseInvalidError,
        PurchasesErrorCode.productNotAvailableForPurchaseError,
      ]) {
        final service = RevenueCatService(
          apiKey: 'test',
          getOfferings: () async => _offerings(),
          purchasePackage: (_) async =>
              throw PlatformException(code: '${code.index}'),
          configuredForTest: true,
        );
        await service.currentOffering();
        final res = await service.purchase('yearly');
        expect(res.outcome, PurchaseOutcome.failed, reason: '$code');
        expect(res.status, isNull);
      }
    });
  });

  group('PaywallOffering.defaultPackage (FR-PAY-01)', () {
    test('preselects yearly regardless of package ordering', () {
      const offering = PaywallOffering([
        PaywallPackage(
          id: 'lifetime',
          kind: PlanKind.lifetime,
          priceString: r'$39.99',
        ),
        PaywallPackage(
          id: 'weekly',
          kind: PlanKind.weekly,
          priceString: r'$1.99',
        ),
        PaywallPackage(
          id: 'yearly',
          kind: PlanKind.yearly,
          priceString: r'$19.99',
          trialDays: 3,
        ),
      ]);
      expect(offering.defaultPackage?.kind, PlanKind.yearly);
    });

    test(
      'falls back to first package when yearly is absent, or null when empty',
      () {
        const noYearly = PaywallOffering([
          PaywallPackage(
            id: 'weekly',
            kind: PlanKind.weekly,
            priceString: r'$1.99',
          ),
        ]);
        expect(noYearly.defaultPackage?.id, 'weekly');
        expect(const PaywallOffering([]).defaultPackage, isNull);
      },
    );
  });

  group('RevenueCatService.currentOffering trial (FPX-04d)', () {
    Future<PaywallOffering> load({
      SubscriptionOption? weeklyOption,
      SubscriptionOption? yearlyOption,
    }) async {
      final service = RevenueCatService(
        apiKey: 'test',
        getOfferings: () async =>
            _offerings(weeklyOption: weeklyOption, yearlyOption: yearlyOption),
        configuredForTest: true,
      );
      return (await service.currentOffering())!;
    }

    test('3-day free phase maps to trialDays = 3', () async {
      final offering = await load(
        yearlyOption: _option(
          'yearly',
          freePhase: _freePhase(const Period(PeriodUnit.day, 3, 'P3D')),
        ),
      );
      final yearly = offering.byKind(PlanKind.yearly)!;
      expect(yearly.hasFreeTrial, isTrue);
      expect(yearly.trialDays, 3);
    });

    test('1-week and multi-week free phases convert to days', () async {
      final oneWeek = await load(
        yearlyOption: _option(
          'yearly',
          freePhase: _freePhase(const Period(PeriodUnit.week, 1, 'P1W')),
        ),
      );
      expect(oneWeek.byKind(PlanKind.yearly)!.hasFreeTrial, isTrue);
      expect(oneWeek.byKind(PlanKind.yearly)!.trialDays, 7);

      final twoWeeks = await load(
        yearlyOption: _option(
          'yearly',
          freePhase: _freePhase(const Period(PeriodUnit.week, 2, 'P2W')),
        ),
      );
      expect(twoWeeks.byKind(PlanKind.yearly)!.hasFreeTrial, isTrue);
      expect(twoWeeks.byKind(PlanKind.yearly)!.trialDays, 14);
    });

    test('multiplies by billingCycleCount when > 1', () async {
      final sixDays = await load(
        yearlyOption: _option(
          'yearly',
          freePhase: _freePhase(
            const Period(PeriodUnit.day, 3, 'P3D'),
            cycles: 2,
          ),
        ),
      );
      expect(sixDays.byKind(PlanKind.yearly)!.trialDays, 6);

      final twoWeeks = await load(
        yearlyOption: _option(
          'yearly',
          freePhase: _freePhase(
            const Period(PeriodUnit.week, 1, 'P1W'),
            cycles: 2,
          ),
        ),
      );
      expect(twoWeeks.byKind(PlanKind.yearly)!.trialDays, 14);

      for (final cycles in <int?>[null, 0, 1, -1]) {
        final single = await load(
          yearlyOption: _option(
            'yearly',
            freePhase: _freePhase(
              const Period(PeriodUnit.day, 3, 'P3D'),
              cycles: cycles,
            ),
          ),
        );
        expect(
          single.byKind(PlanKind.yearly)!.trialDays,
          3,
          reason: 'cycles=$cycles',
        );
      }
    });

    test('no free phase produces no trial even on yearly', () async {
      final noOption = await load();
      final yearlyNoOpt = noOption.byKind(PlanKind.yearly)!;
      expect(yearlyNoOpt.hasFreeTrial, isFalse);
      expect(yearlyNoOpt.trialDays, isNull);

      final baseOnly = await load(yearlyOption: _option('yearly'));
      final yearlyBase = baseOnly.byKind(PlanKind.yearly)!;
      expect(yearlyBase.hasFreeTrial, isFalse);
      expect(yearlyBase.trialDays, isNull);
    });

    test('month, year, unknown or empty period uses generic trial', () async {
      for (final period in <Period?>[
        const Period(PeriodUnit.month, 1, 'P1M'),
        const Period(PeriodUnit.year, 1, 'P1Y'),
        const Period(PeriodUnit.unknown, 1, ''),
        const Period(PeriodUnit.day, 0, 'P0D'),
        null,
      ]) {
        final offering = await load(
          yearlyOption: _option('yearly', freePhase: _freePhase(period)),
        );
        final yearly = offering.byKind(PlanKind.yearly)!;
        expect(yearly.hasFreeTrial, isTrue, reason: '$period');
        expect(yearly.trialDays, isNull, reason: '$period');
      }
    });

    test('reads freePhase for every plan, not only yearly', () async {
      final offering = await load(
        weeklyOption: _option(
          'weekly',
          freePhase: _freePhase(const Period(PeriodUnit.week, 1, 'P1W')),
        ),
        yearlyOption: _option('yearly'),
      );
      final weekly = offering.byKind(PlanKind.weekly)!;
      expect(weekly.hasFreeTrial, isTrue);
      expect(weekly.trialDays, 7);

      final yearly = offering.byKind(PlanKind.yearly)!;
      expect(yearly.hasFreeTrial, isFalse);
      expect(yearly.trialDays, isNull);

      final lifetime = offering.byKind(PlanKind.lifetime)!;
      expect(lifetime.hasFreeTrial, isFalse);
      expect(lifetime.trialDays, isNull);
    });

    test('PaywallPackage equality and hashCode include trial fields', () {
      const noTrial = PaywallPackage(
        id: 'yearly',
        kind: PlanKind.yearly,
        priceString: r'$19.99',
      );
      const threeDay = PaywallPackage(
        id: 'yearly',
        kind: PlanKind.yearly,
        priceString: r'$19.99',
        trialDays: 3,
      );
      const sevenDay = PaywallPackage(
        id: 'yearly',
        kind: PlanKind.yearly,
        priceString: r'$19.99',
        trialDays: 7,
      );
      const genericTrial = PaywallPackage(
        id: 'yearly',
        kind: PlanKind.yearly,
        priceString: r'$19.99',
        hasFreeTrial: true,
      );
      expect(threeDay.hasFreeTrial, isTrue);
      expect(threeDay, isNot(equals(noTrial)));
      expect(threeDay, isNot(equals(sevenDay)));
      expect(threeDay, isNot(equals(genericTrial)));
      expect(genericTrial, isNot(equals(noTrial)));
      expect(
        threeDay,
        const PaywallPackage(
          id: 'yearly',
          kind: PlanKind.yearly,
          priceString: r'$19.99',
          hasFreeTrial: true,
          trialDays: 3,
        ),
      );
      expect(
        threeDay.hashCode,
        const PaywallPackage(
          id: 'yearly',
          kind: PlanKind.yearly,
          priceString: r'$19.99',
          hasFreeTrial: true,
          trialDays: 3,
        ).hashCode,
      );
    });
  });

  group('RevenueCatService.trackPaywallImpression (FR-TRK-02)', () {
    test(
      'AC3: unconfigured service never calls the platform and does not throw',
      () async {
        final service = RevenueCatService(
          apiKey: '',
          trackImpression: (_) async => fail('must not be called'),
        );
        await service.trackPaywallImpression(PaywallSource.home);
        expect(await service.currentOffering(), isNull);
        await service.trackPaywallImpression(PaywallSource.home);
      },
    );

    test(
      'AC2: no impression before an offering loaded, or after a failed load',
      () async {
        final calls = <CustomPaywallImpressionParams>[];
        final service = RevenueCatService(
          apiKey: 'test',
          getOfferings: () async => throw PlatformException(code: 'network'),
          trackImpression: (p) async => calls.add(p),
          configuredForTest: true,
        );
        await service.trackPaywallImpression(PaywallSource.home);
        expect(await service.currentOffering(), isNull);
        await service.trackPaywallImpression(PaywallSource.home);
        expect(calls, isEmpty);
      },
    );

    test(
      'AC1: sends paywallId pro_v1:<wire> and the loaded Offering',
      () async {
        final offerings = _offerings();
        final calls = <CustomPaywallImpressionParams>[];
        final service = RevenueCatService(
          apiKey: 'test',
          getOfferings: () async => offerings,
          trackImpression: (p) async => calls.add(p),
          configuredForTest: true,
        );
        expect(await service.currentOffering(), isNotNull);
        await service.trackPaywallImpression(PaywallSource.scanLimit);
        await service.trackPaywallImpression(PaywallSource.unknown);
        expect(calls, hasLength(2));
        expect(calls[0].paywallId, 'pro_v1:scan_limit');
        expect(identical(calls[0].offering, offerings.current), isTrue);
        // The deprecated id is never sent (FR-TRK-06 AC1).
        // ignore: deprecated_member_use
        expect(calls[0].offeringId, isNull);
        expect(calls[1].paywallId, 'pro_v1:unknown');
      },
    );

    test('AC4: a throwing platform call is swallowed', () async {
      final service = RevenueCatService(
        apiKey: 'test',
        getOfferings: () async => _offerings(),
        trackImpression: (_) async => throw PlatformException(code: 'native'),
        configuredForTest: true,
      );
      await service.currentOffering();
      await service.trackPaywallImpression(PaywallSource.home);
    });

    test('AC2: a later failed reload clears the cached offering', () async {
      var fail = false;
      final calls = <CustomPaywallImpressionParams>[];
      final service = RevenueCatService(
        apiKey: 'test',
        getOfferings: () async =>
            fail ? throw PlatformException(code: 'network') : _offerings(),
        trackImpression: (p) async => calls.add(p),
        configuredForTest: true,
      );
      expect(await service.currentOffering(), isNotNull);
      fail = true;
      expect(await service.currentOffering(), isNull);
      await service.trackPaywallImpression(PaywallSource.home);
      expect(calls, isEmpty);
    });

    test('AC2: a reload with no current offering clears the cache', () async {
      var empty = false;
      final calls = <CustomPaywallImpressionParams>[];
      final service = RevenueCatService(
        apiKey: 'test',
        getOfferings: () async => empty ? const Offerings({}) : _offerings(),
        trackImpression: (p) async => calls.add(p),
        configuredForTest: true,
      );
      await service.currentOffering();
      empty = true;
      expect(await service.currentOffering(), isNull);
      await service.trackPaywallImpression(PaywallSource.home);
      expect(calls, isEmpty);
    });
  });

  group('RevenueCatService.purchase source attribute (FR-TRK-04)', () {
    test(
      'AC1: sets {paywall_source: <wire>} once, before the purchase call',
      () async {
        final log = <String>[];
        final attrs = <Map<String, String>>[];
        final service = RevenueCatService(
          apiKey: 'test',
          getOfferings: () async => _offerings(),
          setAttributes: (attributes) async {
            log.add('setAttributes');
            attrs.add(attributes);
          },
          purchasePackage: (_) async {
            log.add('purchase');
            return _proPurchaseResult();
          },
          configuredForTest: true,
        );
        await service.currentOffering();
        final res = await service.purchase(
          'yearly',
          source: PaywallSource.scanLimit,
        );
        expect(res.outcome, PurchaseOutcome.purchased);
        expect(log, ['setAttributes', 'purchase']);
        expect(attrs, [
          {kPaywallSourceAttributeKey: 'scan_limit'},
        ]);
      },
    );

    test('AC1: source null sets nothing', () async {
      final attrs = <Map<String, String>>[];
      final service = RevenueCatService(
        apiKey: 'test',
        getOfferings: () async => _offerings(),
        setAttributes: (attributes) async => attrs.add(attributes),
        purchasePackage: (_) async => _proPurchaseResult(),
        configuredForTest: true,
      );
      await service.currentOffering();
      final res = await service.purchase('yearly');
      expect(res.outcome, PurchaseOutcome.purchased);
      expect(attrs, isEmpty);
    });

    test('AC2: the key is a single constant without a dollar sign', () {
      expect(kPaywallSourceAttributeKey, 'paywall_source');
      expect(kPaywallSourceAttributeKey.startsWith(r'$'), isFalse);
    });

    test('AC3: a throwing or hanging setAttributes never blocks or fails the '
        'purchase', () async {
      final cases = <Future<void> Function(Map<String, String>)>[
        (_) => throw StateError('sync'),
        (_) async => throw PlatformException(code: 'native'),
        (_) => Completer<void>().future,
      ];
      for (final setAttributes in cases) {
        final service = RevenueCatService(
          apiKey: 'test',
          getOfferings: () async => _offerings(),
          setAttributes: setAttributes,
          purchasePackage: (_) async => _proPurchaseResult(),
          configuredForTest: true,
        );
        await service.currentOffering();
        final res = await service.purchase(
          'yearly',
          source: PaywallSource.home,
        );
        expect(res.outcome, PurchaseOutcome.purchased);
      }
      // Flush the microtask queue so any unhandled async error surfaces here.
      await Future<void>.delayed(Duration.zero);
    });

    test('AC1: unconfigured or unknown package sets nothing', () async {
      final unconfigured = RevenueCatService(
        apiKey: '',
        setAttributes: (_) async => fail('must not be called'),
        purchasePackage: (_) async => fail('must not be called'),
      );
      expect(
        (await unconfigured.purchase(
          'yearly',
          source: PaywallSource.home,
        )).outcome,
        PurchaseOutcome.failed,
      );

      final configured = RevenueCatService(
        apiKey: 'test',
        getOfferings: () async => _offerings(),
        setAttributes: (_) async => fail('must not be called'),
        purchasePackage: (_) async => fail('must not be called'),
        configuredForTest: true,
      );
      // Before any offering is loaded: package is unknown.
      expect(
        (await configured.purchase(
          'yearly',
          source: PaywallSource.home,
        )).outcome,
        PurchaseOutcome.failed,
      );
      await configured.currentOffering();
      // Loaded offering, unknown package id.
      expect(
        (await configured.purchase(
          'does_not_exist',
          source: PaywallSource.home,
        )).outcome,
        PurchaseOutcome.failed,
      );
    });

    test(
      'AC1: a cancelled or failed purchase still records the source',
      () async {
        final cancelledAttrs = <Map<String, String>>[];
        final cancelledService = RevenueCatService(
          apiKey: 'test',
          getOfferings: () async => _offerings(),
          setAttributes: (attributes) async => cancelledAttrs.add(attributes),
          purchasePackage: (_) async => throw PlatformException(
            code: '${PurchasesErrorCode.purchaseCancelledError.index}',
          ),
          configuredForTest: true,
        );
        await cancelledService.currentOffering();
        final cancelled = await cancelledService.purchase(
          'yearly',
          source: PaywallSource.settings,
        );
        expect(cancelled.outcome, PurchaseOutcome.cancelled);
        expect(cancelledAttrs, [
          {kPaywallSourceAttributeKey: 'settings'},
        ]);

        final failedAttrs = <Map<String, String>>[];
        final failedService = RevenueCatService(
          apiKey: 'test',
          getOfferings: () async => _offerings(),
          setAttributes: (attributes) async => failedAttrs.add(attributes),
          purchasePackage: (_) async => throw StateError('store'),
          configuredForTest: true,
        );
        await failedService.currentOffering();
        final failed = await failedService.purchase(
          'yearly',
          source: PaywallSource.home,
        );
        expect(failed.outcome, PurchaseOutcome.unconfirmed);
        expect(failedAttrs, [
          {kPaywallSourceAttributeKey: 'home'},
        ]);
      },
    );

    test('AC1: a second attempt overwrites with the new source', () async {
      final attrs = <Map<String, String>>[];
      final service = RevenueCatService(
        apiKey: 'test',
        getOfferings: () async => _offerings(),
        setAttributes: (attributes) async => attrs.add(attributes),
        purchasePackage: (_) async => _proPurchaseResult(),
        configuredForTest: true,
      );
      await service.currentOffering();
      await service.purchase('yearly', source: PaywallSource.scanLimit);
      await service.purchase('yearly', source: PaywallSource.home);
      expect(attrs, [
        {kPaywallSourceAttributeKey: 'scan_limit'},
        {kPaywallSourceAttributeKey: 'home'},
      ]);
    });
  });

  group('RevenueCatService status listener (FPX-04c)', () {
    test('empty API key never registers or removes a SDK listener', () {
      final service = RevenueCatService(
        apiKey: '',
        addCustomerInfoUpdateListener: (_) => fail('must not be called'),
        removeCustomerInfoUpdateListener: (_) => fail('must not be called'),
      );
      void listener(StatusSnapshot _) {}
      service.addStatusListener(listener);
      service.removeStatusListener(listener);
    });

    test('maps CustomerInfo through _snapshotFrom, ignores duplicate adds, and '
        'unregisters the exact SDK callback', () {
      final registered = <CustomerInfoUpdateListener>[];
      final removed = <CustomerInfoUpdateListener>[];
      final requestDate = DateTime.utc(2026, 12, 1);
      final service = RevenueCatService(
        apiKey: 'test',
        configuredForTest: true,
        addCustomerInfoUpdateListener: registered.add,
        removeCustomerInfoUpdateListener: removed.add,
      );

      final received = <StatusSnapshot>[];
      void listener(StatusSnapshot s) => received.add(s);

      service.addStatusListener(listener);
      service.addStatusListener(listener);
      expect(registered, hasLength(1));

      registered.single(
        _proCustomerInfo(
          managementUrl: 'https://play.google.com/store/account/subscriptions',
        ),
      );
      registered.single(_freeCustomerInfo());

      expect(received, hasLength(2));
      expect(received[0].status.isPro, isTrue);
      expect(received[0].status.planId, 'snapcal_yearly');
      expect(received[0].status.checkedAt, requestDate);
      expect(
        received[0].managementUrl,
        'https://play.google.com/store/account/subscriptions',
      );
      expect(received[1].status.isPro, isFalse);
      expect(received[1].status.checkedAt, requestDate);

      service.removeStatusListener(listener);
      service.removeStatusListener(listener);
      expect(removed, hasLength(1));
      expect(identical(removed.single, registered.single), isTrue);
    });

    test('listener added before configure attaches only after ensureConfigured '
        'succeeds (including late after timeout)', () async {
      final gate = Completer<void>();
      final registered = <CustomerInfoUpdateListener>[];
      final service = RevenueCatService(
        apiKey: 'test_key',
        configureSdk: (_) => gate.future,
        configureTimeout: const Duration(milliseconds: 20),
        addCustomerInfoUpdateListener: registered.add,
        removeCustomerInfoUpdateListener: registered.remove,
      );

      final received = <StatusSnapshot>[];
      void listener(StatusSnapshot s) => received.add(s);

      service.addStatusListener(listener);
      expect(registered, isEmpty);

      await service.ensureConfigured();
      expect(service.isConfigured, isFalse);
      expect(registered, isEmpty);

      gate.complete();
      await Future<void>.delayed(Duration.zero);
      expect(service.isConfigured, isTrue);
      expect(registered, hasLength(1));

      registered.single(_proCustomerInfo());
      expect(received, hasLength(1));
      expect(received.single.status.isPro, isTrue);

      service.removeStatusListener(listener);
      expect(registered, isEmpty);
    });

    test(
      'listener removed before configure succeeds is never registered',
      () async {
        final gate = Completer<void>();
        final service = RevenueCatService(
          apiKey: 'test_key',
          configureSdk: (_) => gate.future,
          addCustomerInfoUpdateListener: (_) => fail('must not be called'),
          removeCustomerInfoUpdateListener: (_) => fail('must not be called'),
        );

        void listener(StatusSnapshot _) {}
        service.addStatusListener(listener);
        service.removeStatusListener(listener);

        final init = service.ensureConfigured();
        gate.complete();
        await init;
        expect(service.isConfigured, isTrue);
      },
    );

    test(
      'a throwing listener callback is caught and never escapes into the SDK',
      () {
        final registered = <CustomerInfoUpdateListener>[];
        final service = RevenueCatService(
          apiKey: 'test',
          configuredForTest: true,
          addCustomerInfoUpdateListener: registered.add,
          removeCustomerInfoUpdateListener: registered.remove,
        );

        service.addStatusListener((_) => throw StateError('listener boom'));
        expect(registered, hasLength(1));
        expect(() => registered.single(_proCustomerInfo()), returnsNormally);
      },
    );
  });

  group('RevenueCatService.fetchStatus timeout (FPX-04c)', () {
    test('a hanging getCustomerInfo gives up and returns null', () async {
      final service = RevenueCatService(
        apiKey: 'test',
        getCustomerInfo: () => Completer<CustomerInfo>().future,
        fetchStatusTimeout: const Duration(milliseconds: 20),
        configuredForTest: true,
      );
      final watch = Stopwatch()..start();
      expect(await service.fetchStatus(), isNull);
      expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
    });

    test('a failing getCustomerInfo returns null', () async {
      final service = RevenueCatService(
        apiKey: 'test',
        getCustomerInfo: () async => throw PlatformException(code: 'network'),
        configuredForTest: true,
      );
      expect(await service.fetchStatus(), isNull);
    });

    test('the production fetchStatus timeout is 10 seconds', () {
      expect(kFetchStatusTimeout, const Duration(seconds: 10));
    });
  });

  group('RevenueCatService.fetchStatus requestDate (FPX-04k)', () {
    test('uses CustomerInfo.requestDate (UTC) as checkedAt', () async {
      final service = RevenueCatService(
        apiKey: 'test',
        getCustomerInfo: () async =>
            _customerInfo(requestDate: '2026-12-01T07:00:00+07:00'),
        configuredForTest: true,
      );
      final snapshot = await service.fetchStatus();
      expect(snapshot, isNotNull);
      expect(snapshot!.status.isPro, isTrue);
      expect(snapshot.status.checkedAt, DateTime.utc(2026, 12, 1));
    });

    for (final bad in ['', 'not-a-date']) {
      test('unparsable requestDate "$bad" uses epoch (never newer)', () async {
        final service = RevenueCatService(
          apiKey: 'test',
          getCustomerInfo: () async => _customerInfo(requestDate: bad),
          configuredForTest: true,
        );
        final snapshot = await service.fetchStatus();
        expect(snapshot, isNotNull);
        expect(snapshot!.status.checkedAt, DateTime.utc(1970));
      });
    }

    test(
      'purchase and restore carry CustomerInfo.requestDate (UTC) as checkedAt',
      () async {
        final service = RevenueCatService(
          apiKey: 'test',
          getOfferings: () async => _offerings(),
          purchasePackage: (_) async => PurchaseResult(
            _customerInfo(requestDate: '2026-12-02T07:00:00+07:00'),
            const StoreTransaction(
              'tx_1',
              'snapcal_yearly',
              '2026-12-02T00:00:00Z',
            ),
          ),
          restorePurchases: () async =>
              _customerInfo(requestDate: '2026-12-03T07:00:00+07:00'),
          configuredForTest: true,
        );
        await service.currentOffering();
        final purchase = await service.purchase('yearly');
        expect(purchase.outcome, PurchaseOutcome.purchased);
        expect(purchase.status?.checkedAt, DateTime.utc(2026, 12, 2));

        final restore = await service.restore();
        expect(restore.outcome, RestoreOutcome.restored);
        expect(restore.status?.checkedAt, DateTime.utc(2026, 12, 3));
      },
    );
  });

  group('RevenueCatService.appUserId', () {
    RevenueCatService service(
      Future<String> Function() read, {
      bool configured = true,
    }) => RevenueCatService(
      apiKey: '',
      configuredForTest: configured,
      getAppUserId: read,
    );

    test('returns the SDK ID, or null when there is none to trust', () async {
      expect(await service(() async => 'abc').appUserId(), 'abc');
      expect(await service(() async => '').appUserId(), isNull);
      expect(
        await service(
          () async => throw PlatformException(code: 'x'),
        ).appUserId(),
        isNull,
      );
      expect(
        await service(() async => 'abc', configured: false).appUserId(),
        isNull,
      );
    });
  });
}
