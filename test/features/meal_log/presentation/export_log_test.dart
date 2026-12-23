import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/core/platform/document_saver.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/features/meal_log/domain/meal_entry.dart';
import 'package:snapcal/features/meal_log/domain/meal_log_csv.dart';
import 'package:snapcal/features/meal_log/presentation/export_log_tile.dart';
import 'package:snapcal/features/meal_log/presentation/meal_log_controller.dart';
import 'package:snapcal/l10n/app_localizations.dart';

import '../../../helpers/fakes.dart';

MealEntry entry(String id, String dateKey) {
  final t = DateTime.parse('${dateKey}T12:00:00Z');
  return MealEntry(
    id: id,
    eatenAt: t,
    dateKey: dateKey,
    meal: ScriptedMealEstimator.meal(),
    updatedAt: t,
  );
}

const _title = 'Export your log (CSV)';

/// Opens Settings and taps the export row.
Future<void> export(
  WidgetTester tester, {
  required FakeDocumentSaver saver,
  required FakeMealLogStore log,
  bool hideNumbers = false,
}) async {
  await pumpApp(
    tester,
    mealLog: log,
    prefs: await freshPrefs({kHideNumbersKey: hideNumbers}),
    overrides: [
      documentSaverProvider.overrideWithValue(saver),
      mealLogClockProvider.overrideWithValue(() => DateTime(2026, 12, 24, 9)),
    ],
  );
  await tester.tap(find.byTooltip('Settings'));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(find.text(_title), 200);
  await tester.pumpAndSettle();
  await tester.tap(find.text(_title));
  await tester.pump();
}

List<String> savedRows(FakeDocumentSaver saver) {
  final text = saver.saved.single.text;
  expect(text, startsWith(kUtf8Bom));
  return text.substring(1).trimRight().split('\r\n');
}

void main() {
  testWidgets('saves every month as ranges under a readable header', (
    tester,
  ) async {
    final saver = FakeDocumentSaver();
    final log = FakeMealLogStore()
      ..entries.add(entry('new', '2026-12-20'))
      ..entries.add(entry('old', '2026-11-02'));
    await export(tester, saver: saver, log: log);
    await tester.pumpAndSettle();

    expect(find.text('Your log was saved as a file.'), findsOneWidget);
    expect(saver.saved.single.name, 'snapcal-2026-12-24.csv');
    expect(saver.saved.single.mimeType, 'text/csv');
    final rows = savedRows(saver);
    expect(rows.first, startsWith('Date,Time eaten (UTC),Meal ID,'));
    expect(rows.first, contains('Calories: low estimate (kcal)'));
    expect(rows.first, contains('Calories: high estimate (kcal)'));
    expect(rows[1], startsWith('2026-11-02,'));
    expect(rows.last, startsWith('2026-12-20,'));
  });

  testWidgets('with numbers hidden the file has no figures and the row says '
      'so', (tester) async {
    final saver = FakeDocumentSaver();
    final log = FakeMealLogStore()..entries.add(entry('a', '2026-12-20'));
    await export(tester, saver: saver, log: log, hideNumbers: true);
    await tester.pumpAndSettle();

    expect(find.textContaining('without calories or macros. You'), findsOne);
    final rows = savedRows(saver);
    expect(rows.first.split(','), hasLength(kMealLogCsvTextColumns.length));
    expect(rows.first, isNot(contains('estimate (')));
    expect(rows.first, isNot(contains('Portion')));
  });

  testWidgets('an empty log opens no system screen', (tester) async {
    final saver = FakeDocumentSaver();
    await export(tester, saver: saver, log: FakeMealLogStore());
    await tester.pumpAndSettle();
    expect(find.text('There are no meals to export yet.'), findsOneWidget);
    expect(saver.saved, isEmpty);
  });

  testWidgets('backing out says nothing; a failed save says so', (
    tester,
  ) async {
    final saver = FakeDocumentSaver()..result = SaveDocumentResult.cancelled;
    final log = FakeMealLogStore()..entries.add(entry('a', '2026-12-20'));
    await export(tester, saver: saver, log: log);
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);

    saver.result = SaveDocumentResult.failed;
    await tester.tap(find.text(_title));
    await tester.pumpAndSettle();
    expect(find.textContaining("The file couldn't be saved"), findsOneWidget);
  });

  testWidgets('an unreadable log is reported and nothing is saved', (
    tester,
  ) async {
    final saver = FakeDocumentSaver();
    final log = _UnreadableLog()..entries.add(entry('a', '2026-12-20'));
    await export(tester, saver: saver, log: log);
    await tester.pumpAndSettle();
    expect(find.text("Couldn't load your log."), findsOneWidget);
    expect(saver.saved, isEmpty);
  });

  testWidgets('a second tap while the system screen is open does nothing', (
    tester,
  ) async {
    final saver = FakeDocumentSaver()..gate = Completer<void>();
    final log = FakeMealLogStore()..entries.add(entry('a', '2026-12-20'));
    await export(tester, saver: saver, log: log);
    await tester.tap(find.text(_title));
    await tester.pump();
    expect(saver.saved, hasLength(1));

    saver.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Your log was saved as a file.'), findsOneWidget);
  });

  test('every language has a full, distinct header', () {
    for (final locale in AppLocalizations.supportedLocales) {
      final l = lookupAppLocalizations(locale);
      final header = mealLogCsvHeader(l);
      expect(header, hasLength(kMealLogCsvColumns.length));
      expect(header.toSet(), hasLength(header.length), reason: '$locale');
      expect(
        mealLogCsvHeader(l, withAmounts: false),
        header.take(kMealLogCsvTextColumns.length),
      );
      // Units follow the column keys, so no two pairs are swapped.
      for (final (i, key) in kMealLogCsvColumns.indexed) {
        if (!key.contains('_est_')) continue;
        expect(
          header[i],
          endsWith(key.startsWith('kcal') ? '(kcal)' : '(g)'),
          reason: '$locale $key',
        );
      }
    }
  });
}

class _UnreadableLog extends FakeMealLogStore {
  @override
  Future<List<MealEntry>> all() async => throw const FormatException('broken');
}
