import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/features/capture/domain/prepared_photo.dart';
import 'package:snapcal/features/estimate/presentation/meal_result_screen.dart';
import 'package:snapcal/features/home/presentation/home_screen.dart';
import 'package:snapcal/features/onboarding/presentation/blocked_screen.dart';
import 'package:snapcal/features/onboarding/presentation/onboarding_screen.dart';
import 'package:snapcal/features/pro/domain/paywall_source.dart';
import 'package:snapcal/features/pro/presentation/paywall_screen.dart';
import 'package:snapcal/features/pro/presentation/privacy_screen.dart';
import 'package:snapcal/features/pro/presentation/settings_screen.dart';

/// Where onboarding sends [location], or null to stay. The privacy policy
/// stays readable at every step.
String? onboardingRedirect(OnboardingState state, String location) {
  if (location == '/privacy') return null;
  if (state.blocked) return location == '/blocked' ? null : '/blocked';
  if (!state.done) return location == '/onboarding' ? null : '/onboarding';
  return location == '/onboarding' || location == '/blocked' ? '/' : null;
}

final routerProvider = Provider<GoRouter>((ref) {
  // The router re-runs `redirect` whenever the age answer or onboarding
  // progress changes.
  final refresh = ValueNotifier<int>(0);
  ref.listen(onboardingProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);
  return GoRouter(
    refreshListenable: refresh,
    redirect: (context, state) =>
        onboardingRedirect(ref.read(onboardingProvider), state.uri.path),
    routes: [
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/blocked',
        builder: (context, state) => const BlockedScreen(),
      ),
      GoRoute(
        path: '/paywall',
        builder: (context, state) => PaywallScreen(
          source: PaywallSource.fromWire(
            state.uri.queryParameters[kPaywallSourceQueryKey],
          ),
        ),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/privacy',
        builder: (context, state) => const PrivacyScreen(),
      ),
      GoRoute(
        path: '/',
        builder: (context, state) => const HomeScreen(),
        routes: [
          GoRoute(
            path: 'meal',
            // `extra` (the prepared photo) is lost on process death or a deep
            // link: back to Home.
            redirect: (context, state) =>
                state.extra is! PreparedPhoto ? '/' : null,
            builder: (context, state) =>
                MealResultScreen(photo: state.extra! as PreparedPhoto),
          ),
          GoRoute(
            path: 'meal/entry/:id',
            builder: (context, state) =>
                MealEntryScreen(entryId: state.pathParameters['id']!),
          ),
        ],
      ),
    ],
  );
});
