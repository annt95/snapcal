import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/features/estimate/presentation/meal_result_screen.dart';
import 'package:snapcal/features/home/presentation/home_screen.dart';
import 'package:snapcal/features/meal_log/presentation/manual_entry_screen.dart';

import '../../../helpers/fakes.dart';

Future<void> openForm(WidgetTester tester, String addLabel) async {
  await tester.scrollUntilVisible(find.text(addLabel), 100);
  await tester.ensureVisible(find.text(addLabel));
  await tester.pumpAndSettle();
  await tester.tap(find.text(addLabel));
  await tester.pumpAndSettle();
  expect(find.byType(ManualEntryScreen), findsOneWidget);
}

/// Fields in order: name, then value and high end for kcal, protein, carbs, fat.
Future<void> type(WidgetTester tester, int index, String text) =>
    tester.enterText(find.byType(TextField).at(index), text);

Future<void> save(WidgetTester tester, [String label = 'Save to log']) async {
  await tester.ensureVisible(find.text(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('save adds to Today without an estimate or a scan', (
    tester,
  ) async {
    final store = FakeMealLogStore();
    final favourites = FakeFavouritesStore();
    await pumpApp(tester, mealLog: store, favourites: favourites);
    tester.view.physicalSize = const Size(360, 2400);
    await openForm(tester, 'Add manually');
    await type(tester, 0, 'Rice bowl');
    await type(tester, 1, '500');
    await save(tester);

    expect(find.byType(HomeScreen), findsOneWidget);
    final meal = store.entries.single.meal;
    expect(meal.source, MealSource.manual);
    expect(meal.items.single.kcal, const NutrientRange(400, 600));
    expect(find.text('Rice bowl'), findsOneWidget);
    expect(find.text('400–600 kcal'), findsNWidgets(2));
    // No macro was typed, so none is claimed; the scan count is untouched.
    expect(find.textContaining('Protein'), findsNothing);
    expect(find.text('3 free AI scans left today'), findsOneWidget);

    await tester.tap(find.text('Rice bowl'));
    await tester.pumpAndSettle();
    expect(find.byType(MealEntryScreen), findsOneWidget);
    expect(find.text('Your entry'), findsOneWidget);
    expect(find.text('Estimate'), findsNothing);
    expect(find.text('Set grams'), findsNothing);
    expect(find.text('0 g'), findsNothing);
    await tester.tap(find.text('Large'));
    await tester.pump();
    await tester.tap(find.text('Save as favourite'));
    await tester.pumpAndSettle();
    expect(favourites.favourites.single.meal.source, MealSource.manual);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(store.entries, isEmpty);
  });

  testWidgets('messages for missing and bad values; nothing is saved', (
    tester,
  ) async {
    final store = FakeMealLogStore();
    await pumpApp(tester, mealLog: store);
    tester.view.physicalSize = const Size(360, 2400);
    await openForm(tester, 'Add manually');
    await save(tester);
    expect(find.text('Enter a name.'), findsOneWidget);
    expect(find.text('Enter the calories.'), findsOneWidget);
    await type(tester, 0, 'Tea');
    await type(tester, 1, '9000');
    await type(tester, 3, 'lots');
    await save(tester);
    expect(find.textContaining('from 0 to 5,000'), findsOneWidget);
    expect(find.textContaining('Use digits'), findsOneWidget);
    expect(store.entries, isEmpty);
    expect(find.byType(ManualEntryScreen), findsOneWidget);
  });

  testWidgets('a failed write keeps the form and says so', (tester) async {
    final store = FakeMealLogStore()
      ..writeError = const FileSystemException('full');
    await pumpApp(tester, mealLog: store);
    tester.view.physicalSize = const Size(360, 2400);
    await openForm(tester, 'Add manually');
    await type(tester, 0, 'Tea');
    await type(tester, 1, '10');
    await save(tester);
    expect(find.text("Couldn't save. Try again."), findsOneWidget);
    expect(find.byType(ManualEntryScreen), findsOneWidget);
  });

  for (final width in [320.0, 360.0]) {
    for (final (code, add) in [
      ('en', 'Add manually'),
      ('vi', 'Nhập thủ công'),
      ('id', 'Tambah manual'),
      ('es', 'Agregar a mano'),
      ('pt', 'Adicionar manualmente'),
    ]) {
      testWidgets('$code form, ${width.toInt()} px, scale 2.0: no overflow', (
        tester,
      ) async {
        await pumpApp(tester, locale: Locale(code), textScale: 2.0);
        tester.view.physicalSize = Size(width, 640);
        await tester.pumpAndSettle();
        await openForm(tester, add);
        await tester.ensureVisible(find.byType(FilledButton));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(FilledButton));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }
}
