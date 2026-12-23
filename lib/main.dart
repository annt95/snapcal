import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snapcal/app.dart';
import 'package:snapcal/core/platform/picker_service.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/features/capture/data/picker_cache_sweeper.dart';
import 'package:snapcal/features/meal_log/data/favourites_store.dart';
import 'package:snapcal/features/meal_log/data/meal_log_store.dart';
import 'package:snapcal/features/meal_log/presentation/favourites_controller.dart';
import 'package:snapcal/features/meal_log/presentation/meal_log_controller.dart';
import 'package:snapcal/features/pro/data/revenuecat_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  enableAndroidPhotoPicker();

  final prefs = await SharedPreferences.getInstance();
  final support = await getApplicationSupportDirectory();
  final revenueCat = RevenueCatService();

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        revenueCatServiceProvider.overrideWithValue(revenueCat),
        mealLogStoreProvider.overrideWithValue(
          MealLogStore(Directory('${support.path}/meal_log')),
        ),
        favouritesStoreProvider.overrideWithValue(
          FavouritesStore(Directory('${support.path}/meal_log')),
        ),
      ],
      child: const SnapCalApp(),
    ),
  );

  // Configure RevenueCat after the first frame so SDK init never delays
  // startup (FitPix FPX-04f).
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(revenueCat.ensureConfigured());
    // Photos the picker copied last session and never got to clean up.
    unawaited(const PickerCacheSweeper().sweep());
  });
}
