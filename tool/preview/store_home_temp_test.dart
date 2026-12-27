import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';
import 'package:skillverse_app/app/router/authenticated_shell.dart';
import 'package:skillverse_app/app/router/route_names.dart';
import 'package:skillverse_app/app/theme/app_theme.dart';
import 'package:skillverse_app/core/storage/storage_keys.dart';
import 'package:skillverse_app/features/analytics/data/analytics_service.dart';
import 'package:skillverse_app/features/analytics/presentation/analytics_providers.dart';
import 'package:skillverse_app/features/authentication/domain/entities/app_user.dart';
import 'package:skillverse_app/features/authentication/presentation/providers/auth_providers.dart';
import 'package:skillverse_app/features/chapters/presentation/providers/chapter_providers.dart';
import 'package:skillverse_app/features/chapters/presentation/screens/chapter_list_screen.dart';
import 'package:skillverse_app/features/character3d/presentation/character_3d_view.dart';
import 'package:skillverse_app/features/daily_missions/domain/entities/daily_mission.dart';
import 'package:skillverse_app/features/daily_missions/presentation/providers/daily_mission_providers.dart';
import 'package:skillverse_app/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:skillverse_app/features/leaderboard/data/datasources/leaderboard_datasource.dart';
import 'package:skillverse_app/features/leaderboard/data/models/leaderboard_entry_model.dart';
import 'package:skillverse_app/features/leaderboard/data/models/leaderboard_response_model.dart';
import 'package:skillverse_app/features/leaderboard/domain/entities/leaderboard_filter.dart';
import 'package:skillverse_app/features/leaderboard/presentation/providers/leaderboard_providers.dart';
import 'package:skillverse_app/features/leaderboard/presentation/screens/leaderboard_screen.dart';
import 'package:skillverse_app/features/learning_paths/presentation/providers/learning_path_providers.dart';
import 'package:skillverse_app/features/practice/presentation/providers/practice_providers.dart';
import 'package:skillverse_app/features/practice/presentation/screens/practice_screen.dart';
import 'package:skillverse_app/features/profile/domain/entities/user_profile.dart';
import 'package:skillverse_app/features/profile/presentation/providers/profile_providers.dart';
import 'package:skillverse_app/features/questions/domain/entities/question.dart';
import 'package:skillverse_app/features/spin_wheel/presentation/screens/spin_wheel_screen.dart';
import 'package:skillverse_app/features/streaks/domain/entities/streak.dart';
import 'package:skillverse_app/features/streaks/domain/entities/streak_rewards.dart';
import 'package:skillverse_app/features/streaks/presentation/providers/streak_providers.dart';
import 'package:skillverse_app/features/streaks/presentation/providers/streak_rewards_providers.dart';
import '../../test/mocks/chapter_mock_datasource.dart';
import '../../test/mocks/learning_path_mock_datasource.dart';
import 'store_support_temp.dart';

// Hold the app's own 3D poster on screen in the absence of a native webview.
class _Still extends WebViewPlatform {
  @override
  PlatformWebViewController createPlatformWebViewController(
    PlatformWebViewControllerCreationParams p,
  ) => _Controller(p);
  @override
  PlatformNavigationDelegate createPlatformNavigationDelegate(
    PlatformNavigationDelegateCreationParams p,
  ) => _Delegate(p);
  @override
  PlatformWebViewWidget createPlatformWebViewWidget(
    PlatformWebViewWidgetCreationParams p,
  ) => _View(p);
}

class _Controller extends PlatformWebViewController {
  _Controller(super.params) : super.implementation();
  @override
  Future<void> setJavaScriptMode(dynamic mode) async {}
  @override
  Future<void> setBackgroundColor(Color color) async {}
  @override
  Future<void> addJavaScriptChannel(dynamic params) async {}
  @override
  Future<void> setPlatformNavigationDelegate(dynamic handler) async {}
  @override
  Future<void> loadFlutterAsset(String key) async {}
}

class _Delegate extends PlatformNavigationDelegate {
  _Delegate(super.params) : super.implementation();
  @override
  Future<void> setOnWebResourceError(dynamic callback) async {}
  @override
  Future<void> setOnNavigationRequest(dynamic callback) async {}
}

class _View extends PlatformWebViewWidget {
  _View(super.params) : super.implementation();
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _User extends AuthController {
  @override
  Future<AppUser?> build() async =>
      const AppUser(id: 'p2', email: 'riya@example.com', displayName: 'Riya');
}

class _Profile extends ProfileController {
  @override
  Future<UserProfile?> build() async => const UserProfile(
    avatarId: 'robot',
    level: 4,
    xp: 340,
    nextLevelXp: 500,
    profileSetupCompleted: true,
    tutorialCompleted: true,
    classLevel: '11th',
    board: 'CBSE',
    selectedSubjectIds: ['accounting', 'mental-maths'],
  );
}

class _Streak extends StreakController {
  @override
  Future<Streak> build() async =>
      const Streak(currentStreak: 7, lastActiveDateKey: null);
}

class _Rewards extends StreakRewardsController {
  @override
  Future<StreakRewards?> build() async => null;
}

class _Goals extends DailyMissionsController {
  @override
  Future<List<DailyMission>> build() async => const [
    DailyMission(
      id: 'play_1',
      title: 'Finish 1 game',
      targetCount: 1,
      progressCount: 1,
      coinReward: 20,
      claimed: true,
    ),
    DailyMission(
      id: 'play_3',
      title: 'Finish 3 games',
      targetCount: 3,
      progressCount: 2,
      coinReward: 40,
    ),
    DailyMission(
      id: 'score_100',
      title: 'Score 100 points',
      targetCount: 100,
      progressCount: 50,
      coinReward: 2,
      currency: 'gems',
    ),
  ];
}

class _Scores implements LeaderboardDatasource {
  @override
  Future<LeaderboardResponseModel> getLeaderboardPage({
    required LeaderboardFilter filter,
    int page = 1,
    int pageSize = 50,
  }) async {
    const players = [
      ('Aarav', 'ninja', 1280),
      ('Riya', 'robot', 1240),
      ('Zoya', 'wizard', 1180),
      ('Rohan', 'fox', 1130),
      ('Isha', 'owl', 1080),
      ('Dev', 'default', 1040),
      ('Sana', 'ninja', 970),
      ('Kabir', 'wizard', 910),
    ];
    return LeaderboardResponseModel(
      items: [
        for (var i = 0; i < players.length; i++)
          LeaderboardEntryModel(
            rank: i + 1,
            userId: 'p${i + 1}',
            displayName: players[i].$1,
            avatarId: players[i].$2,
            score: players[i].$3,
            isCurrentUser: i == 1,
          ),
      ],
      page: page,
      pageSize: pageSize,
      totalCount: players.length,
      hasMore: false,
      currentUserRank: 2,
    );
  }

  @override
  Future<List<LeaderboardEntryModel>> getGlobalLeaderboard({
    required String currentUserId,
    required String currentUserName,
    required String currentUserAvatarId,
    required int currentUserXp,
  }) async => const [];

  @override
  Future<List<LeaderboardEntryModel>> getLeaderboard({
    required LeaderboardFilter filter,
    required String currentUserId,
    required String currentUserName,
    required String currentUserAvatarId,
    required int currentUserXp,
  }) async => const [];
}

List<Override> _overrides() => [
  authControllerProvider.overrideWith(_User.new),
  profileControllerProvider.overrideWith(_Profile.new),
  streakControllerProvider.overrideWith(_Streak.new),
  streakRewardsControllerProvider.overrideWith(_Rewards.new),
  dailyMissionsControllerProvider.overrideWith(_Goals.new),
  analyticsServiceProvider.overrideWithValue(const NoopAnalyticsService()),
  leaderboardDatasourceProvider.overrideWithValue(_Scores()),
  learningPathDatasourceProvider.overrideWithValue(
    LearningPathMockDatasource(),
  ),
  chapterDatasourceProvider.overrideWithValue(ChapterMockDatasource()),
  gameModeAvailabilityProvider.overrideWith(
    (ref, id) => {
      for (final mode in practicePlayableModes)
        mode: GameModeAvailability(mode: mode, isEnabled: true),
    },
  ),
];

Widget _shell(String path, Widget screen) {
  final router = GoRouter(
    initialLocation: path,
    routes: [
      GoRoute(
        path: path,
        builder: (_, _) => AuthenticatedShell(child: screen),
      ),
    ],
  );
  addTearDown(router.dispose);
  return MaterialApp.router(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.darkTheme,
    routerConfig: router,
  );
}

void main() {
  setUpAll(initCapture);
  for (final (name, path, screen) in <(String, String?, Widget)>[
    ('dashboard', RouteNames.dashboard, const DashboardScreen()),
    ('leaderboard', RouteNames.leaderboard, const LeaderboardScreen()),
    (
      'modes',
      RouteNames.practice,
      const PlaySetupScreen(
        initialSubjectId: 'accounting',
        initialChapterId: 'accounting-chapter-2',
        initialTopicId: 'accounting-chapter-2-topic-2',
        initialGameMode: QuestionType.matchTheFollowing,
      ),
    ),
    ('subjects', RouteNames.learningPath, const ChapterListScreen()),
    ('wheel', null, const SpinWheelScreen()),
  ]) {
    testWidgets('store $name', (tester) async {
      final previous = WebViewPlatform.instance;
      WebViewPlatform.instance = _Still();
      addTearDown(() => WebViewPlatform.instance = previous);
      await mount(
        tester,
        path == null ? screen : _shell(path, screen),
        prefs: const {
          StorageKeys.selectedLearningPathId: 'accounting',
          'settings_reminders_prompted': true,
        },
        overrides: _overrides(),
        frames: 58,
      );
      if (find.byType(Character3dPoster).evaluate().isNotEmpty) {
        await tester.runAsync(() async {
          await precacheImage(
            const AssetImage(Character3dView.posterAsset),
            tester.element(find.byType(Character3dPoster).first),
          );
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
      }
      await snap(tester, name);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 500));
    });
  }
}
