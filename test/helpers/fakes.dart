import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snapcal/app.dart';
import 'package:snapcal/core/platform/document_saver.dart';
import 'package:snapcal/core/platform/picker_service.dart';
import 'package:snapcal/core/platform/url_opener.dart';
import 'package:snapcal/core/killable_isolate.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/features/capture/data/photo_prep_service.dart';
import 'package:snapcal/features/capture/domain/prepared_photo.dart';
import 'package:snapcal/features/estimate/domain/estimate_failure.dart';
import 'package:snapcal/features/estimate/domain/estimate_parser.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/domain/meal_estimator.dart';
import 'package:snapcal/features/estimate/presentation/estimate_providers.dart';
import 'package:snapcal/features/meal_log/data/favourites_store.dart';
import 'package:snapcal/features/meal_log/data/meal_log_store.dart';
import 'package:snapcal/features/meal_log/domain/favourite.dart';
import 'package:snapcal/features/meal_log/domain/meal_entry.dart';
import 'package:snapcal/features/meal_log/presentation/favourites_controller.dart';
import 'package:snapcal/features/meal_log/presentation/meal_log_controller.dart';
import 'package:snapcal/features/pro/data/revenuecat_service.dart';
import 'package:snapcal/features/pro/domain/entitlement.dart';
import 'package:snapcal/features/pro/domain/paywall_source.dart';
import 'package:snapcal/features/pro/presentation/paywall_screen.dart';
import 'package:snapcal/l10n/app_localizations.dart';

class FakePickerService implements PickerService {
  String? result;

  /// Sources asked for, in call order.
  final sources = <MealPhotoSource>[];

  @override
  Future<String?> pickMealPhoto(MealPhotoSource source) async {
    sources.add(source);
    return result;
  }
}

/// A valid 1x1 JPEG, so `Image.memory` in widget tests has real bytes.
final Uint8List kTinyJpeg = base64Decode(
  '/9j/4AAQSkZJRgABAQEASABIAAD/2wBDAP//////////////////////////////////////'
  '////////////////////////////////////////////////////wgALCAABAAEBAREA/8QA'
  'FBABAAAAAAAAAAAAAAAAAAAAAP/aAAgBAQABPxA=',
);

/// Returns a fixed tiny photo, or throws [failure], without any isolate.
class FakePhotoPrepService implements PhotoPrepService {
  PhotoPrepFailure? failure;

  /// Thrown as-is when set (e.g. a worker that died).
  Object? error;

  /// Waits until the token is cancelled, then throws [CancelledException].
  bool hold = false;
  CancelToken? lastToken;

  /// Paths passed to [prepare], in call order.
  final paths = <String>[];

  @override
  Future<PreparedPhoto> prepare(String path, {CancelToken? token}) async {
    paths.add(path);
    lastToken = token;
    if (hold) {
      final completer = Completer<void>();
      token!.onCancel(completer.complete);
      await completer.future;
      throw const CancelledException();
    }
    final e = error;
    if (e != null) throw e;
    final f = failure;
    if (f != null) throw PhotoPrepException(f);
    return PreparedPhoto(jpeg: kTinyJpeg, width: 1, height: 1);
  }
}

/// A [MealEstimator] the test steers: instant success by default, a chosen
/// failure, or a call that waits until [gate] completes.
class ScriptedMealEstimator implements MealEstimator {
  ScriptedMealEstimator({this.failure, this.gate});

  /// Thrown instead of returning, when set.
  EstimateFailureKind? failure;

  /// When set, each call waits for it first.
  Completer<void>? gate;

  /// Photos passed to [estimate], in call order.
  final photos = <PreparedPhoto>[];

  /// The `contract/estimate/ok_pho.json` meal.
  static MealEstimate meal() =>
      (parseEstimateResponse(
                File('contract/estimate/ok_pho.json').readAsStringSync(),
              )
              as EstimateSuccess)
          .estimate;

  @override
  Future<MealEstimate> estimate(
    PreparedPhoto photo, {
    required String locale,
    CancelToken? cancel,
  }) async {
    photos.add(photo);
    await gate?.future;
    final f = failure;
    if (f != null) throw EstimateFailure(f);
    return meal();
  }
}

/// A [MealLogStore] in memory. Widget tests run in fake time, where the real
/// store's file futures never complete; its file behaviour has its own tests.
class FakeMealLogStore implements MealLogStore {
  final entries = <MealEntry>[];

  /// Thrown by writes when set.
  Object? writeError;

  /// What [all] says about the log being whole.
  bool complete = true;

  /// Makes the next [month] or [all] call throw, once.
  bool failNextRead = false;

  @override
  Directory get root => throw UnimplementedError();

  @override
  Future<List<MealEntry>> month(String yyyyMm) async {
    if (failNextRead) {
      failNextRead = false;
      throw const FileSystemException('read failed');
    }
    return _month(yyyyMm);
  }

  @override
  Future<({List<MealEntry> entries, bool complete})> all() async {
    if (failNextRead) {
      failNextRead = false;
      throw const FileSystemException('read failed');
    }
    return (entries: [...entries], complete: complete);
  }

  List<MealEntry> _month(String yyyyMm) => [
    for (final e in entries)
      if (monthOfDateKey(e.dateKey) == yyyyMm) e,
  ];

  @override
  Future<void> upsert(MealEntry entry) async {
    final error = writeError;
    if (error != null) throw error;
    entries
      ..removeWhere((e) => e.id == entry.id)
      ..add(entry);
  }

  @override
  Future<void> delete(String id, String yyyyMm) async {
    final error = writeError;
    if (error != null) throw error;
    entries.removeWhere(
      (e) => e.id == id && monthOfDateKey(e.dateKey) == yyyyMm,
    );
  }
}

/// A [FavouritesStore] in memory, for the same reason as [FakeMealLogStore].
class FakeFavouritesStore implements FavouritesStore {
  final favourites = <Favourite>[];

  /// Thrown by writes when set.
  Object? writeError;

  @override
  Directory get root => throw UnimplementedError();

  /// Thrown by [list] when set.
  Object? listError;

  @override
  Future<List<Favourite>> list() async {
    final error = listError;
    if (error != null) throw error;
    return [...favourites];
  }

  @override
  Future<void> add(Favourite favourite) async {
    final error = writeError;
    if (error != null) throw error;
    if (favourites.length >= kMaxFavourites) {
      throw const FavouritesFullException();
    }
    favourites.add(favourite);
  }

  @override
  Future<void> rename(String id, String name) async {
    final error = writeError;
    if (error != null) throw error;
    final i = favourites.indexWhere((f) => f.id == id);
    if (i >= 0) favourites[i] = favourites[i].renamed(name);
  }

  @override
  Future<void> remove(String id) async {
    final error = writeError;
    if (error != null) throw error;
    favourites.removeWhere((f) => f.id == id);
  }
}

class FakeUrlOpener implements UrlOpener {
  final openedUrls = <String>[];
  bool result = true;

  @override
  Future<bool> openUrl(String url) async {
    openedUrls.add(url);
    return result;
  }
}

/// Records what would be saved instead of opening the system screen.
class FakeDocumentSaver implements DocumentSaver {
  final saved = <({String name, String mimeType, String text})>[];
  SaveDocumentResult result = SaveDocumentResult.saved;

  /// When set, a save waits for it, like a "save as" screen left open.
  Completer<void>? gate;

  @override
  Future<SaveDocumentResult> save({
    required String name,
    required String mimeType,
    required String text,
  }) async {
    saved.add((name: name, mimeType: mimeType, text: text));
    await gate?.future;
    return result;
  }
}

/// Stands in for RevenueCat without touching the platform channel.
class FakeRevenueCatService implements RevenueCatService {
  FakeRevenueCatService({
    this.configured = false,
    bool? hasApiKey,
    this.offering,
    this.statusSnapshot,
    this.configureGate,
  }) : _hasApiKey = hasApiKey {
    if (configured) _configuredCompleter.complete();
  }

  bool configured;
  final bool? _hasApiKey;
  PaywallOffering? offering;
  StatusSnapshot? statusSnapshot;

  /// When set, [ensureConfigured] waits for it; a `true` result flips
  /// [configured] to true, `false` leaves it false (timeout or error).
  Completer<bool>? configureGate;

  /// When set, [fetchStatus] awaits this future instead of returning
  /// [statusSnapshot] immediately (FPX-04c).
  Completer<StatusSnapshot?>? fetchGate;
  PurchaseResponse purchaseResponse = const PurchaseResponse(
    outcome: PurchaseOutcome.purchased,
  );
  RestoreResponse restoreResponse = const RestoreResponse(
    outcome: RestoreOutcome.nothingFound,
  );

  /// What [appUserId] answers when configured.
  String? userId;

  @override
  Future<String?> appUserId() async => configured ? userId : null;

  int ensureConfiguredCalls = 0;
  int fetchCalls = 0;
  int offeringCalls = 0;
  int addListenerCalls = 0;
  int removeListenerCalls = 0;
  final purchasedIds = <String>[];
  final purchaseSources = <PaywallSource?>[];
  int restoreCalls = 0;

  /// Sources passed to [trackPaywallImpression], in call order.
  final impressions = <PaywallSource>[];

  /// When set, an impression is recorded and then hangs on this future.
  Completer<void>? impressionGate;

  /// When set, an impression is recorded and then throws this.
  Object? impressionError;

  Future<void>? _configureFuture;
  final Completer<void> _configuredCompleter = Completer<void>();
  final List<void Function(StatusSnapshot)> _statusListeners = [];

  /// Number of active status listeners currently registered (FPX-04c).
  int get statusListenerCount => _statusListeners.length;

  @override
  bool get hasApiKey => _hasApiKey ?? (configured || configureGate != null);

  @override
  bool get isConfigured => configured;

  @override
  Future<void> get whenConfigured {
    if (configured && !_configuredCompleter.isCompleted) {
      _configuredCompleter.complete();
    }
    return _configuredCompleter.future;
  }

  /// Marks the fake configured and completes [whenConfigured], simulating a
  /// slow SDK `configure` call finishing after [kConfigureTimeout] (FPX-04f).
  void markConfiguredLate() {
    configured = true;
    if (!_configuredCompleter.isCompleted) {
      _configuredCompleter.complete();
    }
  }

  @override
  Future<void> ensureConfigured() {
    ensureConfiguredCalls++;
    if (configured || !hasApiKey) return Future<void>.value();
    final gate = configureGate;
    if (gate == null) return Future<void>.value();
    return _configureFuture ??= gate.future.then((ok) {
      if (ok) {
        configured = true;
        if (!_configuredCompleter.isCompleted) {
          _configuredCompleter.complete();
        }
      } else {
        _configureFuture = null;
      }
    });
  }

  @override
  Future<void> configure() => ensureConfigured();

  @override
  void addStatusListener(void Function(StatusSnapshot) listener) {
    addListenerCalls++;
    if (!configured) return;
    if (!_statusListeners.contains(listener)) {
      _statusListeners.add(listener);
    }
  }

  @override
  void removeStatusListener(void Function(StatusSnapshot) listener) {
    removeListenerCalls++;
    _statusListeners.remove(listener);
  }

  /// Delivers [snapshot] to all active status listeners (FPX-04c).
  void emitStatus(StatusSnapshot snapshot) {
    for (final listener in List<void Function(StatusSnapshot)>.of(
      _statusListeners,
    )) {
      listener(snapshot);
    }
  }

  @override
  Future<StatusSnapshot?> fetchStatus() async {
    await ensureConfigured();
    fetchCalls++;
    if (!configured) return null;
    final gate = fetchGate;
    if (gate != null) return gate.future;
    return statusSnapshot;
  }

  @override
  Future<PaywallOffering?> currentOffering() async {
    await ensureConfigured();
    offeringCalls++;
    // Like the real service: no key, no offering.
    if (!configured) return null;
    return offering;
  }

  @override
  Future<PurchaseResponse> purchase(
    String packageId, {
    PaywallSource? source,
  }) async {
    await ensureConfigured();
    purchasedIds.add(packageId);
    purchaseSources.add(source);
    return purchaseResponse;
  }

  @override
  Future<RestoreResponse> restore() async {
    await ensureConfigured();
    restoreCalls++;
    return restoreResponse;
  }

  @override
  Future<void> trackPaywallImpression(PaywallSource source) async {
    if (!configured) return;
    impressions.add(source);
    final error = impressionError;
    if (error != null) throw error;
    final gate = impressionGate;
    if (gate != null) await gate.future;
  }
}

/// Standard 3-plan test offering with Play-formatted price strings.
PaywallOffering testOffering() => const PaywallOffering([
  PaywallPackage(id: 'weekly', kind: PlanKind.weekly, priceString: r'$1.99'),
  PaywallPackage(
    id: 'yearly',
    kind: PlanKind.yearly,
    priceString: r'$19.99',
    trialDays: 3,
  ),
  PaywallPackage(
    id: 'lifetime',
    kind: PlanKind.lifetime,
    priceString: r'$39.99',
  ),
]);

Future<SharedPreferences> freshPrefs([Map<String, Object> values = const {}]) {
  SharedPreferences.setMockInitialValues(values);
  return SharedPreferences.getInstance();
}

/// Prefs holding a cached lifetime Pro status, plus [values].
Future<SharedPreferences> proPrefs([Map<String, Object> values = const {}]) =>
    freshPrefs({
      ...values,
      kProStatusKey: ProStatus(
        isPro: true,
        checkedAt: DateTime.utc(2026, 11, 28),
      ).toJsonString(),
    });

/// Onboarding already done (adult, current version, no target).
const onboardedValues = <String, Object>{
  kAgeGateKey: kAgeGateAdult,
  kOnboardingVersionKey: kOnboardingVersion,
};

Future<SharedPreferences> _defaultPrefs({
  required bool isPro,
  required bool onboarded,
}) {
  final values = <String, Object>{if (onboarded) ...onboardedValues};
  if (isPro) {
    values[kProStatusKey] = ProStatus(
      isPro: true,
      checkedAt: DateTime.utc(2026, 11, 28),
      planId: 'snapcal_yearly',
      willRenew: true,
    ).toJsonString();
  }
  return freshPrefs(values);
}

/// Pumps the whole app (real router) with fakes in place of every platform service.
Future<void> pumpApp(
  WidgetTester tester, {
  FakePickerService? picker,
  FakePhotoPrepService? photoPrep,
  FakeRevenueCatService? revenueCat,
  FakeUrlOpener? urlOpener,
  MealEstimator? estimator,
  FakeMealLogStore? mealLog,
  FakeFavouritesStore? favourites,
  SharedPreferences? prefs,
  bool isPro = false,
  bool onboarded = true,
  List<Override> overrides = const [],
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  Brightness brightness = Brightness.light,
}) async {
  final preferences =
      prefs ?? await _defaultPrefs(isPro: isPro, onboarded: onboarded);
  // Prefs the test built itself get the onboarding answers too, unless the
  // test asked for a fresh install.
  if (prefs != null &&
      onboarded &&
      prefs.getInt(kOnboardingVersionKey) == null) {
    for (final e in onboardedValues.entries) {
      final v = e.value;
      if (v is int) await prefs.setInt(e.key, v);
      if (v is String) await prefs.setString(e.key, v);
    }
  }
  _configureView(
    tester,
    locale: locale,
    textScale: textScale,
    brightness: brightness,
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        pickerServiceProvider.overrideWithValue(picker ?? FakePickerService()),
        photoPrepServiceProvider.overrideWithValue(
          photoPrep ?? FakePhotoPrepService(),
        ),
        revenueCatServiceProvider.overrideWithValue(
          revenueCat ?? FakeRevenueCatService(),
        ),
        urlOpenerProvider.overrideWithValue(urlOpener ?? FakeUrlOpener()),
        mealEstimatorProvider.overrideWithValue(
          estimator ?? ScriptedMealEstimator(),
        ),
        mealLogStoreProvider.overrideWithValue(mealLog ?? FakeMealLogStore()),
        favouritesStoreProvider.overrideWithValue(
          favourites ?? FakeFavouritesStore(),
        ),
        sharedPreferencesProvider.overrideWithValue(preferences),
        ...overrides,
      ],
      child: const SnapCalApp(),
    ),
  );
  await tester.pump();
}

/// Asserts that exactly one Pro screen is open and that it was opened from
/// [source] (FR-TRK-03).
void expectPaywallFrom(WidgetTester tester, PaywallSource source) {
  expect(find.byType(PaywallScreen), findsOneWidget);
  expect(
    tester.widget<PaywallScreen>(find.byType(PaywallScreen)).source,
    source,
  );
}

/// Pumps one screen on its own (no router), with the localisation delegates.
Future<void> pumpScreen(
  WidgetTester tester,
  Widget screen, {
  FakePickerService? picker,
  FakePhotoPrepService? photoPrep,
  FakeRevenueCatService? revenueCat,
  FakeUrlOpener? urlOpener,
  MealEstimator? estimator,
  FakeMealLogStore? mealLog,
  FakeFavouritesStore? favourites,
  SharedPreferences? prefs,
  bool isPro = false,
  List<Override> overrides = const [],
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  Brightness brightness = Brightness.light,
}) async {
  final preferences =
      prefs ?? await _defaultPrefs(isPro: isPro, onboarded: false);
  _configureView(
    tester,
    locale: locale,
    textScale: textScale,
    brightness: brightness,
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        pickerServiceProvider.overrideWithValue(picker ?? FakePickerService()),
        photoPrepServiceProvider.overrideWithValue(
          photoPrep ?? FakePhotoPrepService(),
        ),
        revenueCatServiceProvider.overrideWithValue(
          revenueCat ?? FakeRevenueCatService(),
        ),
        urlOpenerProvider.overrideWithValue(urlOpener ?? FakeUrlOpener()),
        mealEstimatorProvider.overrideWithValue(
          estimator ?? ScriptedMealEstimator(),
        ),
        mealLogStoreProvider.overrideWithValue(mealLog ?? FakeMealLogStore()),
        favouritesStoreProvider.overrideWithValue(
          favourites ?? FakeFavouritesStore(),
        ),
        sharedPreferencesProvider.overrideWithValue(preferences),
        ...overrides,
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        home: screen,
      ),
    ),
  );
  await tester.pump();
}

/// A phone-sized view, so overflow shows up the way it would on a device.
/// Taps a Home app bar action: [direct] when it is on the bar, else the item
/// called [label] in the menu the bar collapses into at large text.
Future<void> tapHomeAction(
  WidgetTester tester,
  Finder direct,
  String label,
) async {
  final menu = find.byType(PopupMenuButton<VoidCallback>);
  if (menu.evaluate().isEmpty) {
    await tester.tap(direct);
  } else {
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
  }
  await tester.pumpAndSettle();
}

void _configureView(
  WidgetTester tester, {
  required Locale locale,
  required double textScale,
  required Brightness brightness,
}) {
  tester.view.physicalSize = const Size(360, 780);
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.localesTestValue = [locale];
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.platformDispatcher.clearAllTestValues();
  });
}
