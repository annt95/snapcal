import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/meal_log/data/favourites_store.dart';
import 'package:snapcal/features/meal_log/domain/favourite.dart';
import 'package:snapcal/features/meal_log/domain/meal_entry.dart';
import 'package:snapcal/features/meal_log/presentation/meal_log_controller.dart';

/// Overridden in `main` after `getApplicationSupportDirectory()`.
final favouritesStoreProvider = Provider<FavouritesStore>(
  (ref) => throw UnimplementedError('override in main'),
);

/// The favourites, oldest first. "Add again" is not here: it is
/// `MealLogController.save` with the favourite's meal.
class FavouritesController extends AsyncNotifier<List<Favourite>> {
  FavouritesStore get _store => ref.read(favouritesStoreProvider);

  @override
  Future<List<Favourite>> build() => _store.list();

  Future<void> add(MealEstimate meal) async {
    await _store.add(
      Favourite(
        id: newMealId(ref.read(mealLogClockProvider)()),
        name: Favourite.defaultName(meal),
        meal: meal,
      ),
    );
    state = AsyncData(await _store.list());
  }

  Future<void> rename(String id, String name) async {
    await _store.rename(id, name);
    state = AsyncData(await _store.list());
  }

  Future<void> remove(String id) async {
    await _store.remove(id);
    state = AsyncData(await _store.list());
  }
}

final favouritesProvider =
    AsyncNotifierProvider<FavouritesController, List<Favourite>>(
      FavouritesController.new,
    );
