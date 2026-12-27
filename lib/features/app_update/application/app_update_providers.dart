import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../../core/storage/local_storage_service.dart';
import '../../../core/storage/storage_keys.dart';
import '../data/app_update_service.dart';

/// Google Play on Android; elsewhere no update is ever offered. Tests replace it.
final appUpdateServiceProvider = Provider<AppUpdateService>((ref) {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
    return const UnavailableAppUpdateService();
  }
  return const PlayAppUpdateService();
});

/// The clock the "Later" pause is measured with. Tests replace it.
final appUpdateClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

final appUpdatePromptProvider = Provider<AppUpdatePrompt>(
  (ref) => AppUpdatePrompt(
    service: ref.watch(appUpdateServiceProvider),
    storage: ref.watch(localStorageServiceProvider),
    now: ref.watch(appUpdateClockProvider),
  ),
);

/// Decides when to suggest an update, so the popup stays a suggestion: after
/// "Later" the same version is not mentioned again for [snooze]. A version
/// newer than the one put off is suggested straight away.
class AppUpdatePrompt {
  static const Duration snooze = Duration(days: 3);

  /// Google Play is asked at most this often while the app stays open: coming
  /// back to the app is frequent, new versions are not.
  static const Duration checkEvery = Duration(hours: 6);

  final AppUpdateService _service;
  final LocalStorageService _storage;
  final DateTime Function() _now;
  DateTime? _checkedAt;

  AppUpdatePrompt({
    required AppUpdateService service,
    required LocalStorageService storage,
    required DateTime Function() now,
  }) : _service = service,
       _storage = storage,
       _now = now;

  /// The version to suggest now, or null.
  Future<int?> versionToSuggest() async {
    final checkedAt = _checkedAt;
    if (checkedAt != null && _now().difference(checkedAt).abs() < checkEvery) {
      return null;
    }
    _checkedAt = _now();
    final version = await _service.availableVersion();
    return version == null || _isSnoozed(version) ? null : version;
  }

  bool _isSnoozed(int version) {
    final snoozedVersion = _storage.getInt(StorageKeys.updateSnoozedVersion);
    final snoozedAt = _storage.getInt(StorageKeys.updateSnoozedAt);
    if (snoozedVersion == null || snoozedAt == null) return false;
    if (version > snoozedVersion) return false;
    final since = _now().difference(
      DateTime.fromMillisecondsSinceEpoch(snoozedAt),
    );
    // Negative if the phone's clock was moved back: do not stay quiet for ever.
    return !since.isNegative && since < snooze;
  }

  /// The answer came at a bad moment (a game had started): ask again at the
  /// next chance instead of waiting for [checkEvery].
  void askAgainSoon() => _checkedAt = null;

  /// "Later".
  void putOff(int version) {
    unawaited(_storage.setInt(StorageKeys.updateSnoozedVersion, version));
    unawaited(
      _storage.setInt(
        StorageKeys.updateSnoozedAt,
        _now().millisecondsSinceEpoch,
      ),
    );
  }

  Future<bool> startUpdate() => _service.startUpdate();
}
