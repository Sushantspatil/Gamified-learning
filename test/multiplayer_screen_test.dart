import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skillverse_app/app/theme/app_theme.dart';
import 'package:skillverse_app/core/providers/core_providers.dart';
import 'package:skillverse_app/core/storage/local_storage_service.dart';
import 'package:skillverse_app/features/authentication/presentation/providers/auth_providers.dart';
import 'package:skillverse_app/features/multiplayer/presentation/screens/multiplayer_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'mocks/auth_mock_datasource.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late LocalStorageService storage;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    storage = await LocalStorageService.create();
  });

  Widget buildSubject({ThemeData? theme}) {
    return ProviderScope(
      overrides: [
        localStorageServiceProvider.overrideWithValue(storage),
        authDatasourceProvider.overrideWithValue(AuthMockDatasource()),
      ],
      child: MaterialApp(
        theme: theme ?? AppTheme.darkTheme,
        home: const MultiplayerScreen(),
      ),
    );
  }

  group('MultiplayerScreen — Hub, Lobby, Arena & Podium', () {
    testWidgets('create room -> lobby -> play match -> podium flow', (
      tester,
    ) async {
      await tester.pumpWidget(buildSubject());
      await tester.pumpAndSettle();

      // 1. Hub
      expect(find.text('Multiplayer Rooms'), findsOneWidget);
      expect(find.text('Create a Room'), findsOneWidget);
      expect(find.text('Join with Code'), findsOneWidget);

      // 2. Create Room -> Lobby
      final createBtn = find.byKey(const Key('mp-create-room-btn'));
      await tester.ensureVisible(createBtn);
      await tester.tap(createBtn);
      await tester.pumpAndSettle();

      expect(find.text('Room Lobby'), findsOneWidget);
      expect(find.text('ROOM CODE'), findsOneWidget);
      expect(find.byKey(const Key('mp-start-match-btn')), findsOneWidget);

      // 3. Start Match -> Arena
      await tester.tap(find.byKey(const Key('mp-start-match-btn')));
      await tester.pumpAndSettle();

      expect(find.text('Question 1 / 3'), findsOneWidget);

      // Answer all 3 questions
      await tester.tap(find.text('Balance Sheet'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(find.text('Question 2 / 3'), findsOneWidget);
      await tester.tap(find.text('Intangible Fixed Asset'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(find.text('Question 3 / 3'), findsOneWidget);
      await tester.tap(
        find.text(
          'Debit all expenses and losses, Credit all incomes and gains',
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      // 4. Podium
      expect(find.text('Match Complete!'), findsOneWidget);
      expect(find.byKey(const Key('mp-play-again-btn')), findsOneWidget);
    });

    testWidgets('join room enters lobby as guest with Ready toggle', (
      tester,
    ) async {
      await tester.pumpWidget(buildSubject());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Join with Code'));
      await tester.pumpAndSettle();

      final codeField = find.byKey(const Key('mp-join-code-field'));
      await tester.ensureVisible(codeField);
      await tester.enterText(codeField, 'SKV99Z');

      final joinBtn = find.byKey(const Key('mp-join-room-btn'));
      await tester.ensureVisible(joinBtn);
      await tester.tap(joinBtn);
      await tester.pumpAndSettle();

      expect(find.text('Room Lobby'), findsOneWidget);
      expect(find.text('SKV99Z'), findsOneWidget);
      expect(find.byKey(const Key('mp-toggle-ready-btn')), findsOneWidget);
      expect(find.text('Get Ready'), findsOneWidget);

      await tester.tap(find.byKey(const Key('mp-toggle-ready-btn')));
      await tester.pumpAndSettle();
      expect(find.text('Ready ✓ (Tap to unready)'), findsOneWidget);
    });

    testWidgets('responsive layout on small screen (360x640) in light theme', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(buildSubject(theme: AppTheme.lightTheme));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Multiplayer Rooms'), findsOneWidget);
    });
  });
}
