import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/features/capture/domain/prepared_photo.dart';
import 'package:snapcal/core/killable_isolate.dart';
import 'package:snapcal/features/estimate/domain/estimate_failure.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/presentation/meal_result_screen.dart';
import 'package:snapcal/features/home/presentation/home_screen.dart';
import 'package:snapcal/features/pro/domain/free_limits.dart';
import 'package:snapcal/features/pro/domain/paywall_source.dart';
import 'package:snapcal/features/pro/presentation/paywall_screen.dart';
import 'package:snapcal/features/pro/presentation/pro_controller.dart';
import 'package:snapcal/l10n/app_localizations.dart';

import '../../../helpers/fakes.dart';

PreparedPhoto newPhoto() => PreparedPhoto(jpeg: kTinyJpeg, width: 1, height: 1);

Future<void> pumpResult(
  WidgetTester tester, {
  ScriptedMealEstimator? estimator,
  List<Override> overrides = const [],
  SharedPreferences? prefs,
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  PreparedPhoto? photo,
}) async {
  await pumpScreen(
    tester,
    MealResultScreen(photo: photo ?? newPhoto()),
    estimator: estimator,
    overrides: overrides,
    prefs: prefs,
    locale: locale,
    textScale: textScale,
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('shows the Estimate label, ranges and the disclaimer', (
    tester,
  ) async {
    await pumpResult(tester);
    expect(find.text('Estimate'), findsOneWidget);
    // Total kcal: [390,590] + [150,230] = 540–820.
    expect(find.text('540–820 kcal'), findsOneWidget);
    expect(find.text('Phở bò'), findsOneWidget);
    expect(find.text('390–590 kcal'), findsOneWidget);
    expect(find.textContaining('Protein 27–41 g'), findsOneWidget);
    expect(find.textContaining('Carbs'), findsOneWidget);
    expect(find.textContaining('Fat'), findsOneWidget);
    expect(find.text('Estimates only. Not medical advice.'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('a tall photo leaves room for the result', (tester) async {
    final tall = PreparedPhoto(
      jpeg: img.encodeJpg(img.Image(width: 30, height: 90)),
      width: 30,
      height: 90,
    );
    await pumpResult(tester, photo: tall);
    // Zero high, so "offstage", until it is decoded, which needs real time.
    final photo = find.byType(Image, skipOffstage: false);
    await tester.runAsync(
      () => precacheImage(
        tester.widget<Image>(photo).image,
        tester.element(photo),
      ),
    );
    await tester.pump();
    final screen = tester.getSize(find.byType(MealResultScreen));
    expect(tester.getSize(photo).height, screen.height * 0.4);
    expect(find.text('540–820 kcal').hitTestable(), findsOneWidget);
  });

  // (screen, photo width, photo height, shown height). Null photo size: bytes
  // that are no image, so the fallback shows.
  for (final (screen, width, height, shown) in const [
    // Wider than tall: its own height, under the cap.
    (Size(360, 640), 90, 30, 328 / 3),
    // Landscape phone: 40% of 360.
    (Size(740, 360), 30, 90, 144.0),
    (Size(640, 320), null, null, 128.0),
  ]) {
    testWidgets(
      'photo ${width}x$height on $screen is $shown high, large text',
      (tester) async {
        final photo = PreparedPhoto(
          jpeg: width == null
              ? Uint8List.fromList([1, 2, 3])
              : img.encodeJpg(img.Image(width: width, height: height!)),
          width: width ?? 1,
          height: height ?? 1,
        );
        await pumpResult(tester, photo: photo, textScale: 2.0);
        tester.view.physicalSize = screen;
        tester.view.devicePixelRatio = 1;
        await tester.pumpAndSettle();
        final image = find.byType(Image, skipOffstage: false);
        await tester.runAsync(
          () => precacheImage(
            tester.widget<Image>(image).image,
            tester.element(image),
            onError: (_, _) {},
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.getSize(find.byType(ClipRRect).first).height,
          moreOrLessEquals(shown, epsilon: 0.01),
        );
        expect(
          find.byIcon(Icons.broken_image_outlined),
          width == null ? findsOneWidget : findsNothing,
        );
        // The estimate is at least a scroll away, with nothing overflowing.
        await tester.scrollUntilVisible(find.text('540–820 kcal'), 100);
        expect(tester.takeException(), isNull);
      },
    );
  }

  // The edit cards make the result taller than the default test screen.
  Future<void> tallScreen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pump();
  }

  testWidgets('tapping Large updates the total and the item', (tester) async {
    await pumpResult(tester);
    await tallScreen(tester);
    await tester.tap(find.text('Large').first);
    await tester.pump();
    // Only the first item (Pho) changes: 390-590 (widened) x1.25 =
    // 487.5-737.5 -> 480-740; Quay stays 150-230; total 630-970.
    expect(find.text('480–740 kcal'), findsOneWidget);
    expect(find.text('630–970 kcal'), findsOneWidget);
    expect(find.text('Undo changes'), findsOneWidget);
    await tester.tap(find.text('Undo changes'));
    await tester.pump();
    expect(find.text('540–820 kcal'), findsOneWidget);
    expect(find.text('Undo changes'), findsNothing);
  });

  testWidgets('Small scales down and Regular goes back', (tester) async {
    await pumpResult(tester);
    await tallScreen(tester);
    await tester.tap(find.text('Small').first);
    await tester.pump();
    // Pho 390-590 x0.75 -> 290-450; Quay unchanged; total 440-680.
    expect(find.text('440–680 kcal'), findsOneWidget);
    await tester.tap(find.text('Regular').first);
    await tester.pump();
    expect(find.text('540–820 kcal'), findsOneWidget);
  });

  testWidgets('removing an item updates the total; the last cannot go', (
    tester,
  ) async {
    await pumpResult(tester);
    await tallScreen(tester);
    await tester.tap(find.text('Remove').first);
    await tester.pump();
    expect(find.text('Phở bò'), findsNothing);
    expect(find.text('Quẩy'), findsOneWidget);
    // Total equals the one remaining item, so the range shows twice.
    expect(find.text('150–230 kcal'), findsNWidgets(2));
    final remove = tester.widget<TextButton>(
      find.ancestor(of: find.text('Remove'), matching: find.byType(TextButton)),
    );
    expect(remove.onPressed, isNull);
  });

  testWidgets('renaming an item keeps its numbers', (tester) async {
    await pumpResult(tester);
    await tallScreen(tester);
    await tester.tap(find.text('Rename').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Phở gà');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Phở gà'), findsOneWidget);
    expect(find.text('Phở bò'), findsNothing);
    expect(find.text('390–590 kcal'), findsOneWidget);
  });

  testWidgets('typing grams scales from the model guess', (tester) async {
    await pumpResult(tester);
    await tallScreen(tester);
    await tester.tap(find.text('Set grams').first);
    await tester.pumpAndSettle();
    // Pho guess is 320-480 g after widening (mid 400): 200 g is half.
    await tester.enterText(find.byType(TextField), '200');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('190–300 kcal'), findsOneWidget);
  });

  testWidgets(
    'Set grams starts pre-filled, and empty when numbers are hidden',
    (tester) async {
      String fieldText() =>
          tester.widget<TextField>(find.byType(TextField)).controller!.text;

      await pumpResult(tester);
      await tallScreen(tester);
      await tester.tap(find.text('Set grams').first);
      await tester.pumpAndSettle();
      expect(fieldText(), '400');

      await tester.pumpWidget(const SizedBox());
      await pumpResult(
        tester,
        prefs: await freshPrefs({kHideNumbersKey: true}),
      );
      await tallScreen(tester);
      await tester.tap(find.text('Set grams').first);
      await tester.pumpAndSettle();
      expect(fieldText(), isEmpty);
    },
  );

  testWidgets('grams 0 and empty are ignored, huge is clamped (QA)', (
    tester,
  ) async {
    await pumpResult(tester);
    await tallScreen(tester);
    Future<void> typeGrams(String text) async {
      await tester.tap(find.text('Set grams').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), text);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
    }

    await typeGrams('0');
    expect(find.text('540–820 kcal'), findsOneWidget);
    await typeGrams('');
    expect(find.text('540–820 kcal'), findsOneWidget);
    // Letters, signs and a decimal comma are filtered out by the field.
    await typeGrams('-5,5x');
    expect(find.text('Undo changes'), findsOneWidget);
    await typeGrams('9999');
    // Pho 390-590 x5 = 1950-2950 (clamped factor), Quay unchanged.
    expect(find.text('1,950–2,950 kcal'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('12 items with 80-char names at text scale 2.0 do not overflow', (
    tester,
  ) async {
    final base = ScriptedMealEstimator.meal().items.first;
    final big = MealEstimate(
      items: [
        for (var i = 0; i < 12; i++) base.copyWith(name: 'N$i${'x' * 77}'),
      ],
      confidence: EstimateConfidence.low,
    );
    await pumpResult(tester, estimator: _FixedEstimator(big), textScale: 2.0);
    expect(find.text('Estimate'), findsOneWidget);
    expect(
      find.text('Hard to tell from this photo, so the range is wide.'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text('Estimates only. Not medical advice.'),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('loading shows Cancel', (tester) async {
    final gate = Completer<void>();
    await pumpResult(tester, estimator: ScriptedMealEstimator(gate: gate));
    expect(find.text('Estimating your meal…'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Estimate'), findsOneWidget);
  });

  const messages = {
    EstimateFailureKind.network:
        'No connection. Check your internet and try again.',
    EstimateFailureKind.timeout: 'This is taking too long. Try again.',
    EstimateFailureKind.notFood:
        "We couldn't recognise food in this photo. Try a clearer photo of your meal.",
    EstimateFailureKind.server:
        'Something went wrong on our side. Try again in a moment.',
    EstimateFailureKind.unavailable:
        "Estimates aren't available in this build.",
  };
  for (final entry in messages.entries) {
    testWidgets('${entry.key} shows its message', (tester) async {
      await pumpResult(
        tester,
        estimator: ScriptedMealEstimator(failure: entry.key),
      );
      expect(find.text(entry.value), findsOneWidget);
      expect(
        find.text('Retry'),
        entry.key == EstimateFailureKind.unavailable
            ? findsNothing
            : findsOneWidget,
      );
      expect(find.text('Estimate'), findsNothing);
    });
  }

  testWidgets('Retry runs the estimate again and shows the result', (
    tester,
  ) async {
    final estimator = ScriptedMealEstimator(
      failure: EstimateFailureKind.network,
    );
    await pumpResult(tester, estimator: estimator);
    estimator.failure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Estimate'), findsOneWidget);
    expect(estimator.photos, hasLength(2));
  });

  testWidgets('no scans left opens the paywall from scan_limit', (
    tester,
  ) async {
    final now = DateTime.now();
    final prefs = await freshPrefs({
      kScanCounterKey: ScanCounter(
        date: localDateKey(now),
        count: kFreeScansPerDay,
      ).toJsonString(),
    });
    final estimator = ScriptedMealEstimator();
    await pumpApp(
      tester,
      prefs: prefs,
      estimator: estimator,
      overrides: [clockProvider.overrideWithValue(() => now)],
    );
    // The router redirects /meal without a photo, so push the screen directly.
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => MealResultScreen(photo: newPhoto()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expectPaywallFrom(tester, PaywallSource.scanLimit);
    expect(estimator.photos, isEmpty);
  });

  testWidgets('a server 429 for a free user: no contradiction, paywall', (
    tester,
  ) async {
    final estimator = ScriptedMealEstimator(failure: EstimateFailureKind.quota);
    await pumpApp(tester, estimator: estimator);
    unawaited(
      GoRouter.of(
        tester.element(find.byType(HomeScreen)),
      ).push('/meal', extra: newPhoto()),
    );
    await tester.pumpAndSettle();
    expectPaywallFrom(tester, PaywallSource.scanLimit);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        "Free scans aren't available right now. Try again later. "
        'Manual entry and favourites still work.',
      ),
      findsOneWidget,
    );
    // Scans are still left on this phone, so it must not say they are used up.
    expect(find.text("You've used today's free scans."), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('a server 429 for Pro: fair use, no paywall, no retry', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      MealResultScreen(photo: newPhoto()),
      estimator: ScriptedMealEstimator(failure: EstimateFailureKind.quota),
      isPro: true,
    );
    await tester.pumpAndSettle();
    expect(
      find.text(
        "You've reached the Pro fair use limit for now (up to 8 scans a day "
        'and 150 a month). Please scan again later. Manual entry and '
        'favourites still work.',
      ),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsNothing);
    expect(find.byType(PaywallScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final width in [320.0, 360.0]) {
    for (final locale in AppLocalizations.supportedLocales) {
      testWidgets('fair use text fits $width px at 2.0, $locale', (
        tester,
      ) async {
        await pumpScreen(
          tester,
          MealResultScreen(photo: newPhoto()),
          estimator: ScriptedMealEstimator(failure: EstimateFailureKind.quota),
          isPro: true,
          locale: locale,
          textScale: 2.0,
        );
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1.0;
        await tester.pumpAndSettle();
        expect(find.textContaining('150'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('free refusal text fits 320 px at 2.0, $locale', (
      tester,
    ) async {
      // Pushed over home so the paywall redirect has a router.
      await pumpApp(
        tester,
        estimator: ScriptedMealEstimator(failure: EstimateFailureKind.quota),
        locale: locale,
        textScale: 2.0,
      );
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpAndSettle();
      final home = tester.element(find.byType(HomeScreen));
      unawaited(GoRouter.of(home).push('/meal', extra: newPhoto()));
      await tester.pumpAndSettle();
      // The paywall itself, then the message behind it.
      expect(find.byType(PaywallScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      tester.element(find.byType(PaywallScreen)).pop(false);
      await tester.pumpAndSettle();
      final l = AppLocalizations.of(
        tester.element(find.byType(MealResultScreen)),
      );
      expect(find.text(l.estimateErrorQuotaServer), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Vietnamese uses the Vietnamese number format and unit', (
    tester,
  ) async {
    await pumpResult(tester, locale: const Locale('vi'));
    expect(find.textContaining('540–820 kcal'), findsOneWidget);
  });

  testWidgets('text scale 2.0 does not overflow the result', (tester) async {
    await pumpResult(tester, textScale: 2.0);
    expect(find.text('Estimate'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _FixedEstimator extends ScriptedMealEstimator {
  _FixedEstimator(this.fixed);

  final MealEstimate fixed;

  @override
  Future<MealEstimate> estimate(
    PreparedPhoto photo, {
    required String locale,
    CancelToken? cancel,
  }) async => fixed;
}
