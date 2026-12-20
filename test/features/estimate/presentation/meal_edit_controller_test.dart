import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/features/estimate/domain/portion.dart';
import 'package:snapcal/features/estimate/presentation/meal_edit_controller.dart';

EstimatedItem item(String name, double kcalLow, double kcalHigh) =>
    EstimatedItem(
      name: name,
      grams: const NutrientRange(150, 250),
      kcal: NutrientRange(kcalLow, kcalHigh),
      protein: const NutrientRange(10, 20),
      carbs: const NutrientRange(20, 40),
      fat: const NutrientRange(5, 10),
    );

void main() {
  final meal = MealEstimate(
    items: [item('a', 400, 600), item('b', 100, 200), item('c', 50, 80)],
    confidence: EstimateConfidence.medium,
  );

  late ProviderContainer container;
  late ProviderListenable<MealEditState> provider;

  MealEditController notifier() =>
      container.read(mealEditControllerProvider(meal).notifier);
  MealEditState state() => container.read(mealEditControllerProvider(meal));

  setUp(() {
    container = ProviderContainer();
    addTearDown(container.dispose);
    provider = mealEditControllerProvider(meal);
    container.listen(provider, (_, _) {});
  });

  test('starts unedited', () {
    expect(state().isEdited, isFalse);
    expect(state().edited.totals.kcal, meal.totals.kcal);
  });

  test('portion changes always start from the original item', () {
    notifier().setPortion(0, PortionSize.small);
    notifier().setPortion(0, PortionSize.large);
    expect(state().edited.items[0].kcal, const NutrientRange(500, 750));
    expect(state().edited.items[0].portion, 1.25);
    expect(state().isEdited, isTrue);
  });

  test('removing then scaling still reads the right original item', () {
    notifier().remove(0);
    notifier().setPortion(0, PortionSize.large); // now item "b"
    expect(state().edited.items.map((i) => i.name), ['b', 'c']);
    expect(state().edited.items[0].kcal, const NutrientRange(120, 250));
  });

  test('a rename survives a later portion change', () {
    notifier().rename(1, 'Soup');
    notifier().setPortion(1, PortionSize.large);
    expect(state().edited.items[1].name, 'Soup');
    expect(state().edited.items[1].kcal, const NutrientRange(120, 250));
  });

  test('typed grams scale from the model guess; junk is ignored', () {
    notifier().setGrams(0, 100); // guess mid is 200 g
    expect(state().edited.items[0].portion, 0.5);
    notifier().setGrams(0, 0);
    notifier().setGrams(0, double.nan);
    expect(state().edited.items[0].portion, 0.5);
  });

  test('the last item is kept and resetAll undoes everything', () {
    notifier().remove(0);
    notifier().remove(0);
    notifier().remove(0);
    expect(state().edited.items, hasLength(1));
    notifier().rename(0, 'x');
    notifier().resetAll();
    expect(state().edited.items.map((i) => i.name), ['a', 'b', 'c']);
    expect(state().isEdited, isFalse);
  });

  test('out-of-range indexes change nothing', () {
    notifier().setPortion(9, PortionSize.large);
    notifier().rename(-1, 'x');
    notifier().remove(7);
    expect(state().isEdited, isFalse);
  });
}
