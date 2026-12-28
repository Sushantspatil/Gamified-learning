import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skillverse_app/app/theme/app_theme.dart';
import 'package:skillverse_app/core/errors/app_exception.dart';
import 'package:skillverse_app/core/providers/core_providers.dart';
import 'package:skillverse_app/core/storage/local_storage_service.dart';
import 'mocks/auth_mock_datasource.dart';
import 'package:skillverse_app/features/authentication/data/models/user_model.dart';
import 'package:skillverse_app/features/authentication/domain/entities/app_user.dart';
import 'package:skillverse_app/features/authentication/presentation/providers/auth_providers.dart';
import 'mocks/chapter_mock_datasource.dart';
import 'package:skillverse_app/features/chapters/presentation/providers/chapter_providers.dart';
import 'package:skillverse_app/features/daily_missions/data/datasources/daily_mission_datasource.dart';
import 'package:skillverse_app/features/daily_missions/data/models/daily_mission_model.dart';
import 'package:skillverse_app/features/daily_missions/presentation/providers/daily_mission_providers.dart';
import 'package:skillverse_app/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'mocks/learning_path_mock_datasource.dart';
import 'package:skillverse_app/features/learning_paths/presentation/providers/learning_path_providers.dart';
import 'mocks/profile_mock_datasource.dart';
import 'package:skillverse_app/features/profile/presentation/providers/profile_providers.dart';
import 'mocks/streak_mock_datasource.dart';
import 'package:skillverse_app/features/streaks/data/datasources/remote/streak_rewards_remote_datasource.dart';
import 'package:skillverse_app/features/streaks/domain/entities/streak_rewards.dart';
import 'package:skillverse_app/features/streaks/presentation/providers/streak_providers.dart';
import 'package:skillverse_app/features/streaks/presentation/providers/streak_rewards_providers.dart';
import 'mocks/wallet_mock_datasource.dart';
import 'package:skillverse_app/features/wallet/presentation/providers/wallet_providers.dart';

/// No streak rewards (keeps this test off the network).
class _NoStreakRewards implements StreakRewardsRemoteDatasource {
  @override
  Future<StreakRewards?> fetch() async => null;
  @override
  Future<void> claim(int days) async {}
  @override
  Future<void> buyFreeze() async {}
}

/// A signed-in player (goals are only loaded for someone who is signed in).
class _SignedInAuth extends AuthController {
  @override
  Future<AppUser?> build() async => const UserModel(
    id: 'mock-user-0',
    email: 'test@example.com',
    displayName: 'Test User',
  );
}

/// A stand-in for the backend's daily goals: keeps the goals in memory and
/// "pays" a claim by flipping the goal to claimed.
class _FakeGoals implements DailyMissionDatasource {
  _FakeGoals(this.goals);

  List<DailyMissionModel> goals;
  final claims = <String>[];
  Object? claimError;
  int reads = 0;

  @override
  Future<List<DailyMissionModel>> getTodayMissions(String userId) async {
    reads++;
    return goals;
  }

  @override
  Future<DailyMissionModel> recordQuizCompleted(String userId) =>
      throw UnsupportedError('not used');

  @override
  Future<void> claimMission(String userId, String missionId) async {
    claims.add(missionId);
    final error = claimError;
    if (error != null) throw error;
    goals = [
      for (final g in goals)
        if (g.id == missionId)
          DailyMissionModel(
            id: g.id,
            title: g.title,
            targetCount: g.targetCount,
            progressCount: g.progressCount,
            coinReward: g.coinReward,
            currency: g.currency,
            claimed: true,
          )
        else
          g,
    ];
  }
}

DailyMissionModel _goal(
  String id,
  String title, {
  required int target,
  required int progress,
  int reward = 20,
  String currency = 'coins',
  bool claimed = false,
}) => DailyMissionModel(
  id: id,
  title: title,
  targetCount: target,
  progressCount: progress,
  coinReward: reward,
  currency: currency,
  claimed: claimed,
);

Future<void> _show(WidgetTester tester, _FakeGoals goals) async {
  SharedPreferences.setMockInitialValues({});
  final storage = await LocalStorageService.create();
  tester.view.physicalSize = const Size(720, 2400);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    routes: [GoRoute(path: '/', builder: (_, _) => const DashboardScreen())],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        localStorageServiceProvider.overrideWithValue(storage),
        authDatasourceProvider.overrideWithValue(AuthMockDatasource()),
        authControllerProvider.overrideWith(_SignedInAuth.new),
        learningPathDatasourceProvider.overrideWithValue(
          LearningPathMockDatasource(),
        ),
        chapterDatasourceProvider.overrideWithValue(ChapterMockDatasource()),
        profileDatasourceProvider.overrideWithValue(ProfileMockDatasource()),
        streakDatasourceProvider.overrideWithValue(StreakMockDatasource()),
        walletDatasourceProvider.overrideWithValue(WalletMockDatasource()),
        dailyMissionDatasourceProvider.overrideWithValue(goals),
        streakRewardsDatasourceProvider.overrideWithValue(_NoStreakRewards()),
      ],
      child: MaterialApp.router(
        theme: AppTheme.lightTheme,
        routerConfig: router,
      ),
    ),
  );
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Today's goals show on the home screen as one "next step" card: a reward to
/// collect first, otherwise the goal closest to done.
final _card = find.byKey(const Key('next_step_card'));
final _action = find.byKey(const Key('next_step_action'));

Future<void> _collect(WidgetTester tester) async {
  await tester.ensureVisible(_action);
  await tester.pump();
  await tester.tap(_action);
  for (var i = 0; i < 25; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  testWidgets('no goals from the server: the card is left out', (tester) async {
    await _show(tester, _FakeGoals([]));
    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(_card, findsNothing);
    expect(_action, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('offers the finished goal first, not one already collected', (
    tester,
  ) async {
    final goals = _FakeGoals([
      _goal('play_3', 'Finish 3 games', target: 3, progress: 1, reward: 40),
      _goal('play_1', 'Finish 1 game', target: 1, progress: 1),
      _goal(
        'score_100',
        'Score 100 points',
        target: 100,
        progress: 100,
        reward: 2,
        currency: 'gems',
        claimed: true,
      ),
    ]);
    await _show(tester, goals);

    expect(_card, findsOneWidget);
    expect(find.text('Daily Goal Complete!'), findsOneWidget);
    expect(find.text('Finish 1 game \u00b7 +20 coins'), findsOneWidget);
    expect(find.text('Collect +20 coins'), findsOneWidget);
    expect(find.textContaining('Score 100 points'), findsNothing);
    expect(goals.claims, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping Collect claims once and moves to the next goal', (
    tester,
  ) async {
    final goals = _FakeGoals([
      _goal('play_1', 'Finish 1 game', target: 1, progress: 1),
      _goal('play_3', 'Finish 3 games', target: 3, progress: 1, reward: 40),
    ]);
    await _show(tester, goals);
    await _collect(tester);

    expect(goals.claims, ['play_1']);
    expect(find.text('+20 coins collected!'), findsOneWidget);
    expect(find.text('Finish 3 games'), findsOneWidget);
    expect(find.text('1 of 3 \u00b7 +40 coins'), findsOneWidget);
    expect(find.textContaining('Collect +'), findsNothing);
    expect(find.text('Play now'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('collecting the last reward shows all done, with no button', (
    tester,
  ) async {
    final goals = _FakeGoals([
      _goal('play_1', 'Finish 1 game', target: 1, progress: 1),
    ]);
    await _show(tester, goals);
    await _collect(tester);

    expect(goals.claims, ['play_1']);
    expect(find.text('All goals done today!'), findsOneWidget);
    expect(_action, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a refused claim shows the reason and re-reads the goals', (
    tester,
  ) async {
    final goals =
        _FakeGoals([_goal('play_1', 'Finish 1 game', target: 1, progress: 1)])
          ..claimError = const ValidationException(
            'daily goal reward already claimed',
          );
    await _show(tester, goals);
    final readsBefore = goals.reads;
    await _collect(tester);

    expect(goals.claims, ['play_1']);
    expect(goals.reads, greaterThan(readsBefore));
    expect(find.text('daily goal reward already claimed'), findsOneWidget);
    expect(find.text('+20 coins collected!'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a claim that fails to reach the server can be tried again', (
    tester,
  ) async {
    final goals = _FakeGoals([
      _goal('play_1', 'Finish 1 game', target: 1, progress: 1),
    ])..claimError = const NetworkException('offline');
    await _show(tester, goals);
    await _collect(tester);

    expect(
      find.text('Could not collect the reward. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('+20 coins collected!'), findsNothing);
    expect(find.text('Collect +20 coins'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
