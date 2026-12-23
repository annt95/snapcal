import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/l10n/app_localizations.dart';
import 'package:snapcal/core/killable_isolate.dart';
import 'package:snapcal/core/platform/picker_service.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/features/capture/domain/prepared_photo.dart';
import 'package:snapcal/features/history/presentation/history_screen.dart';
import 'package:snapcal/features/home/presentation/home_screen.dart';
import 'package:snapcal/features/meal_log/domain/meal_entry.dart';
import 'package:snapcal/features/pro/presentation/settings_screen.dart';
import 'package:snapcal/features/estimate/presentation/meal_result_screen.dart';
import 'package:snapcal/features/pro/domain/free_limits.dart';
import 'package:snapcal/features/pro/domain/paywall_source.dart';
import 'package:snapcal/features/pro/presentation/pro_controller.dart';

import '../../helpers/fakes.dart';

const _menu = PopupMenuButton<VoidCallback>;

MealEntry _todayEntry() {
  final now = DateTime.now();
  return MealEntry(
    id: 'today',
    eatenAt: now.toUtc(),
    dateKey: localDateKey(now),
    meal: ScriptedMealEstimator.meal(),
    updatedAt: now.toUtc(),
  );
}

void main() {
  testWidgets('free user sees the empty day, Snap a meal and scans left', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('SnapCal'), findsOneWidget);
    expect(find.text('Today (estimate)'), findsOneWidget);
    expect(find.text('No meals yet'), findsOneWidget);
    expect(find.text('Snap a meal'), findsOneWidget);
    expect(find.text('2 free AI scans left today'), findsOneWidget);
    expect(find.text('Go Pro'), findsOneWidget);
  });

  testWidgets('Pro user sees no scan count and no Go Pro button', (
    tester,
  ) async {
    await pumpApp(tester, isPro: true);
    expect(find.text('Snap a meal'), findsOneWidget);
    expect(find.textContaining('free AI scan'), findsNothing);
    expect(find.text('Go Pro'), findsNothing);
  });

  for (final width in [320.0, 360.0]) {
    for (final code in ['en', 'vi', 'id', 'es', 'pt']) {
      testWidgets('$code Home, ${width.toInt()} px, scale 2.0: no overflow', (
        tester,
      ) async {
        final store = FakeMealLogStore()..entries.add(_todayEntry());
        await pumpApp(
          tester,
          mealLog: store,
          locale: Locale(code),
          textScale: 2.0,
        );
        tester.view.physicalSize = Size(width, 640);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final title = tester.renderObject<RenderParagraph>(
          find.text('SnapCal'),
        );
        expect(title.size.width, title.getMaxIntrinsicWidth(double.infinity));
        await tester.tap(find.byType(_menu));
        await tester.pumpAndSettle();
        expect(find.byType(PopupMenuItem<VoidCallback>), findsNWidgets(3));
        expect(tester.takeException(), isNull);
        await tester.tapAt(const Offset(5, 600));
        await tester.pumpAndSettle();
        await tester.drag(find.byType(ListView), const Offset(0, -3000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final (item, screen) in [
    ('History', HistoryScreen),
    ('Settings', SettingsScreen),
  ]) {
    testWidgets('large text: the menu opens $item', (tester) async {
      await pumpApp(tester, textScale: 2.0);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(_menu));
      await tester.pumpAndSettle();
      await tester.tap(find.text(item));
      await tester.pumpAndSettle();
      expect(find.byType(screen), findsOneWidget);
    });
  }

  testWidgets('large text: the menu opens the paywall', (tester) async {
    await pumpApp(tester, textScale: 2.0);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(_menu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Go Pro'));
    await tester.pumpAndSettle();
    expectPaywallFrom(tester, PaywallSource.home);
  });

  testWidgets('Go Pro opens the paywall from home', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Go Pro'));
    await tester.pumpAndSettle();
    expectPaywallFrom(tester, PaywallSource.home);
  });

  testWidgets('Snap a meal offers camera and gallery', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Snap a meal'));
    await tester.pumpAndSettle();
    expect(find.text('Take a photo'), findsOneWidget);
    expect(find.text('Choose from gallery'), findsOneWidget);
  });

  for (final code in ['en', 'vi', 'id', 'es', 'pt']) {
    testWidgets('$code photo sheet, 320 px, scale 2.0: no overflow', (
      tester,
    ) async {
      await pumpApp(tester, locale: Locale(code), textScale: 2.0);
      tester.view.physicalSize = const Size(320, 640);
      await tester.pumpAndSettle();
      final l = lookupAppLocalizations(Locale(code));
      await tester.tap(find.text(l.homeSnapMeal));
      await tester.pumpAndSettle();
      expect(find.text(l.photoUploadNotice), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a cancelled pick stays on home', (tester) async {
    final picker = FakePickerService();
    await pumpApp(tester, picker: picker);
    await tester.tap(find.text('Snap a meal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Take a photo'));
    await tester.pumpAndSettle();
    expect(picker.sources, [MealPhotoSource.camera]);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(MealResultScreen), findsNothing);
  });

  testWidgets('a picked photo opens the estimate screen', (tester) async {
    final picker = FakePickerService()..result = '/cache/meal.jpg';
    await pumpApp(tester, picker: picker);
    await tester.tap(find.text('Snap a meal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose from gallery'));
    await tester.pumpAndSettle();
    expect(picker.sources, [MealPhotoSource.gallery]);
    expect(find.byType(MealResultScreen), findsOneWidget);
    final result = tester.widget<MealResultScreen>(
      find.byType(MealResultScreen),
    );
    expect(result.photo.jpeg, kTinyJpeg);
    await tester.pumpAndSettle();
    expect(find.text('Estimate'), findsOneWidget);
  });

  testWidgets('no free scans left opens the paywall instead of the picker', (
    tester,
  ) async {
    final now = DateTime.now();
    final used = ScanCounter(date: localDateKey(now), count: kFreeScansPerDay);
    final prefs = await freshPrefs({kScanCounterKey: used.toJsonString()});
    final picker = FakePickerService();
    await pumpApp(
      tester,
      prefs: prefs,
      picker: picker,
      overrides: [clockProvider.overrideWithValue(() => now)],
    );
    expect(find.text('0 free AI scans left today'), findsOneWidget);
    await tester.tap(find.text('Snap a meal'));
    await tester.pumpAndSettle();
    expectPaywallFrom(tester, PaywallSource.scanLimit);
    expect(picker.sources, isEmpty);
  });

  testWidgets('Vietnamese strings show on home', (tester) async {
    await pumpApp(tester, locale: const Locale('vi'));
    expect(find.text('Chụp món ăn'), findsOneWidget);
    expect(find.text('Còn 2 lượt quét AI miễn phí hôm nay'), findsOneWidget);
  });

  testWidgets('text scale 2.0 does not overflow home', (tester) async {
    await pumpApp(tester, textScale: 2.0);
    // The summary card is taller at this size; the button is one scroll away.
    await tester.scrollUntilVisible(find.text('Snap a meal'), 100);
    expect(find.text('Snap a meal'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a photo that cannot be read shows a SnackBar and stays home', (
    tester,
  ) async {
    final picker = FakePickerService()..result = '/cache/meal.jpg';
    final prep = FakePhotoPrepService()..failure = PhotoPrepFailure.unreadable;
    await pumpApp(tester, picker: picker, photoPrep: prep);
    await tester.tap(find.text('Snap a meal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose from gallery'));
    await tester.pumpAndSettle();
    expect(prep.paths, ['/cache/meal.jpg']);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(MealResultScreen), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.textContaining("couldn't be read"), findsOneWidget);
  });

  testWidgets('a too-large photo shows its own SnackBar', (tester) async {
    final picker = FakePickerService()..result = '/cache/meal.jpg';
    final prep = FakePhotoPrepService()..failure = PhotoPrepFailure.tooLarge;
    await pumpApp(tester, picker: picker, photoPrep: prep);
    await tester.tap(find.text('Snap a meal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Take a photo'));
    await tester.pumpAndSettle();
    expect(find.textContaining('too large'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('a worker that dies shows the generic SnackBar', (tester) async {
    final picker = FakePickerService()..result = '/cache/meal.jpg';
    final prep = FakePhotoPrepService()..error = const WorkerDiedException();
    await pumpApp(tester, picker: picker, photoPrep: prep);
    await tester.tap(find.text('Snap a meal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Take a photo'));
    await tester.pumpAndSettle();
    expect(find.textContaining("couldn't be read"), findsOneWidget);
    expect(find.textContaining('WorkerDied'), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('Cancel in the progress dialog returns home silently', (
    tester,
  ) async {
    final picker = FakePickerService()..result = '/cache/meal.jpg';
    final prep = FakePhotoPrepService()..hold = true;
    await pumpApp(tester, picker: picker, photoPrep: prep);
    await tester.tap(find.text('Snap a meal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Take a photo'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Preparing photo…'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(prep.lastToken!.isCancelled, isTrue);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(MealResultScreen), findsNothing);
  });
}
