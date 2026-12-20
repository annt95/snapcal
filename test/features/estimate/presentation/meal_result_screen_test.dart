import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/features/capture/domain/prepared_photo.dart';
import 'package:snapcal/features/estimate/domain/estimate_failure.dart';
import 'package:snapcal/features/estimate/presentation/meal_result_screen.dart';
import 'package:snapcal/features/pro/domain/free_limits.dart';
import 'package:snapcal/features/pro/domain/paywall_source.dart';
import 'package:snapcal/features/pro/presentation/pro_controller.dart';

import '../../../helpers/fakes.dart';

PreparedPhoto newPhoto() => PreparedPhoto(jpeg: kTinyJpeg, width: 1, height: 1);

Future<void> pumpResult(
  WidgetTester tester, {
  ScriptedMealEstimator? estimator,
  List<Override> overrides = const [],
  SharedPreferences? prefs,
  Locale locale = const Locale('en'),
  double textScale = 1.0,
}) async {
  await pumpScreen(
    tester,
    MealResultScreen(photo: newPhoto()),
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
