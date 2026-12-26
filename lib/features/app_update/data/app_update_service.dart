import 'package:flutter/foundation.dart';
import 'package:in_app_update/in_app_update.dart';

/// Finds and installs new versions of the app, behind an interface so tests
/// (and platforms without Google Play) use a stand-in.
abstract class AppUpdateService {
  /// The version code of a newer version this phone can install now, or null.
  /// Never throws: not knowing is the same as having nothing to offer.
  Future<int?> availableVersion();

  /// Opens the store's update screen, which downloads the new version and
  /// restarts the app. False if it could not be opened or the update failed;
  /// a player who backs out of it changed their mind, which is not a failure.
  Future<bool> startUpdate();
}

/// Used where Google Play is not available.
class UnavailableAppUpdateService implements AppUpdateService {
  const UnavailableAppUpdateService();

  @override
  Future<int?> availableVersion() async => null;
  @override
  Future<bool> startUpdate() async => false;
}

/// Google Play in-app updates. Google Play itself knows which version is live
/// for this player (staged rollouts and testing tracks included), so there is
/// no version number to maintain on the backend. It only answers for copies
/// installed from Google Play; a sideloaded or debug build finds no update.
class PlayAppUpdateService implements AppUpdateService {
  const PlayAppUpdateService();

  @override
  Future<int?> availableVersion() async {
    try {
      final info = await InAppUpdate.checkForUpdate();
      final canStart = switch (info.updateAvailability) {
        UpdateAvailability.updateAvailable => info.immediateUpdateAllowed,
        // Started earlier but interrupted, e.g. the app was closed meanwhile.
        UpdateAvailability.developerTriggeredUpdateInProgress => true,
        _ => false,
      };
      return canStart ? info.availableVersionCode : null;
    } catch (e) {
      debugPrint('Update check failed: $e');
      return null;
    }
  }

  @override
  Future<bool> startUpdate() async {
    try {
      final result = await InAppUpdate.performImmediateUpdate();
      return result != AppUpdateResult.inAppUpdateFailed;
    } catch (e) {
      debugPrint('Update failed to start: $e');
      return false;
    }
  }
}
