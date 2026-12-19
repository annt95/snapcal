import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snapcal/app.dart';
import 'package:snapcal/core/platform/picker_service.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/features/pro/data/revenuecat_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  enableAndroidPhotoPicker();

  final prefs = await SharedPreferences.getInstance();
  final revenueCat = RevenueCatService();

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        revenueCatServiceProvider.overrideWithValue(revenueCat),
      ],
      child: const SnapCalApp(),
    ),
  );

  // Configure RevenueCat after the first frame so SDK init never delays
  // startup (FitPix FPX-04f).
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(revenueCat.ensureConfigured());
  });
}
