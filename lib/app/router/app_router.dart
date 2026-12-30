import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/authentication/presentation/providers/auth_providers.dart';
import '../../features/authentication/presentation/screens/login_screen.dart';
import '../../features/authentication/presentation/screens/signup_screen.dart';
import '../../features/splash/presentation/screens/splash_screen.dart';
import '../../features/career/presentation/screens/career_screen.dart';
import '../../features/chapters/presentation/screens/chapter_list_screen.dart';
import '../../features/chapters/presentation/screens/topic_learning_screen.dart';
import '../../features/chests/presentation/screens/chest_screen.dart';
import '../../features/dashboard/presentation/screens/dashboard_screen.dart';
import '../../features/leaderboard/presentation/screens/leaderboard_screen.dart';
import '../../features/learning_paths/presentation/providers/learning_path_providers.dart';
import '../../features/learning_paths/presentation/screens/subject_detail_screen.dart';
import '../../features/multiplayer/presentation/screens/multiplayer_screen.dart';
import '../../features/onboarding/presentation/screens/how_to_play_tutorial_screen.dart';
import '../../features/onboarding/presentation/screens/profile_setup_screen.dart';
import '../../features/practice/presentation/screens/practice_screen.dart';
import '../../features/profile/presentation/screens/achievements_screen.dart';
import '../../features/profile/presentation/screens/edit_profile_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../features/profile/presentation/providers/profile_providers.dart';
import '../../features/questions/domain/entities/question.dart';
import '../../features/quiz/presentation/screens/quiz_screen.dart';
import '../../features/quiz/presentation/screens/sudden_death_screen.dart';
import '../../features/shop/presentation/screens/shop_screen.dart';
import '../../features/spin_wheel/presentation/screens/spin_wheel_screen.dart';
import '../../features/wallet/presentation/screens/wallet_screen.dart';
import 'authenticated_shell.dart';
import 'go_router_refresh_notifier.dart';
import 'route_guards.dart';
import 'route_names.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = GoRouterRefreshNotifier(ref, [
    authControllerProvider,
    profileControllerProvider,
    selectedLearningPathControllerProvider,
    splashMinimumDurationProvider,
  ]);
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: RouteNames.splash,
    refreshListenable: refreshNotifier,
    redirect: (context, state) => RouteGuards.redirect(ref, state),
    routes: [
      GoRoute(
        path: RouteNames.splash,
        pageBuilder: (context, state) => CustomTransitionPage<void>(
          key: state.pageKey,
          child: const SplashScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
          transitionDuration: const Duration(milliseconds: 350),
        ),
      ),
      GoRoute(
        path: RouteNames.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: RouteNames.signup,
        builder: (context, state) => const SignupScreen(),
      ),
      GoRoute(
        path: RouteNames.onboarding,
        builder: (context, state) => const ProfileSetupScreen(),
      ),
      GoRoute(
        path: RouteNames.tutorial,
        builder: (context, state) => const HowToPlayTutorialScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => AuthenticatedShell(child: child),
        routes: [
          GoRoute(
            path: RouteNames.dashboard,
            builder: (context, state) => const DashboardScreen(),
          ),
          GoRoute(
            path: RouteNames.career,
            builder: (context, state) => const CareerScreen(),
          ),
          GoRoute(
            path: RouteNames.learningPath,
            builder: (context, state) => const ChapterListScreen(),
          ),
          GoRoute(
            path: RouteNames.practice,
            builder: (context, state) => PlaySetupScreen(
              initialSubjectId: state.uri.queryParameters['subjectId'],
              initialChapterId: state.uri.queryParameters['chapterId'],
              initialTopicId: state.uri.queryParameters['topicId'],
              initialGameMode: QuestionTypeX.fromRouteValue(
                state.uri.queryParameters['quizType'] ?? '',
              ),
            ),
          ),
          GoRoute(
            path: RouteNames.leaderboard,
            builder: (context, state) => const LeaderboardScreen(),
          ),
          GoRoute(
            path: RouteNames.profile,
            builder: (context, state) => const ProfileScreen(),
          ),
        ],
      ),
      GoRoute(
        path: RouteNames.editProfile,
        builder: (context, state) => const EditProfileScreen(),
      ),
      GoRoute(
        path: RouteNames.subjectPattern,
        builder: (context, state) => SubjectLearnChaptersScreen(
          subjectId: state.pathParameters['subjectId']!,
        ),
      ),
      GoRoute(
        path: RouteNames.subjectLearnPattern,
        builder: (context, state) => SubjectLearnChaptersScreen(
          subjectId: state.pathParameters['subjectId']!,
        ),
      ),
      GoRoute(
        path: RouteNames.subjectPlayPattern,
        redirect: (context, state) => RouteNames.playSetupPath(
          subjectId: state.pathParameters['subjectId']!,
        ),
      ),
      GoRoute(
        path: RouteNames.topicPattern,
        builder: (context, state) => TopicLearningScreen(
          chapterId: state.pathParameters['chapterId']!,
          topicId: state.pathParameters['topicId']!,
        ),
      ),
      GoRoute(
        path: RouteNames.topicPracticePattern,
        redirect: (context, state) => RouteNames.playSetupPath(
          chapterId: state.pathParameters['chapterId']!,
          topicId: state.pathParameters['topicId']!,
        ),
      ),
      GoRoute(
        path: RouteNames.practiceTypePattern,
        redirect: (context, state) =>
            RouteNames.playSetupPath(quizType: _quizTypeFromState(state)),
      ),
      GoRoute(
        path: RouteNames.practiceSubjectPattern,
        redirect: (context, state) => RouteNames.playSetupPath(
          quizType: _quizTypeFromState(state),
          subjectId: state.pathParameters['subjectId']!,
        ),
      ),
      GoRoute(
        path: RouteNames.practiceChapterPattern,
        redirect: (context, state) => RouteNames.playSetupPath(
          quizType: _quizTypeFromState(state),
          subjectId: state.pathParameters['subjectId']!,
          chapterId: state.pathParameters['chapterId']!,
        ),
      ),
      GoRoute(
        path: RouteNames.practiceTopicPattern,
        redirect: (context, state) => RouteNames.playSetupPath(
          quizType: _quizTypeFromState(state),
          subjectId: state.pathParameters['subjectId']!,
          chapterId: state.pathParameters['chapterId']!,
          topicId: state.pathParameters['topicId']!,
        ),
      ),
      GoRoute(
        path: RouteNames.suddenDeathPattern,
        builder: (context, state) => SuddenDeathScreen(
          topicId: state.pathParameters['topicId']!,
          subjectId: state.uri.queryParameters['subjectId'],
          chapterId: state.uri.queryParameters['chapterId'],
          sessionId: state.uri.queryParameters['sessionId'],
        ),
      ),
      GoRoute(
        path: RouteNames.typedQuizPattern,
        redirect: (context, state) {
          final quizType = _quizTypeFromState(state);
          if (quizType == QuestionType.suddenDeath) {
            return RouteNames.suddenDeathPath(
              state.pathParameters['topicId']!,
              subjectId: state.uri.queryParameters['subjectId'],
              chapterId: state.uri.queryParameters['chapterId'],
            );
          }
          return null;
        },
        builder: (context, state) => QuizScreen(
          topicId: state.pathParameters['topicId']!,
          quizType: _quizTypeFromState(state),
          subjectId: state.uri.queryParameters['subjectId'],
          chapterId: state.uri.queryParameters['chapterId'],
        ),
      ),
      GoRoute(
        path: RouteNames.quizPattern,
        redirect: (context, state) => RouteNames.quizPath(
          state.pathParameters['topicId']!,
          QuestionType.mcq,
        ),
      ),
      GoRoute(
        path: RouteNames.wallet,
        builder: (context, state) => const WalletScreen(),
      ),
      GoRoute(
        path: RouteNames.shop,
        builder: (context, state) => const ShopScreen(),
      ),
      GoRoute(
        path: RouteNames.achievements,
        builder: (context, state) => const AchievementsScreen(),
      ),
      GoRoute(
        path: RouteNames.chest,
        builder: (context, state) => const ChestScreen(),
      ),
      GoRoute(
        path: RouteNames.spinWheel,
        builder: (context, state) => const SpinWheelScreen(),
      ),
      GoRoute(
        path: RouteNames.multiplayer,
        builder: (context, state) => MultiplayerScreen(
          adminBattleId: state.uri.queryParameters['battleId'],
        ),
      ),
    ],
  );
});

QuestionType _quizTypeFromState(GoRouterState state) {
  return QuestionTypeX.fromRouteValue(state.pathParameters['quizType'] ?? '') ??
      QuestionType.mcq;
}
