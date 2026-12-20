import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/meal_log/data/meal_log_store.dart';
import 'package:snapcal/features/meal_log/domain/meal_entry.dart';
import 'package:snapcal/features/meal_log/presentation/meal_log_controller.dart';

import '../../../helpers/fakes.dart';

void main() {
  late FakeMealLogStore store;
  late DateTime now;
  late ProviderContainer container;

  setUp(() {
    store = FakeMealLogStore();
    now = DateTime(2026, 12, 20, 12);
    container = ProviderContainer(
      overrides: [
        mealLogStoreProvider.overrideWithValue(store),
        mealLogClockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(container.dispose);
  });

  MealLogController controller() =>
      container.read(mealLogTodayProvider.notifier);
  Future<List<String>> ids() async => [
    for (final e in await container.read(mealLogTodayProvider.future)) e.id,
  ];

  test('save adds today\'s entry with the local day and UTC time', () async {
    expect(await ids(), isEmpty);
    final saved = await controller().save(ScriptedMealEstimator.meal());
    expect(saved.dateKey, '2026-12-20');
    expect(saved.eatenAt, now.toUtc());
    expect(await ids(), [saved.id]);
    expect(store.entries, hasLength(1));
  });

  test('saveChanges keeps id, day and time; bumps updatedAt', () async {
    final saved = await controller().save(ScriptedMealEstimator.meal());
    now = DateTime(2026, 12, 20, 15);
    await controller().saveChanges(saved);
    final back = store.entries.single;
    expect(back.id, saved.id);
    expect(back.eatenAt, saved.eatenAt);
    expect(back.updatedAt, now.toUtc());
  });

  test('delete removes the entry; a missing entry returns false', () async {
    final saved = await controller().save(ScriptedMealEstimator.meal());
    final ghost = MealEntry(
      id: 'nope',
      eatenAt: saved.eatenAt,
      dateKey: saved.dateKey,
      meal: saved.meal,
      updatedAt: saved.updatedAt,
    );
    expect(await controller().delete(ghost), isFalse);
    expect(await ids(), [saved.id]);
    expect(await controller().delete(saved), isTrue);
    expect(await ids(), isEmpty);
    expect(store.entries, isEmpty);
    expect(await controller().delete(saved), isFalse);
    expect(await controller().saveChanges(saved), isFalse);
    expect(store.entries, isEmpty);
  });

  test('a failed write throws and leaves the list as it was', () async {
    final saved = await controller().save(ScriptedMealEstimator.meal());
    store.writeError = const MealLogWriteException('disk');
    await expectLater(
      controller().save(ScriptedMealEstimator.meal()),
      throwsA(isA<MealLogWriteException>()),
    );
    await expectLater(
      controller().delete(saved),
      throwsA(isA<MealLogWriteException>()),
    );
    expect(await ids(), [saved.id]);
  });

  test(
    'a meal saved at 23:59 on the last day of a month stays in it',
    () async {
      now = DateTime(2026, 12, 31, 23, 59);
      final saved = await controller().save(ScriptedMealEstimator.meal());
      expect(saved.dateKey, '2026-12-31');
      expect(await ids(), [saved.id]);

      // After midnight the new day starts empty (and reads the next month).
      now = DateTime(2027, 1, 1, 0, 1);
      container.invalidate(mealLogTodayProvider);
      expect(await ids(), isEmpty);
      final next = await controller().save(ScriptedMealEstimator.meal());
      expect(next.dateKey, '2027-01-01');
      expect(await ids(), [next.id]);
      expect(store.entries, hasLength(2));
    },
  );

  test('an entry from yesterday can be edited and deleted', () async {
    final old = await controller().save(ScriptedMealEstimator.meal());
    now = DateTime(2026, 12, 21, 8);
    container.invalidate(mealLogTodayProvider);
    expect(await ids(), isEmpty);

    now = DateTime(2026, 12, 21, 9);
    expect(await controller().saveChanges(old), isTrue);
    expect(store.entries.single.dateKey, '2026-12-20');
    expect(store.entries.single.updatedAt, now.toUtc());
    expect(await ids(), isEmpty);

    expect(await controller().delete(old), isTrue);
    expect(store.entries, isEmpty);
  });

  test('only today\'s entries are listed', () async {
    await controller().save(ScriptedMealEstimator.meal());
    now = DateTime(2026, 12, 21, 8);
    container.invalidate(mealLogTodayProvider);
    expect(await ids(), isEmpty);
    expect(store.entries, hasLength(1));
  });

  test('a failed read after midnight is retried on the next resume', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    void resume() {
      // resumed-to-resumed is not a change, so step out of it first.
      WidgetsBinding.instance.handleAppLifecycleStateChanged(
        AppLifecycleState.inactive,
      );
      WidgetsBinding.instance.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      );
    }

    final tomorrow = _entryOnSync('2026-12-21', store);
    expect(await ids(), isEmpty);

    now = DateTime(2026, 12, 21, 8);
    store.failNextRead = true;
    resume();
    await Future<void>.delayed(Duration.zero);
    // Still the old day on screen, and the failure did not surface as error.
    expect(container.read(mealLogTodayProvider).value, isEmpty);

    resume();
    await Future<void>.delayed(Duration.zero);
    expect(container.read(mealLogTodayProvider).value, [tomorrow]);
  });

  testWidgets('a midnight timer that fires on the same day re-arms', (
    tester,
  ) async {
    final tomorrow = _entryOnSync('2026-12-21', store);
    // Own container: the pending midnight timer must be cancelled before the
    // test ends, which the shared one (disposed in tearDown) does too late.
    final local = ProviderContainer(
      overrides: [
        mealLogStoreProvider.overrideWithValue(store),
        mealLogClockProvider.overrideWithValue(() => now),
      ],
    );
    local.read(mealLogTodayProvider);
    await tester.pump();
    expect(local.read(mealLogTodayProvider).value, isEmpty);

    // First timer fires with the clock unchanged (clock change / DST).
    await tester.pump(const Duration(hours: 12, seconds: 1));
    expect(local.read(mealLogTodayProvider).value, isEmpty);

    // The device date really moves on; the re-armed timer must notice.
    now = DateTime(2026, 12, 21, 0, 0, 5);
    await tester.pump(const Duration(hours: 12, seconds: 1));
    await tester.pump();
    expect(local.read(mealLogTodayProvider).value, [tomorrow]);
    local.dispose();
  });
}

MealEntry _entryOnSync(String dateKey, FakeMealLogStore store) {
  final at = DateTime.parse('${dateKey}T10:00:00');
  final entry = MealEntry(
    id: 'future-$dateKey',
    eatenAt: at.toUtc(),
    dateKey: dateKey,
    meal: ScriptedMealEstimator.meal(),
    updatedAt: at.toUtc(),
  );
  store.entries.add(entry);
  return entry;
}
