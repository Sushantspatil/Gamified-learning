import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/authentication/presentation/providers/auth_providers.dart';
import '../../features/profile/presentation/providers/profile_providers.dart';
import 'route_names.dart';

final splashMinimumDurationProvider = FutureProvider<void>((ref) {
  return Future<void>.delayed(const Duration(milliseconds: 2200));
});

class RouteGuards {
  RouteGuards._();

  /// Evaluates auth/onboarding state on every navigation/refresh. Returns the
  /// location to redirect to, or null to allow the requested navigation
  /// through.
  static String? redirect(Ref ref, GoRouterState state) {
    final authState = ref.read(authControllerProvider);
    final location = state.matchedLocation;
    final isAuthRoute =
        location == RouteNames.login || location == RouteNames.signup;
    final isSplash = location == RouteNames.splash;
    final isOnboarding = location == RouteNames.onboarding;
    final isTutorial = location == RouteNames.tutorial;
    final splashMinimumDurationState = ref.read(splashMinimumDurationProvider);

    if (splashMinimumDurationState.isLoading &&
        !splashMinimumDurationState.hasValue) {
      return isSplash ? null : RouteNames.splash;
    }

    // Only force the splash screen while auth has genuinely never resolved
    // (no previous value at all). Controllers that mutate already-resolved
    // state (e.g. updateDisplayName) use copyWithPrevious, so isLoading can
    // be true here with hasValue also true — that must NOT be treated as
    // "still resolving", or it would yank the user off whatever screen
    // they're on mid-mutation.
    if (!isAuthRoute && authState.isLoading && !authState.hasValue) {
      return isSplash ? null : RouteNames.splash;
    }

    final isLoggedIn = authState.valueOrNull != null;

    if (!isLoggedIn) {
      return isAuthRoute ? null : RouteNames.login;
    }

    final profileState = ref.read(profileControllerProvider);
    final profile = profileState.valueOrNull;

    if (profileState.isLoading && !profileState.hasValue) {
      return isSplash ? null : RouteNames.splash;
    }

    // While a returning user's profile is still loading on Splash or Login
    // (after ProfileController previously resolved to `null` while logged out),
    // hold on the current screen instead of flashing Profile Setup for a frame.
    if ((isSplash || location == RouteNames.login) &&
        profileState.isLoading &&
        profile == null) {
      return null;
    }

    // The profile could not be loaded and nothing is saved for it yet. That is
    // a network problem, not a new player: do not send an existing player
    // back through setup. The profile is retried in the background and the
    // normal rules apply as soon as it arrives.
    if (profileState.hasError && profile == null) {
      final gate = isAuthRoute || isSplash || isOnboarding || isTutorial;
      return gate ? RouteNames.dashboard : null;
    }

    final hasCompletedProfile = profile?.profileSetupCompleted ?? false;
    final hasCompletedTutorial = profile?.tutorialCompleted ?? false;

    if (!hasCompletedProfile) {
      return isOnboarding ? null : RouteNames.onboarding;
    }

    if (!hasCompletedTutorial) {
      return isTutorial ? null : RouteNames.tutorial;
    }

    if (isAuthRoute || isSplash || isOnboarding || isTutorial) {
      return RouteNames.dashboard;
    }

    return null;
  }
}
