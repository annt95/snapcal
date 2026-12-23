import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/presentation/meal_result_screen.dart';
import 'package:snapcal/features/home/presentation/favourites_sheet.dart';
import 'package:snapcal/features/home/presentation/home_screen.dart';
import 'package:snapcal/features/meal_log/data/meal_log_store.dart';
import 'package:snapcal/features/meal_log/domain/favourite.dart';
import 'package:snapcal/features/meal_log/domain/meal_entry.dart';
import 'package:snapcal/features/meal_log/presentation/meal_log_controller.dart';
import 'package:snapcal/features/pro/domain/free_limits.dart';

import '../../../helpers/fakes.dart';

Favourite favourite(String id, [String name = 'Lunch']) =>
    Favourite(id: id, name: name, meal: ScriptedMealEstimator.meal());

/// Holds every write until [gate] completes.
class GatedMealLogStore extends FakeMealLogStore {
  final gate = Completer<void>();

  @override
  Future<void> upsert(MealEntry entry) async {
    await gate.future;
    await super.upsert(entry);
  }
}

/// A favourite of some other meal than the scripted one.
Favourite otherFavourite(String id) => Favourite(
  id: id,
  name: 'Other',
  meal: MealEstimate(
    items: [ScriptedMealEstimator.meal().items.first],
    confidence: ScriptedMealEstimator.meal().confidence,
  ),
);

Future<void> openSheet(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(OutlinedButton, 'Favourites'));
  await tester.pumpAndSettle();
}

Future<void> openResult(
  WidgetTester tester,
  FakeFavouritesStore favourites, {
  FakeMealLogStore? mealLog,
}) async {
  final picker = FakePickerService()..result = '/cache/meal.jpg';
  await pumpApp(
    tester,
    picker: picker,
    favourites: favourites,
    mealLog: mealLog,
  );
  tester.view.physicalSize = const Size(360, 2400);
  await tester.tap(find.text('Snap a meal'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Choose from gallery'));
  await tester.pumpAndSettle();
  expect(find.byType(MealResultScreen), findsOneWidget);
}

void main() {
  testWidgets('result screen saves a favourite once and stays open', (
    tester,
  ) async {
    final favourites = FakeFavouritesStore();
    await openResult(tester, favourites);
    await tester.tap(find.text('Large').first);
    await tester.pump();
    await tester.tap(find.text('Save as favourite'));
    await tester.pumpAndSettle();
    expect(find.byType(MealResultScreen), findsOneWidget);
    expect(favourites.favourites.single.meal.items.first.portion, 1.25);
    expect(favourites.favourites.single.name, startsWith('Phở bò'));

    await tester.tap(find.byIcon(Icons.favorite));
    await tester.pumpAndSettle();
    expect(favourites.favourites, hasLength(1));
  });

  testWidgets('a meal already in favourites cannot be saved again', (
    tester,
  ) async {
    final favourites = FakeFavouritesStore()
      ..favourites.add(favourite('a', 'Renamed'));
    await openResult(tester, favourites);
    await tester.tap(find.text('Saved to favourites'));
    await tester.pumpAndSettle();
    expect(favourites.favourites, hasLength(1));

    // Different content can be saved, and going back to the first cannot.
    await tester.tap(find.text('Large').first);
    await tester.pump();
    await tester.tap(find.text('Save as favourite'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Regular').first);
    await tester.pumpAndSettle();
    expect(find.text('Saved to favourites'), findsWidgets);
    expect(find.text('Save as favourite'), findsNothing);
    expect(favourites.favourites, hasLength(2));
  });

  testWidgets('entry screen saves a favourite', (tester) async {
    final favourites = FakeFavouritesStore();
    final log = FakeMealLogStore();
    await openResult(tester, favourites, mealLog: log);
    await tester.tap(find.text('Save to log'));
    await tester.pumpAndSettle(const Duration(seconds: 5));
    await tester.tap(find.textContaining('Phở bò'));
    await tester.pumpAndSettle();
    expect(find.byType(MealEntryScreen), findsOneWidget);
    await tester.tap(find.text('Save as favourite'));
    await tester.pumpAndSettle();
    expect(favourites.favourites, hasLength(1));
  });

  testWidgets('a full list and a failed save are explained', (tester) async {
    final favourites = FakeFavouritesStore()
      ..favourites.addAll([
        for (var i = 0; i < kMaxFavourites; i++) otherFavourite('f$i'),
      ]);
    await openResult(tester, favourites);
    await tester.tap(find.text('Save as favourite'));
    await tester.pumpAndSettle();
    expect(
      find.text('You can keep up to 50 favourites. Remove one to add another.'),
      findsOneWidget,
    );
    await tester.pumpAndSettle(const Duration(seconds: 5));
    favourites.writeError = const MealLogWriteException('disk');
    await tester.tap(find.text('Save as favourite'));
    await tester.pumpAndSettle();
    expect(find.text("Couldn't save. Try again."), findsOneWidget);
  });

  testWidgets('Add again logs a new entry now, without a scan', (tester) async {
    final favourites = FakeFavouritesStore()..favourites.add(favourite('a'));
    final log = FakeMealLogStore();
    final estimator = ScriptedMealEstimator();
    final prefs = await freshPrefs();
    final now = DateTime(2026, 12, 23, 8, 30);
    await pumpApp(
      tester,
      prefs: prefs,
      favourites: favourites,
      mealLog: log,
      estimator: estimator,
      overrides: [mealLogClockProvider.overrideWithValue(() => now)],
    );
    final counterBefore = AppPrefs(prefs).scanCounterJson;

    for (var i = 0; i < 2; i++) {
      await openSheet(tester);
      for (final text in ['540–820 kcal', 'Estimate']) {
        expect(
          find.descendant(
            of: find.byType(BottomSheet),
            matching: find.text(text),
          ),
          findsOneWidget,
        );
      }
      await tester.tap(find.text('Add again'));
      await tester.pumpAndSettle(const Duration(seconds: 5));
      expect(find.byType(HomeScreen), findsOneWidget);
    }

    expect(log.entries, hasLength(2));
    final entry = log.entries.first;
    expect(entry.id, isNot(log.entries.last.id));
    expect(entry.id, isNot('a'));
    expect(entry.eatenAt, now.toUtc());
    expect(entry.dateKey, localDateKey(now));
    expect(entry.meal, isA<MealEstimate>());
    expect(estimator.photos, isEmpty);
    expect(AppPrefs(prefs).scanCounterJson, counterBefore);
    expect(find.textContaining('Phở bò'), findsNWidgets(2));
  });

  testWidgets('a failed add keeps the sheet and says so', (tester) async {
    final favourites = FakeFavouritesStore()..favourites.add(favourite('a'));
    final log = FakeMealLogStore()
      ..writeError = const MealLogWriteException('disk');
    await pumpApp(tester, favourites: favourites, mealLog: log);
    await openSheet(tester);
    await tester.tap(find.text('Add again'));
    await tester.pumpAndSettle();
    expect(find.text("Couldn't save. Try again."), findsOneWidget);
    expect(find.text('Add again'), findsOneWidget);
  });

  for (final fails in [false, true]) {
    testWidgets('dismissing during Add again keeps Home (fails: $fails)', (
      tester,
    ) async {
      final favourites = FakeFavouritesStore()..favourites.add(favourite('a'));
      final log = GatedMealLogStore();
      await pumpApp(tester, favourites: favourites, mealLog: log);
      await openSheet(tester);
      await tester.tap(find.text('Add again'));
      await tester.pump();
      await tester.tapAt(const Offset(5, 5));
      await tester.pump();
      // Still sliding out, so the sheet is mounted when the save ends.
      expect(find.byType(BottomSheet), findsOneWidget);
      if (fails) log.writeError = const MealLogWriteException('disk');
      log.gate.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
      expect(
        find.text(fails ? "Couldn't save. Try again." : 'Saved to your log'),
        findsOneWidget,
      );
      expect(log.entries, hasLength(fails ? 0 : 1));
    });
  }

  testWidgets('a failed add is seen and announced in a scrolled list', (
    tester,
  ) async {
    final favourites = FakeFavouritesStore()
      ..favourites.addAll([for (var i = 0; i < 20; i++) favourite('f$i')]);
    final log = FakeMealLogStore()
      ..writeError = const MealLogWriteException('disk');
    await pumpApp(tester, favourites: favourites, mealLog: log);
    await openSheet(tester);
    final last = find.byKey(const ValueKey('f0'));
    await tester.scrollUntilVisible(
      last,
      300,
      scrollable: find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(Scrollable),
      ),
    );
    final add = find.descendant(of: last, matching: find.text('Add again'));
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();
    final error = find.text("Couldn't save. Try again.");
    expect(error.hitTestable(), findsOneWidget);
    expect(tester.getSemantics(error), isSemantics(isLiveRegion: true));
  });

  testWidgets('a list from a newer app is not shown as empty', (tester) async {
    final favourites = FakeFavouritesStore()
      ..listError = const FavouritesNewerVersionException();
    await pumpApp(tester, favourites: favourites);
    await openSheet(tester);
    expect(
      find.textContaining('saved with a newer version of SnapCal'),
      findsOneWidget,
    );
    expect(find.textContaining('No favourites yet'), findsNothing);
  });

  testWidgets('rename and remove a favourite', (tester) async {
    final favourites = FakeFavouritesStore()..favourites.add(favourite('a'));
    await pumpApp(tester, favourites: favourites);
    await openSheet(tester);

    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Breakfast');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Breakfast'), findsOneWidget);

    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(favourites.favourites, hasLength(1));

    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Remove'),
      ),
    );
    await tester.pumpAndSettle();
    expect(favourites.favourites, isEmpty);
    expect(find.textContaining('No favourites yet'), findsOneWidget);
  });

  testWidgets('hidden numbers stay hidden in the sheet', (tester) async {
    final favourites = FakeFavouritesStore()..favourites.add(favourite('a'));
    await pumpApp(
      tester,
      favourites: favourites,
      prefs: await freshPrefs({kHideNumbersKey: true}),
    );
    await openSheet(tester);
    expect(find.text('Lunch'), findsOneWidget);
    expect(find.textContaining(RegExp(r'\d\s*kcal')), findsNothing);
  });

  // The sheet on its own: Home's app bar and Today card are not under test.
  for (final locale in ['en', 'vi', 'id', 'es', 'pt']) {
    testWidgets('the sheet fits at text scale 2.0 ($locale)', (tester) async {
      final favourites = FakeFavouritesStore()
        ..favourites.add(favourite('a', 'A rather long favourite name ' * 2));
      await pumpScreen(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showFavouritesSheet(context),
              child: const Icon(Icons.open_in_full),
            ),
          ),
        ),
        favourites: favourites,
        locale: Locale(locale),
        textScale: 2,
      );
      await tester.tap(find.byIcon(Icons.open_in_full));
      await tester.pumpAndSettle();
      expect(find.byType(Card), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Both dialogs opened from the sheet.
      for (final icon in [Icons.edit_outlined, Icons.delete_outline]) {
        await tester.ensureVisible(find.byIcon(icon));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(icon));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(find.byType(TextButton).last);
        await tester.pumpAndSettle();
      }
    });
  }
}
