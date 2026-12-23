import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snapcal/l10n/app_localizations.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/core/router.dart';
import 'package:snapcal/features/home/presentation/home_screen.dart';
import 'package:snapcal/features/onboarding/domain/help_resources.dart';
import 'package:snapcal/features/onboarding/presentation/blocked_screen.dart';
import 'package:snapcal/features/onboarding/presentation/onboarding_screen.dart';

import '../../../helpers/fakes.dart';

Future<void> _toTargetPage(WidgetTester tester) async {
  await tester.tap(find.text("Yes, I'm 18 or older"));
  await tester.pumpAndSettle();
  expect(find.text('Before you start'), findsOneWidget);
  await tester.tap(find.text('I understand'));
  await tester.pumpAndSettle();
  expect(find.text('Daily target (optional)'), findsOneWidget);
}

void main() {
  group('router redirect', () {
    const adultDone = OnboardingState(
      ageGate: AgeGate.adult,
      completedVersion: kOnboardingVersion,
    );
    test('fresh install goes to onboarding, privacy stays readable', () {
      expect(onboardingRedirect(const OnboardingState(), '/'), '/onboarding');
      expect(
        onboardingRedirect(const OnboardingState(), '/settings'),
        '/onboarding',
      );
      expect(
        onboardingRedirect(const OnboardingState(), '/onboarding'),
        isNull,
      );
      expect(onboardingRedirect(const OnboardingState(), '/privacy'), isNull);
    });

    test('under 18 goes to blocked from everywhere but privacy', () {
      const s = OnboardingState(ageGate: AgeGate.under18);
      expect(onboardingRedirect(s, '/'), '/blocked');
      expect(onboardingRedirect(s, '/onboarding'), '/blocked');
      expect(onboardingRedirect(s, '/blocked'), isNull);
      expect(onboardingRedirect(s, '/privacy'), isNull);
    });

    test('adult who has not finished stays in onboarding', () {
      const s = OnboardingState(ageGate: AgeGate.adult);
      expect(onboardingRedirect(s, '/'), '/onboarding');
    });

    test('finished onboarding opens the app and leaves the gate screens', () {
      expect(onboardingRedirect(adultDone, '/'), isNull);
      expect(onboardingRedirect(adultDone, '/settings'), isNull);
      expect(onboardingRedirect(adultDone, '/onboarding'), '/');
      expect(onboardingRedirect(adultDone, '/blocked'), '/');
    });
  });

  testWidgets('a fresh install lands on onboarding, not Home', (tester) async {
    await pumpApp(tester, onboarded: false);
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
    expect(find.text('Are you 18 or older?'), findsOneWidget);
  });

  testWidgets('an onboarded install lands on Home', (tester) async {
    await pumpApp(tester);
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(OnboardingScreen), findsNothing);
  });

  testWidgets(
    'under 18: blocked with a kind message, only the answer is kept',
    (tester) async {
      final prefs = await freshPrefs();
      await pumpApp(tester, prefs: prefs, onboarded: false);
      await tester.pumpAndSettle();
      await tester.tap(find.text('No'));
      await tester.pumpAndSettle();

      expect(find.byType(BlockedScreen), findsOneWidget);
      expect(find.text('SnapCal is for adults'), findsOneWidget);
      expect(find.textContaining('only for people aged 18'), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
      expect(prefs.getKeys(), {kAgeGateKey});
      expect(prefs.getString(kAgeGateKey), kAgeGateUnder18);
    },
  );

  testWidgets('under 18 stays blocked after a restart', (tester) async {
    final prefs = await freshPrefs({kAgeGateKey: kAgeGateUnder18});
    await pumpApp(tester, prefs: prefs, onboarded: false);
    await tester.pumpAndSettle();
    expect(find.byType(BlockedScreen), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
  });

  testWidgets('a damaged age answer fails closed to blocked', (tester) async {
    final prefs = await freshPrefs({kAgeGateKey: 7});
    await pumpApp(tester, prefs: prefs, onboarded: false);
    await tester.pumpAndSettle();
    expect(find.byType(BlockedScreen), findsOneWidget);
  });

  testWidgets('Skip finishes onboarding with no target', (tester) async {
    final prefs = await freshPrefs();
    await pumpApp(tester, prefs: prefs, onboarded: false);
    await tester.pumpAndSettle();
    await _toTargetPage(tester);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.textContaining('Your target'), findsNothing);
    expect(prefs.getInt(kDailyTargetKey), isNull);
    expect(prefs.getInt(kOnboardingVersionKey), kOnboardingVersion);
    expect(prefs.getString(kAgeGateKey), kAgeGateAdult);
  });

  testWidgets('a preset target is saved and shown as plain text on Home', (
    tester,
  ) async {
    final prefs = await freshPrefs();
    await pumpApp(tester, prefs: prefs, onboarded: false);
    await tester.pumpAndSettle();
    await _toTargetPage(tester);
    await tester.tap(find.text('1800'));
    await tester.pump();
    await tester.tap(find.text('Save target'));
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('Your target: 1,800 kcal'), findsOneWidget);
    expect(prefs.getInt(kDailyTargetKey), 1800);
    expect(find.textContaining('remaining'), findsNothing);
    expect(find.textContaining('over'), findsNothing);
  });

  group('low target', () {
    Future<SharedPreferences> typeLow(WidgetTester tester) async {
      final prefs = await freshPrefs();
      await pumpApp(tester, prefs: prefs, onboarded: false);
      await tester.pumpAndSettle();
      await _toTargetPage(tester);
      await tester.enterText(find.byType(TextField), '1000');
      await tester.tap(find.text('Save target'));
      await tester.pumpAndSettle();
      return prefs;
    }

    testWidgets('shows a caution and saves nothing until confirmed', (
      tester,
    ) async {
      final prefs = await typeLow(tester);
      expect(find.text('This target is very low'), findsOneWidget);
      expect(find.textContaining('under 1,200 kcal'), findsOneWidget);
      expect(prefs.getInt(kDailyTargetKey), isNull);
      expect(prefs.getInt(kOnboardingVersionKey), isNull);
    });

    testWidgets(
      '"Change it" keeps the user on the target page, saves nothing',
      (tester) async {
        final prefs = await typeLow(tester);
        await tester.tap(find.text('Change it'));
        await tester.pumpAndSettle();
        expect(find.text('Daily target (optional)'), findsOneWidget);
        expect(find.byType(HomeScreen), findsNothing);
        expect(prefs.getInt(kDailyTargetKey), isNull);
      },
    );

    testWidgets('"Use this target" saves it without praise', (tester) async {
      final prefs = await typeLow(tester);
      await tester.tap(find.text('Use this target'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('Your target: 1,000 kcal'), findsOneWidget);
      expect(prefs.getInt(kDailyTargetKey), 1000);
    });
  });

  testWidgets('invalid and out-of-range input show a message, no dialog', (
    tester,
  ) async {
    await pumpApp(tester, onboarded: false);
    await tester.pumpAndSettle();
    await _toTargetPage(tester);
    await tester.enterText(find.byType(TextField), '300');
    await tester.tap(find.text('Save target'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a number between 500 and 10,000.'), findsOneWidget);
    expect(find.text('This target is very low'), findsNothing);

    await tester.enterText(find.byType(TextField), '');
    await tester.tap(find.text('Save target'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a whole number.'), findsOneWidget);
  });

  testWidgets('Home shows no target in hide-numbers mode', (tester) async {
    final prefs = await freshPrefs({
      ...onboardedValues,
      kDailyTargetKey: 1800,
      kHideNumbersKey: true,
    });
    await pumpApp(tester, prefs: prefs);
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.textContaining('Your target'), findsNothing);
    expect(find.textContaining('1,800'), findsNothing);
  });

  testWidgets('Home shows a stored target as plain text', (tester) async {
    final prefs = await freshPrefs({...onboardedValues, kDailyTargetKey: 2200});
    await pumpApp(tester, prefs: prefs);
    await tester.pumpAndSettle();
    expect(find.text('Your target: 2,200 kcal'), findsOneWidget);
  });

  testWidgets('disclaimer is not shown again once onboarding is done', (
    tester,
  ) async {
    final prefs = await freshPrefs();
    await pumpApp(tester, prefs: prefs, onboarded: false);
    await tester.pumpAndSettle();
    await _toTargetPage(tester);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    // Restart on the same stored answers.
    await pumpApp(tester, prefs: prefs, onboarded: false);
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('Before you start'), findsNothing);
  });

  testWidgets('quitting after "18+" resumes at the disclaimer, not the gate', (
    tester,
  ) async {
    final prefs = await freshPrefs({kAgeGateKey: kAgeGateAdult});
    await pumpApp(tester, prefs: prefs, onboarded: false);
    await tester.pumpAndSettle();
    expect(find.text('Before you start'), findsOneWidget);
    expect(find.text('Are you 18 or older?'), findsNothing);
  });

  testWidgets('an older onboarding version asks again', (tester) async {
    final prefs = await freshPrefs({
      kAgeGateKey: kAgeGateAdult,
      kOnboardingVersionKey: kOnboardingVersion - 1,
    });
    await pumpApp(tester, prefs: prefs, onboarded: false);
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingScreen), findsOneWidget);
  });

  group('text scale 2.0', () {
    testWidgets('age, disclaimer and target pages do not overflow', (
      tester,
    ) async {
      await pumpApp(tester, onboarded: false, textScale: 2.0);
      await tester.pumpAndSettle();
      expect(find.text('Are you 18 or older?'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text("Yes, I'm 18 or older"));
      await tester.pumpAndSettle();
      expect(find.text('Before you start'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(find.text('I understand'), 100);
      await tester.tap(find.text('I understand'));
      await tester.pumpAndSettle();
      expect(find.text('Daily target (optional)'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('Skip'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
    });

    for (final code in ['en', 'vi', 'id', 'es', 'pt']) {
      testWidgets('$code disclaimer page fits at 320 px', (tester) async {
        await pumpApp(
          tester,
          onboarded: false,
          textScale: 2.0,
          locale: Locale(code),
        );
        tester.view.physicalSize = const Size(320, 640);
        await tester.pumpAndSettle();
        final l = lookupAppLocalizations(Locale(code));
        await tester.scrollUntilVisible(find.text(l.onboardingYes), 100);
        await tester.tap(find.text(l.onboardingYes));
        await tester.pumpAndSettle();
        expect(find.text(l.photoUploadNotice), findsOneWidget);
        await tester.scrollUntilVisible(find.text(l.onboardingUnderstand), 100);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('blocked screen does not overflow', (tester) async {
      final prefs = await freshPrefs({kAgeGateKey: kAgeGateUnder18});
      await pumpApp(tester, prefs: prefs, onboarded: false, textScale: 2.0);
      await tester.pumpAndSettle();
      expect(find.byType(BlockedScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Settings', () {
    testWidgets('Help and support opens the help-resources URL', (
      tester,
    ) async {
      final opener = FakeUrlOpener();
      await pumpApp(tester, urlOpener: opener);
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Help and support resources'),
        200,
      );
      await tester.tap(find.text('Help and support resources'));
      await tester.pumpAndSettle();
      expect(opener.openedUrls, [kHelpResourcesUrl]);
      expect(kHelpResourcesUrl, startsWith('https://'));
    });

    testWidgets('a link that cannot open shows a message', (tester) async {
      final opener = FakeUrlOpener()..result = false;
      await pumpApp(tester, urlOpener: opener);
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Help and support resources'),
        200,
      );
      await tester.tap(find.text('Help and support resources'));
      await tester.pumpAndSettle();
      expect(find.text("Couldn't open the link."), findsOneWidget);
    });

    testWidgets('the disclaimer opens from Settings', (tester) async {
      await pumpApp(tester);
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Not medical advice'), 200);
      await tester.tap(find.text('Not medical advice'));
      await tester.pumpAndSettle();
      expect(find.textContaining('does not diagnose'), findsOneWidget);
    });

    testWidgets('cancelling a low edit keeps the existing target', (
      tester,
    ) async {
      final prefs = await freshPrefs({
        ...onboardedValues,
        kDailyTargetKey: 2000,
      });
      await pumpApp(tester, prefs: prefs);
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Daily target'), 200);
      await tester.tap(find.text('Daily target'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '800');
      await tester.tap(find.text('Save target'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Change it'));
      await tester.pumpAndSettle();
      expect(prefs.getInt(kDailyTargetKey), 2000);
    });

    testWidgets('a double tap on Save opens one caution and saves once', (
      tester,
    ) async {
      final prefs = await freshPrefs();
      await pumpApp(tester, prefs: prefs);
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Daily target'), 200);
      await tester.tap(find.text('Daily target'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '900');
      await tester.tap(find.text('Save target'));
      await tester.tap(find.text('Save target'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('This target is very low'), findsOneWidget);

      await tester.tap(find.text('Use this target'));
      await tester.pumpAndSettle();
      expect(find.text('This target is very low'), findsNothing);
      expect(prefs.getInt(kDailyTargetKey), 900);
    });

    testWidgets('set, change confirm flow and remove the target', (
      tester,
    ) async {
      final prefs = await freshPrefs();
      await pumpApp(tester, prefs: prefs);
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Daily target'), 200);
      expect(find.text('Not set'), findsOneWidget);

      await tester.tap(find.text('Daily target'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '900');
      await tester.tap(find.text('Save target'));
      await tester.pumpAndSettle();
      expect(find.text('This target is very low'), findsOneWidget);
      await tester.tap(find.text('Change it'));
      await tester.pumpAndSettle();
      expect(prefs.getInt(kDailyTargetKey), isNull);

      await tester.enterText(find.byType(TextField), '2000');
      await tester.tap(find.text('Save target'));
      await tester.pumpAndSettle();
      expect(prefs.getInt(kDailyTargetKey), 2000);
      expect(find.text('2,000'), findsOneWidget);

      await tester.tap(find.text('Daily target'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove target'));
      await tester.pumpAndSettle();
      expect(prefs.getInt(kDailyTargetKey), isNull);
      expect(find.text('Not set'), findsOneWidget);
    });
  });
}
