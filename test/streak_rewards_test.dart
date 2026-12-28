import 'dart:async';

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

class _SignedInAuth extends AuthController {
  @override
  Future<AppUser?> build() async => const UserModel(
    id: 'mock-user-0',
    email: 'test@example.com',
    displayName: 'Test User',
  );
}

class _NoGoals implements DailyMissionDatasource {
  @override
  Future<List<DailyMissionModel>> getTodayMissions(String userId) async =>
      const [];
  @override
  Future<DailyMissionModel> recordQuizCompleted(String userId) =>
      throw UnsupportedError('not used');
  @override
  Future<void> claimMission(String userId, String missionId) async {}
}

/// Stands in for the backend: holds the rewards, and "pays" a claim by
/// marking that milestone collected.
class _FakeStreakRewards implements StreakRewardsRemoteDatasource {
  _FakeStreakRewards(this.rewards);

  StreakRewards? rewards;
  final claims = <int>[];
  Object? claimError;

  @override
  Future<StreakRewards?> fetch() async => rewards;

  @override
  Future<void> claim(int days) async {
    claims.add(days);
    final error = claimError;
    if (error != null) throw error;
    final current = rewards!;
    rewards = StreakRewards(
      currentStreak: current.currentStreak,
      freezesEnabled: current.freezesEnabled,
      freezes: current.freezes,
      maxFreezes: current.maxFreezes,
      freezePriceGems: current.freezePriceGems,
      milestones: [
        for (final m in current.milestones)
          if (m.days == days)
            StreakMilestone(
              days: m.days,
              currency: m.currency,
              reward: m.reward,
              reached: m.reached,
              claimed: true,
            )
          else
            m,
      ],
    );
  }

  int buys = 0;
  Object? buyError;

  @override
  Future<void> buyFreeze() async {
    buys++;
    final error = buyError;
    if (error != null) throw error;
    final current = rewards!;
    rewards = StreakRewards(
      currentStreak: current.currentStreak,
      milestones: current.milestones,
      freezesEnabled: current.freezesEnabled,
      freezes: current.freezes + 1,
      maxFreezes: current.maxFreezes,
      freezePriceGems: current.freezePriceGems,
    );
  }
}

/// The server had already paid this reward (for example from another phone).
class _AlreadyClaimed extends _FakeStreakRewards {
  _AlreadyClaimed(super.rewards);

  @override
  Future<void> claim(int days) async {
    await super.claim(days);
    throw const ValidationException('streak reward already claimed');
  }
}

/// Answers only when [answer] is completed, so a second tap can land first.
class _SlowStreakRewards extends _FakeStreakRewards {
  _SlowStreakRewards(super.rewards);

  final answer = Completer<void>();

  @override
  Future<void> claim(int days) async {
    await super.claim(days);
    await answer.future;
  }

  @override
  Future<void> buyFreeze() async {
    await super.buyFreeze();
    await answer.future;
  }
}

StreakRewards _withFreezes({int freezes = 0, int max = 2, int price = 10}) =>
    StreakRewards(
      currentStreak: 5,
      milestones: [_m(7, 50)],
      freezesEnabled: true,
      freezes: freezes,
      maxFreezes: max,
      freezePriceGems: price,
    );

StreakMilestone _m(
  int days,
  int reward, {
  String currency = 'coins',
  bool reached = false,
  bool claimed = false,
}) => StreakMilestone(
  days: days,
  currency: currency,
  reward: reward,
  reached: reached,
  claimed: claimed,
);

Future<void> _show(WidgetTester tester, _FakeStreakRewards fake) async {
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
        dailyMissionDatasourceProvider.overrideWithValue(_NoGoals()),
        streakRewardsDatasourceProvider.overrideWithValue(fake),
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

/// The streak rewards live in a sheet, opened from the dashboard's streak tile.
Future<void> _openStreakSheet(WidgetTester tester) async {
  final tile = find.byWidgetPredicate(
    (w) =>
        w is Image &&
        w.image is AssetImage &&
        (w.image as AssetImage).assetName == 'assets/icons/quick_streak.png',
  );
  await tester.dragUntilVisible(
    tile,
    find.byType(ListView).first,
    const Offset(0, -200),
  );
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(tile);
  await _settle(tester);
  expect(find.text('Your streak'), findsOneWidget);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  group('parse', () {
    test('reads the rewards from the server response', () {
      final r = StreakRewardsRemoteDatasource.parse({
        'current': 7,
        'highest': 9,
        'milestones': [
          {
            'days': 3,
            'currency': 'coins',
            'reward': 20,
            'reached': true,
            'claimed': true,
          },
          {
            'days': 14,
            'currency': 'gems',
            'reward': 5,
            'reached': false,
            'claimed': false,
          },
        ],
      });
      expect(r, isNotNull);
      expect(r!.currentStreak, 7);
      expect(r.milestones.length, 2);
      expect(r.milestones[0].claimed, isTrue);
      expect(r.milestones[1].currency, 'gems');
      expect(r.milestones[1].rewardLabel, '+5 gems');
      expect(r.claimable, isNull);
      expect(r.next?.days, 14);
    });

    test('a bad row is skipped and a bad response is no rewards', () {
      final r = StreakRewardsRemoteDatasource.parse({
        'current': 3,
        'milestones': [
          {'days': 'three', 'reward': 20},
          {'days': 3, 'reward': 20, 'reached': true},
          'nonsense',
        ],
      });
      expect(r!.milestones.length, 1);
      expect(r.claimable?.days, 3);
      expect(StreakRewardsRemoteDatasource.parse('nope'), isNull);
      expect(StreakRewardsRemoteDatasource.parse({'current': 1}), isNull);
    });
  });

  group('freezes', () {
    test('are read when the server offers them', () {
      final r = StreakRewardsRemoteDatasource.parse({
        'current': 5,
        'milestones': <Object>[],
        'freezes_enabled': true,
        'freezes': 1,
        'max_freezes': 2,
        'freeze_price_gems': 10,
      });
      expect(r!.freezesEnabled, isTrue);
      expect(r.freezes, 1);
      expect(r.maxFreezes, 2);
      expect(r.freezePriceGems, 10);
      expect(r.canBuyFreeze, isTrue);
    });

    test('are off when the server cannot sell them or sends nonsense', () {
      for (final extra in <Map<String, Object>>[
        {}, // an older server
        {'freezes_enabled': false, 'freezes': 0},
        {
          'freezes_enabled': true,
          'freezes': 'x',
          'max_freezes': 2,
          'freeze_price_gems': 10,
        },
        {
          'freezes_enabled': true,
          'freezes': 0,
          'max_freezes': 0,
          'freeze_price_gems': 10,
        },
        {
          'freezes_enabled': true,
          'freezes': 0,
          'max_freezes': 2,
          'freeze_price_gems': 0,
        },
      ]) {
        final r = StreakRewardsRemoteDatasource.parse({
          'current': 5,
          'milestones': <Object>[],
          ...extra,
        });
        expect(r!.freezesEnabled, isFalse, reason: '$extra');
        expect(r.canBuyFreeze, isFalse, reason: '$extra');
      }
    });

    test('cannot buy at the maximum', () {
      expect(_withFreezes(freezes: 2).canBuyFreeze, isFalse);
      expect(_withFreezes(freezes: 1).canBuyFreeze, isTrue);
    });

    testWidgets('no freeze row when the server cannot sell freezes', (
      tester,
    ) async {
      await _show(
        tester,
        _FakeStreakRewards(
          StreakRewards(currentStreak: 5, milestones: [_m(7, 50)]),
        ),
      );
      await _openStreakSheet(tester);
      expect(find.byKey(const Key('streak_freezes_label')), findsNothing);
      expect(find.byKey(const Key('buy_streak_freeze')), findsNothing);
    });

    testWidgets('shows the count and buys one', (tester) async {
      final fake = _FakeStreakRewards(_withFreezes(freezes: 0));
      await _show(tester, fake);
      await _openStreakSheet(tester);

      expect(find.text('Streak freezes: 0 of 2'), findsOneWidget);
      expect(find.text('Get one: 10 gems'), findsOneWidget);

      await tester.tap(find.byKey(const Key('buy_streak_freeze')));
      await _settle(tester);

      expect(fake.buys, 1);
      expect(find.text('Streak freezes: 1 of 2'), findsOneWidget);
      expect(find.text('Streak freeze added!'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('at the maximum there is no buy button', (tester) async {
      await _show(tester, _FakeStreakRewards(_withFreezes(freezes: 2)));
      await _openStreakSheet(tester);
      expect(find.text('Streak freezes: 2 of 2'), findsOneWidget);
      expect(find.byKey(const Key('buy_streak_freeze')), findsNothing);
    });

    testWidgets('not enough gems shows the server message', (tester) async {
      final fake = _FakeStreakRewards(_withFreezes())
        ..buyError = const ValidationException(
          'not enough gems: a streak freeze costs 10',
        );
      await _show(tester, fake);
      await _openStreakSheet(tester);

      await tester.tap(find.byKey(const Key('buy_streak_freeze')));
      await _settle(tester);

      expect(
        find.text('not enough gems: a streak freeze costs 10'),
        findsOneWidget,
      );
      expect(find.text('Streak freezes: 0 of 2'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('a server without streak rewards shows nothing extra', (
    tester,
  ) async {
    await _show(tester, _FakeStreakRewards(null));
    await _openStreakSheet(tester);
    expect(find.byKey(const Key('streak_rewards_strip')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows how far the next reward is', (tester) async {
    await _show(
      tester,
      _FakeStreakRewards(
        StreakRewards(
          currentStreak: 5,
          milestones: [_m(3, 20, reached: true, claimed: true), _m(7, 50)],
        ),
      ),
    );
    await _openStreakSheet(tester);
    expect(find.byKey(const Key('streak_rewards_strip')), findsOneWidget);
    expect(find.text('2 more days for +50 coins'), findsOneWidget);
    expect(find.byKey(const Key('collect_streak_7')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('one day short of a reward says "1 more day"', (tester) async {
    await _show(
      tester,
      _FakeStreakRewards(
        StreakRewards(currentStreak: 6, milestones: [_m(7, 50)]),
      ),
    );
    await _openStreakSheet(tester);
    expect(find.text('1 more day for +50 coins'), findsOneWidget);
    expect(find.byKey(const Key('collect_streak_7')), findsNothing);
  });

  group('messages can be seen', () {
    testWidgets('control: a message is visible with no sheet open', (
      tester,
    ) async {
      final fake = _FakeStreakRewards(
        StreakRewards(currentStreak: 3, milestones: [_m(3, 20, reached: true)]),
      );
      await _show(tester, fake);
      await tester.tap(find.byKey(const Key('next_step_action')));
      await _settle(tester);
      expect(find.text('+20 coins collected!').hitTestable(), findsOneWidget);
    });

    testWidgets('a refused freeze purchase is visible over the sheet', (
      tester,
    ) async {
      final fake = _FakeStreakRewards(_withFreezes())
        ..buyError = const ValidationException('not enough gems');
      await _show(tester, fake);
      await _openStreakSheet(tester);
      await tester.tap(find.byKey(const Key('buy_streak_freeze')));
      await _settle(tester);
      expect(find.text('not enough gems').hitTestable(), findsOneWidget);
    });
  });

  StreakRewards ready() => StreakRewards(
    currentStreak: 3,
    milestones: [_m(3, 20, reached: true), _m(7, 50)],
  );

  /// The message is on top where the player can see it, and not in a snackbar
  /// underneath the sheet.
  void expectShown(String message) {
    expect(find.text(message).hitTestable(), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  }

  group('messages inside the sheet', () {
    testWidgets('a bought freeze is confirmed', (tester) async {
      await _show(tester, _FakeStreakRewards(_withFreezes()));
      await _openStreakSheet(tester);
      await tester.tap(find.byKey(const Key('buy_streak_freeze')));
      await _settle(tester);
      expectShown('Streak freeze added!');
    });

    testWidgets('a collected reward is confirmed', (tester) async {
      await _show(tester, _FakeStreakRewards(ready()));
      await _openStreakSheet(tester);
      await tester.tap(find.byKey(const Key('collect_streak_3')));
      await _settle(tester);
      expectShown('+20 coins collected!');
    });

    testWidgets('a purchase that cannot reach the server', (tester) async {
      final fake = _FakeStreakRewards(_withFreezes())
        ..buyError = const NetworkException('offline');
      await _show(tester, fake);
      await _openStreakSheet(tester);
      await tester.tap(find.byKey(const Key('buy_streak_freeze')));
      await _settle(tester);
      expectShown('Could not buy a streak freeze. Please try again.');
      expect(find.text('Streak freezes: 0 of 2'), findsOneWidget);
      expect(find.byKey(const Key('buy_streak_freeze')), findsOneWidget);
    });

    testWidgets('a claim that cannot reach the server', (tester) async {
      final fake = _FakeStreakRewards(ready())
        ..claimError = const NetworkException('offline');
      await _show(tester, fake);
      await _openStreakSheet(tester);
      await tester.tap(find.byKey(const Key('collect_streak_3')));
      await _settle(tester);
      expectShown('Could not collect the reward. Please try again.');
      expect(find.byKey(const Key('collect_streak_3')), findsOneWidget);
    });

    testWidgets('a reward already claimed shows as claimed', (tester) async {
      await _show(tester, _AlreadyClaimed(ready()));
      await _openStreakSheet(tester);
      await tester.tap(find.byKey(const Key('collect_streak_3')));
      await _settle(tester);
      expectShown('streak reward already claimed');
      expect(find.byKey(const Key('collect_streak_3')), findsNothing);
    });

    testWidgets('is in view on a short phone', (tester) async {
      final fake = _FakeStreakRewards(_withFreezes())
        ..buyError = const ValidationException('not enough gems');
      await _show(tester, fake);
      tester.view.physicalSize = const Size(720, 1280);
      await _settle(tester);
      await _openStreakSheet(tester);
      final buy = find.byKey(const Key('buy_streak_freeze'));
      await tester.ensureVisible(buy);
      await _settle(tester);
      await tester.tap(buy);
      await _settle(tester);
      expectShown('not enough gems');
      expect(tester.takeException(), isNull);
    });
  });

  group('repeated taps', () {
    testWidgets('buy one freeze', (tester) async {
      final fake = _SlowStreakRewards(_withFreezes());
      await _show(tester, fake);
      await _openStreakSheet(tester);
      final buy = find.byKey(const Key('buy_streak_freeze'));
      await tester.tap(buy);
      await tester.pump();
      await tester.tap(buy);
      await tester.pump();
      fake.answer.complete();
      await _settle(tester);
      expect(fake.buys, 1);
    });

    testWidgets('claim a reward once', (tester) async {
      final fake = _SlowStreakRewards(ready());
      await _show(tester, fake);
      await _openStreakSheet(tester);
      final collect = find.byKey(const Key('collect_streak_3'));
      await tester.tap(collect);
      await tester.pump();
      await tester.tap(collect);
      await tester.pump();
      fake.answer.complete();
      await _settle(tester);
      expect(fake.claims, [3]);
    });
  });

  testWidgets('the home tile icons move for a while, then rest', (tester) async {
    await _show(tester, _FakeStreakRewards(_withFreezes()));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(const Duration(minutes: 2));
    await _settle(tester);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a reached reward can be collected once', (tester) async {
    final fake = _FakeStreakRewards(
      StreakRewards(
        currentStreak: 7,
        milestones: [
          _m(3, 20, reached: true, claimed: true),
          _m(7, 50, reached: true),
          _m(14, 5, currency: 'gems'),
        ],
      ),
    );
    await _show(tester, fake);
    await _openStreakSheet(tester);

    // The home screen's next-step card offers the same reward, so it shows twice.
    expect(find.text('7-day streak reward'), findsWidgets);
    expect(find.text('Collect +50 coins'), findsWidgets);

    await tester.tap(find.byKey(const Key('collect_streak_7')));
    await _settle(tester);

    expect(fake.claims, [7]);
    expect(find.byKey(const Key('collect_streak_7')), findsNothing);
    expect(find.text('+50 coins collected!'), findsOneWidget);
    expect(find.text('7 more days for +5 gems'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a refused claim shows the reason', (tester) async {
    final fake =
        _FakeStreakRewards(
            StreakRewards(
              currentStreak: 3,
              milestones: [_m(3, 20, reached: true)],
            ),
          )
          ..claimError = const ValidationException(
            'streak milestone not reached yet',
          );
    await _show(tester, fake);
    await _openStreakSheet(tester);

    await tester.tap(find.byKey(const Key('collect_streak_3')));
    await _settle(tester);

    expect(find.text('streak milestone not reached yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('everything collected: a keep-going message', (tester) async {
    await _show(
      tester,
      _FakeStreakRewards(
        StreakRewards(
          currentStreak: 31,
          milestones: [
            _m(3, 20, reached: true, claimed: true),
            _m(30, 150, reached: true, claimed: true),
          ],
        ),
      ),
    );
    await _openStreakSheet(tester);
    expect(
      find.text('All streak rewards collected. Keep it going!'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
