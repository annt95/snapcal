import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/meal_log/data/meal_log_store.dart';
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

  test('delete removes the entry; an unknown id changes nothing', () async {
    final saved = await controller().save(ScriptedMealEstimator.meal());
    await controller().delete('nope');
    expect(await ids(), [saved.id]);
    await controller().delete(saved.id);
    expect(await ids(), isEmpty);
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
      controller().delete(saved.id),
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

  test('only today\'s entries are listed', () async {
    final old = await controller().save(ScriptedMealEstimator.meal());
    now = DateTime(2026, 12, 21, 8);
    container.invalidate(mealLogTodayProvider);
    expect(await ids(), isEmpty);
    // Yesterday's entry is not deletable from today's list.
    await controller().delete(old.id);
    expect(store.entries, hasLength(1));
  });
}
