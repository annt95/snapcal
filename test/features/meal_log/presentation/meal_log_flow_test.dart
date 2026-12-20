import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/presentation/meal_result_screen.dart';
import 'package:snapcal/features/home/presentation/home_screen.dart';
import 'package:snapcal/features/meal_log/data/meal_log_store.dart';
import 'package:snapcal/features/meal_log/domain/meal_entry.dart';
import 'package:snapcal/features/pro/domain/free_limits.dart';

import '../../../helpers/fakes.dart';

/// Home, picks a photo, waits for the estimate: the result screen.
Future<FakeMealLogStore> openResult(WidgetTester tester) async {
  final store = FakeMealLogStore();
  final picker = FakePickerService()..result = '/cache/meal.jpg';
  await pumpApp(tester, picker: picker, mealLog: store);
  tester.view.physicalSize = const Size(360, 2400);
  await tester.tap(find.text('Snap a meal'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Choose from gallery'));
  await tester.pumpAndSettle();
  expect(find.byType(MealResultScreen), findsOneWidget);
  return store;
}

Future<void> saveToLog(WidgetTester tester) async {
  await tester.tap(find.text('Save to log'));
  await tester.pumpAndSettle();
}

Future<FakeMealLogStore> savedMeal(WidgetTester tester) async {
  final store = await openResult(tester);
  await saveToLog(tester);
  await tester.pumpAndSettle(const Duration(seconds: 5));
  return store;
}

Future<void> openEntry(WidgetTester tester) async {
  await tester.tap(find.textContaining('Phở bò'));
  await tester.pumpAndSettle();
  expect(find.byType(MealEntryScreen), findsOneWidget);
}

/// The Delete button inside the confirm dialog (the screen's own is behind it).
Finder dialogDelete() => find.descendant(
  of: find.byType(AlertDialog),
  matching: find.text('Delete'),
);

void main() {
  testWidgets('Save to log returns to Home, which lists the meal', (
    tester,
  ) async {
    final store = await openResult(tester);
    await saveToLog(tester);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('Saved to your log'), findsOneWidget);
    expect(find.text('No meals yet'), findsNothing);
    expect(find.textContaining('Phở bò'), findsOneWidget);
    // The day's total and the meal's own line.
    expect(find.text('540–820 kcal'), findsNWidgets(2));
    expect(store.entries, hasLength(1));
  });

  testWidgets('the log keeps the user\'s edits, not the model\'s guess', (
    tester,
  ) async {
    final store = await openResult(tester);
    await tester.tap(find.text('Large').first);
    await tester.pump();
    await saveToLog(tester);
    expect(store.entries.single.meal.items.first.portion, 1.25);
    expect(find.text('540–820 kcal'), findsNothing);
  });

  testWidgets('a failed save keeps the screen and says so', (tester) async {
    final store = await openResult(tester);
    store.writeError = const MealLogWriteException('disk');
    await saveToLog(tester);
    expect(find.byType(MealResultScreen), findsOneWidget);
    expect(find.text('Couldn\'t save. Try again.'), findsOneWidget);
    expect(store.entries, isEmpty);
    // The button is back: a retry saves.
    store.writeError = null;
    await saveToLog(tester);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(store.entries, hasLength(1));
  });

  testWidgets('tapping a logged meal edits it and Save changes persists', (
    tester,
  ) async {
    final store = await savedMeal(tester);
    final id = store.entries.single.id;
    await openEntry(tester);
    // Nothing edited yet: nothing to save.
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Save changes'),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('Large').first);
    await tester.pump();
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(store.entries, hasLength(1));
    final back = store.entries.single;
    expect(back.id, id);
    expect(back.meal.items.first.portion, 1.25);
    expect(find.text('540–820 kcal'), findsNothing);
  });

  testWidgets('rename in edit mode is saved', (tester) async {
    final store = await savedMeal(tester);
    await openEntry(tester);
    await tester.tap(find.text('Rename').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Noodle soup');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(store.entries.single.meal.items.first.name, 'Noodle soup');
    expect(find.textContaining('Noodle soup'), findsOneWidget);
  });

  testWidgets('Delete asks first; Cancel keeps the meal', (tester) async {
    final store = await savedMeal(tester);
    await openEntry(tester);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this meal?'), findsOneWidget);
    expect(find.text('This removes it from your log.'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(MealEntryScreen), findsOneWidget);
    expect(store.entries, hasLength(1));
  });

  testWidgets('confirming Delete removes the meal and the Home line', (
    tester,
  ) async {
    final store = await savedMeal(tester);
    await openEntry(tester);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(dialogDelete());
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(store.entries, isEmpty);
    expect(find.text('No meals yet'), findsOneWidget);
  });

  testWidgets('a failed delete says so and keeps the meal', (tester) async {
    final store = await savedMeal(tester);
    await openEntry(tester);
    store.writeError = const MealLogWriteException('disk');
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(dialogDelete());
    await tester.pumpAndSettle();
    expect(find.byType(MealEntryScreen), findsOneWidget);
    expect(find.text('Couldn\'t save. Try again.'), findsOneWidget);
    expect(store.entries, hasLength(1));
  });

  testWidgets('deleting a meal already gone says so', (tester) async {
    final store = await savedMeal(tester);
    await openEntry(tester);
    store.entries.clear();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(dialogDelete());
    await tester.pumpAndSettle();
    expect(find.text('That meal is no longer in your log.'), findsOneWidget);
    expect(find.text('Couldn\'t save. Try again.'), findsNothing);
  });

  MealEntry seeded(String id, DateTime at, MealEstimate meal) => MealEntry(
    id: id,
    eatenAt: at.toUtc(),
    dateKey: localDateKey(at),
    meal: meal,
    updatedAt: at.toUtc(),
  );

  testWidgets('a meal with more than two items shows "+N more"', (
    tester,
  ) async {
    final base = ScriptedMealEstimator.meal();
    final store = FakeMealLogStore()
      ..entries.add(
        seeded(
          'seed',
          DateTime.now(),
          MealEstimate(
            items: [...base.items, ...base.items],
            confidence: base.confidence,
          ),
        ),
      );
    await pumpApp(tester, mealLog: store);
    await tester.pumpAndSettle();
    expect(find.text('Phở bò, Quẩy +2 more'), findsOneWidget);
  });

  testWidgets('older days are not on Home', (tester) async {
    final store = FakeMealLogStore()
      ..entries.add(
        seeded(
          'old',
          DateTime.now().subtract(const Duration(days: 2)),
          ScriptedMealEstimator.meal(),
        ),
      );
    await pumpApp(tester, mealLog: store);
    await tester.pumpAndSettle();
    expect(find.text('No meals yet'), findsOneWidget);
  });
}
