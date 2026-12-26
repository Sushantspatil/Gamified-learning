import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skillverse_app/core/providers/core_providers.dart';
import 'package:skillverse_app/core/storage/local_storage_service.dart';
import 'package:skillverse_app/features/app_update/application/app_update_providers.dart';
import 'package:skillverse_app/features/app_update/data/app_update_service.dart';
import 'package:skillverse_app/features/app_update/presentation/app_update_host.dart';

class _FakeUpdates implements AppUpdateService {
  _FakeUpdates(this.version);

  int? version;
  bool starts = true;
  int checks = 0;
  int started = 0;

  /// When set, the check waits for it (a slow answer from Google Play).
  Completer<void>? gate;

  @override
  Future<int?> availableVersion() async {
    checks++;
    await gate?.future;
    return version;
  }

  @override
  Future<bool> startUpdate() async {
    started++;
    return starts;
  }
}

final _dialog = find.byKey(const Key('app_update_dialog'));
final _later = find.byKey(const Key('app_update_later'));
final _update = find.byKey(const Key('app_update_now'));

void main() {
  late LocalStorageService storage;
  late DateTime now;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    storage = await LocalStorageService.create();
    now = DateTime(2026, 3, 10, 10);
  });

  Future<void> openApp(WidgetTester tester, _FakeUpdates updates) async {
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(), // each call is a fresh launch
        overrides: [
          localStorageServiceProvider.overrideWithValue(storage),
          appUpdateServiceProvider.overrideWithValue(updates),
          appUpdateClockProvider.overrideWithValue(() => now),
        ],
        child: const MaterialApp(
          home: AppUpdateHost(child: Scaffold(body: Text('Tabs'))),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> resume(WidgetTester tester) async {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
  }

  void startGame(WidgetTester tester) {
    unawaited(
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .push(
            MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('Game')),
            ),
          ),
    );
  }

  testWidgets('no popup when the app is up to date', (tester) async {
    await openApp(tester, _FakeUpdates(null));
    expect(_dialog, findsNothing);
  });

  testWidgets('Update opens the store update', (tester) async {
    final updates = _FakeUpdates(8);
    await openApp(tester, updates);
    expect(_dialog, findsOneWidget);

    await tester.tap(_update);
    await tester.pumpAndSettle();
    expect(updates.started, 1);
    expect(_dialog, findsNothing);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('says so when the update cannot start', (tester) async {
    await openApp(tester, _FakeUpdates(8)..starts = false);
    await tester.tap(_update);
    await tester.pumpAndSettle();
    expect(find.textContaining('could not start'), findsOneWidget);
  });

  testWidgets('Later pauses that version for three days', (tester) async {
    final updates = _FakeUpdates(8);
    await openApp(tester, updates);
    await tester.tap(_later);
    await tester.pumpAndSettle();
    expect(updates.started, 0);

    now = now.add(const Duration(days: 2, hours: 23));
    await openApp(tester, updates);
    expect(_dialog, findsNothing);

    now = now.add(const Duration(hours: 1));
    await openApp(tester, updates);
    expect(_dialog, findsOneWidget);
  });

  testWidgets('a newer version is suggested despite Later', (tester) async {
    final updates = _FakeUpdates(8);
    await openApp(tester, updates);
    await tester.tap(_later);
    await tester.pumpAndSettle();

    updates.version = 9;
    await openApp(tester, updates);
    expect(_dialog, findsOneWidget);
  });

  testWidgets('dismissing by tapping outside counts as Later', (tester) async {
    final updates = _FakeUpdates(8);
    await openApp(tester, updates);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(_dialog, findsNothing);

    now = now.add(AppUpdatePrompt.checkEvery);
    await resume(tester);
    expect(updates.checks, 2);
    expect(_dialog, findsNothing);
  });

  testWidgets('checks again when the app comes back', (tester) async {
    final updates = _FakeUpdates(null);
    await openApp(tester, updates);

    updates.version = 8;
    for (var i = 0; i < 5; i++) {
      await resume(tester); // too soon: Google Play is not asked again
    }
    expect(updates.checks, 1);

    now = now.add(AppUpdatePrompt.checkEvery);
    await resume(tester);
    expect(updates.checks, 2);
    expect(_dialog, findsOneWidget);

    await resume(tester); // already open: no second popup
    expect(_dialog, findsOneWidget);
  });

  testWidgets('never appears over a game', (tester) async {
    final updates = _FakeUpdates(8)..gate = Completer<void>();
    await openApp(tester, updates);
    startGame(tester);
    await tester.pumpAndSettle();

    updates.gate!.complete(); // Google Play answers after the game started
    await tester.pumpAndSettle();
    expect(find.text('Game'), findsOneWidget);
    expect(_dialog, findsNothing);

    await resume(tester);
    expect(_dialog, findsNothing);
    expect(updates.checks, 1);

    // Back on the tabs: suggested at the next chance.
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    await resume(tester);
    expect(_dialog, findsOneWidget);
  });

  group('Google Play', () {
    const channel = MethodChannel('de.ffuf.in_app_update/methods');
    const service = PlayAppUpdateService();
    late Future<Object?> Function(MethodCall call) reply;

    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) => reply(call));
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    });

    void playSays({required int availability, bool allowed = true}) {
      reply = (_) async => {
        'updateAvailability': availability,
        'immediateAllowed': allowed,
        'flexibleAllowed': allowed,
        'availableVersionCode': 8,
        'installStatus': 0,
        'packageName': 'com.skillnova.learn',
        'updatePriority': 0,
      };
    }

    test('reports only versions this phone can install', () async {
      playSays(availability: 2);
      expect(await service.availableVersion(), 8);
      playSays(availability: 2, allowed: false);
      expect(await service.availableVersion(), isNull);
      playSays(availability: 1);
      expect(await service.availableVersion(), isNull);
      playSays(availability: 3, allowed: false); // interrupted earlier
      expect(await service.availableVersion(), 8);
    });

    test('a failed check offers nothing', () async {
      reply = (_) async => throw PlatformException(code: 'TASK_FAILURE');
      expect(await service.availableVersion(), isNull);
    });

    test('backing out of the update is not a failure', () async {
      reply = (_) async => throw PlatformException(code: 'USER_DENIED_UPDATE');
      expect(await service.startUpdate(), isTrue);
      reply = (_) async =>
          throw PlatformException(code: 'IN_APP_UPDATE_FAILED');
      expect(await service.startUpdate(), isFalse);
    });
  });
}
