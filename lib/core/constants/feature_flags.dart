/// Compile-time feature flags for safely developing and testing upcoming
/// features without exposing unfinished UI in production builds.
class FeatureFlags {
  FeatureFlags._();

  /// Enables the Multiplayer Rooms entry point on the Dashboard.
  /// Pass `--dart-define=ENABLE_MULTIPLAYER=true` during development/testing.
  static const bool enableMultiplayer = bool.fromEnvironment(
    'ENABLE_MULTIPLAYER',
    defaultValue: false,
  );
}
