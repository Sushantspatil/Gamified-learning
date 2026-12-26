import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../core/constants/feature_flags.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_elevation.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_theme_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../shared/widgets/animated_count_text.dart';
import '../../../../shared/widgets/app_avatar.dart';
import '../../../../shared/widgets/app_badge.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_pressable.dart';
import '../../../../shared/widgets/app_progress_bar.dart';
import '../../../../shared/widgets/game_scaffold.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../chapters/domain/entities/topic.dart';
import '../../../chapters/presentation/providers/chapter_providers.dart';
import '../../../daily_missions/domain/entities/daily_mission.dart';
import '../../../daily_missions/presentation/providers/daily_mission_providers.dart';
import '../../../daily_rewards/presentation/providers/daily_reward_providers.dart';
import '../../../learning_paths/domain/entities/learning_path.dart';
import '../../../questions/domain/entities/question.dart';
import '../../../learning_paths/presentation/providers/learning_path_providers.dart';
import '../../../multiplayer/presentation/providers/multiplayer_providers.dart';
import '../../../profile/presentation/avatar_catalog.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../../../streaks/domain/entities/streak.dart';
import '../../../streaks/presentation/widgets/streak_rewards_strip.dart';
import '../../../streaks/presentation/widgets/streak_week_row.dart';
import '../../../streaks/presentation/providers/streak_providers.dart';
import '../../../wallet/presentation/providers/wallet_providers.dart';
import '../../../../core/utils/date_key.dart';
import '../../../character3d/presentation/character_3d_view.dart';
import '../../../habit/presentation/next_step_widgets.dart';
import '../../../habit/presentation/streak_flame.dart';
import '../../../reminders/presentation/reminder_host.dart';
import '../../../rewards/application/rewards_controller.dart';
import '../widgets/mascot_card.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).valueOrNull;
    final profile = ref.watch(profileControllerProvider).valueOrNull;
    final wallet = ref.watch(walletControllerProvider).valueOrNull;
    final streakAsync = ref.watch(streakControllerProvider);
    final selectedPathId = ref
        .watch(selectedLearningPathControllerProvider)
        .valueOrNull;
    final pathsAsync = ref.watch(learningPathsProvider);
    final rewards = ref.watch(rewardsProvider);

    final canSpin = rewards.canSpinOn(
      dateKey(ref.read(rewardsClockProvider)()),
    );
    final streakCount = streakAsync.valueOrNull?.currentStreak ?? 0;

    return ReminderHost(
      child: GameScaffold(
        body: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              ListView(
                // No side padding here: each block pads itself, so the subjects row
                // can run to the screen edges.
                padding: const EdgeInsets.only(top: AppSpacing.md, bottom: 120),
                children: [
              _ScreenPadding(
                child: _ProfileHeader(
                  displayName: user?.displayName ?? 'Learner',
                  avatarId: profile?.avatarId ?? 'default',
                  classLevel: profile?.classLevel,
                  board: profile?.board,
                  level: profile?.level ?? 1,
                  streak: streakAsync.valueOrNull?.currentStreak ?? 0,
                  coins: wallet?.coins ?? 0,
                  gems: wallet?.gems ?? 0,
                  onTap: () => context.go(RouteNames.profile),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              FeatureFlags.enableMultiplayer
                  ? _HomeHeroCarousel(
                      mascotCard: MascotCard(
                        displayName: user?.displayName ?? 'Learner',
                        streak: streakAsync.valueOrNull?.currentStreak ?? 0,
                        chestReady: rewards.anyChestReady,
                        canSpin: rewards.canSpinOn(
                          dateKey(ref.read(rewardsClockProvider)()),
                        ),
                        cosmetics: Character3dCosmetics.fromShopIds(
                          avatarId: rewards.equippedAvatar,
                          frameId: rewards.equippedFrame,
                        ),
                        onPlay: () => context.go(RouteNames.practice),
                      ),
                    )
                  : _ScreenPadding(
                      child: MascotCard(
                        displayName: user?.displayName ?? 'Learner',
                        streak: streakAsync.valueOrNull?.currentStreak ?? 0,
                        chestReady: rewards.anyChestReady,
                        canSpin: rewards.canSpinOn(
                          dateKey(ref.read(rewardsClockProvider)()),
                        ),
                        cosmetics: Character3dCosmetics.fromShopIds(
                          avatarId: rewards.equippedAvatar,
                          frameId: rewards.equippedFrame,
                        ),
                        onPlay: () => context.go(RouteNames.practice),
                      ),
                    ),
              // The one thing to do next (collect a reward, or the goal closest
              // to done). Left out, with its gap, until the server sends goals.
              const _ScreenPadding(child: NextStepCard()),
              const SizedBox(height: AppSpacing.lg),
              _ScreenPadding(
                child: _SelectedPathDashboardSections(
                  selectedPathId: selectedPathId,
                  pathsAsync: pathsAsync,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              _ScreenPadding(
                child: _QuickPracticeSection(selectedPathId: selectedPathId),
              ),
              const SizedBox(height: AppSpacing.lg),
              // Left out when there are no goals; it carries its own gap.
              const _ScreenPadding(child: _DailyGoalSection()),
              _SubjectsSection(
                pathsAsync: pathsAsync,
                selectedPathId: selectedPathId,
              ),
            ],
          ),
              Positioned(
                left: 6,
                bottom: 8,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _FloatingHudMedallion(
                      key: const Key('floating_shop_button'),
                      icon: Icons.storefront_rounded,
                      label: 'SHOP',
                      primaryColor: const Color(0xFF8B5CF6),
                      secondaryColor: const Color(0xFF4F46E5),
                      onTap: () => context.push(RouteNames.shop),
                    ),
                    const SizedBox(height: 6),
                    _FloatingHudMedallion(
                      key: const Key('floating_chests_button'),
                      icon: Icons.inventory_2_rounded,
                      label: 'CHESTS',
                      primaryColor: const Color(0xFFF59E0B),
                      secondaryColor: const Color(0xFFD97706),
                      showDot: rewards.anyChestReady,
                      onTap: () => context.push(RouteNames.chest),
                    ),
                  ],
                ),
              ),
              Positioned(
                right: 6,
                bottom: 8,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _FloatingHudMedallion(
                      key: const Key('floating_spin_button'),
                      icon: Icons.casino_rounded,
                      label: 'SPIN',
                      primaryColor: const Color(0xFFEC4899),
                      secondaryColor: const Color(0xFF9333EA),
                      showDot: canSpin,
                      onTap: () => context.push(RouteNames.spinWheel),
                    ),
                    const SizedBox(height: 6),
                    _FloatingHudMedallion(
                      key: const Key('floating_streak_button'),
                      icon: Icons.local_fire_department_rounded,
                      label: '${streakCount}D',
                      primaryColor: const Color(0xFFFF6B2C),
                      secondaryColor: const Color(0xFFDC2626),
                      onTap: () => _showStreakSheet(context, streakAsync),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectedPathDashboardSections extends ConsumerWidget {
  final String? selectedPathId;
  final AsyncValue<List<LearningPath>> pathsAsync;

  const _SelectedPathDashboardSections({
    required this.selectedPathId,
    required this.pathsAsync,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return pathsAsync.when(
      loading: () =>
          const _DashboardLoadingCard(label: 'Loading learning path'),
      error: (error, stackTrace) => const _DashboardMessageCard(
        message: 'Could not load your learning path.',
      ),
      data: (paths) {
        final path = _selectedPath(paths, selectedPathId);
        if (path == null || selectedPathId == null) {
          return _ChoosePathCard(
            onTap: () => context.go(RouteNames.learningPath),
          );
        }

        final chaptersAsync = ref.watch(chaptersProvider(selectedPathId!));

        return chaptersAsync.when(
          loading: () => _ContinueLearningCard(
            title: path.title,
            subtitle: path.description,
            completedTopics: 0,
            totalTopics: path.topicCount,
            onTap: () => context.go(RouteNames.learningPath),
          ),
          error: (error, stackTrace) => _ContinueLearningCard(
            title: path.title,
            subtitle: path.description,
            completedTopics: 0,
            totalTopics: path.topicCount,
            onTap: () => context.go(RouteNames.learningPath),
          ),
          data: (chapters) {
            final chapter = chapters.isEmpty ? null : chapters.first;
            if (chapter == null) {
              return _ContinueLearningCard(
                title: path.title,
                subtitle: path.description,
                completedTopics: 0,
                totalTopics: path.topicCount,
                onTap: () => context.go(RouteNames.learningPath),
              );
            }

            final topicsAsync = ref.watch(topicsProvider(chapter.id));
            return topicsAsync.when(
              loading: () => _ContinueLearningCard(
                title: path.title,
                subtitle: chapter.title,
                completedTopics: 0,
                totalTopics: chapter.topicCount,
                onTap: () => context.push(RouteNames.subjectLearnPath(path.id)),
              ),
              error: (error, stackTrace) => _ContinueLearningCard(
                title: path.title,
                subtitle: chapter.title,
                completedTopics: 0,
                totalTopics: chapter.topicCount,
                onTap: () => context.push(RouteNames.subjectLearnPath(path.id)),
              ),
              data: (topics) {
                final topic =
                    _firstIncompleteTopic(topics) ??
                    (topics.isEmpty ? null : topics.first);
                return _ContinueLearningCard(
                  title: path.title,
                  subtitle: topic == null
                      ? chapter.title
                      : '${chapter.title} - ${topic.title}',
                  completedTopics: 0,
                  totalTopics: chapter.topicCount,
                  onTap: topic == null
                      ? () => context.push(RouteNames.subjectLearnPath(path.id))
                      : () => context.push(
                          RouteNames.topicPath(chapter.id, topic.id),
                        ),
                );
              },
            );
          },
        );
      },
    );
  }

  LearningPath? _selectedPath(List<LearningPath> paths, String? id) {
    for (final path in paths) {
      if (path.id == id) return path;
    }
    return null;
  }
}

class _ProfileHeader extends StatelessWidget {
  final String displayName;
  final String avatarId;
  final String? classLevel;
  final String? board;
  final int level;
  final int streak;
  final int coins;
  final int gems;
  final VoidCallback onTap;

  const _ProfileHeader({
    required this.displayName,
    required this.avatarId,
    this.classLevel,
    this.board,
    required this.level,
    required this.streak,
    required this.coins,
    required this.gems,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppPressable(
          key: const Key('compact_profile_header'),
          onTap: onTap,
          borderRadius: AppDimensions.radiusMd,
          child: Row(
            children: [
              _LevelAvatar(avatarId: avatarId, level: level),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.appTextStyles.titleLarge,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Icon(
                          Icons.waving_hand_outlined,
                          color: colors.warning,
                          size: 18,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    AppBadge(
                      label: _subtitle,
                      variant: AppBadgeVariant.primary,
                      maxLines: 1,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.ms),
        Row(
          children: [
            Expanded(
              child: _MetricPill(
                icon: Icons.local_fire_department,
                iconColor: AppColors.streakFire,
                value: streak,
                semanticLabel: 'Current streak',
                tooltip: 'Leaderboard',
                onTap: () => context.go(RouteNames.leaderboard),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _MetricPill(
                icon: Icons.monetization_on_rounded,
                iconColor: AppColors.coinGold,
                value: coins,
                semanticLabel: 'Coins',
                tooltip: 'Wallet',
                onTap: () => context.push(RouteNames.wallet),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _MetricPill(
                icon: Icons.diamond,
                iconColor: AppColors.gemCyan,
                value: gems,
                semanticLabel: 'Gems',
                tooltip: 'Shop',
                onTap: () => context.push(RouteNames.shop),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Class and board only: the level sits on the avatar.
  String get _subtitle {
    final details = [if (classLevel != null) 'Class $classLevel', ?board];
    if (details.isEmpty) return 'Level $level learner';
    return details.join(' - ');
  }
}

/// The player's avatar with their level as a small tag on its corner.
class _LevelAvatar extends StatelessWidget {
  final String avatarId;
  final int level;

  const _LevelAvatar({required this.avatarId, required this.level});

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        AppAvatar(
          fallbackIcon: AvatarCatalog.iconFor(avatarId),
          size: AppDimensions.avatarSizeMd,
        ),
        Positioned(
          right: -8,
          bottom: -4,
          child: Semantics(
            label: 'Level',
            value: '$level',
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.primary,
                borderRadius: AppDimensions.radiusCircular,
                border: Border.all(color: colors.surface, width: 2),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                child: Text(
                  'Lv $level',
                  style: AppTypography.badge.copyWith(
                    color: colors.primaryForeground,
                    fontSize: 10,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MetricPill extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final int value;
  final String semanticLabel;
  final String? tooltip;
  final VoidCallback? onTap;

  const _MetricPill({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.semanticLabel,
    this.tooltip,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;

    final content = Semantics(
      label: semanticLabel,
      value: value.toString(),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: AppDimensions.radiusCircular,
          border: Border.all(color: colors.borderStrong),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs + 2,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: iconColor, size: 18),
              const SizedBox(width: AppSpacing.xs),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: AnimatedCountText(
                    value: value,
                    style: context.appTextStyles.labelLarge,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final pressable = AppPressable(
      onTap: onTap,
      borderRadius: AppDimensions.radiusCircular,
      child: content,
    );

    if (tooltip == null) return pressable;
    return Tooltip(message: tooltip!, child: pressable);
  }
}

class _ContinueLearningCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final int completedTopics;
  final int totalTopics;
  final VoidCallback onTap;

  const _ContinueLearningCard({
    required this.title,
    required this.subtitle,
    required this.completedTopics,
    required this.totalTopics,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final progress = totalTopics == 0 ? 0.0 : completedTopics / totalTopics;
    final percent = (progress * 100).round();

    return AppPressable(
      onTap: onTap,
      borderRadius: AppDimensions.radiusLg,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [colors.primary, colors.violet],
          ),
          borderRadius: AppDimensions.radiusLg,
          boxShadow: AppElevation.shadows(colors, 2),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -4,
              bottom: -6,
              child: Icon(
                Icons.library_books_outlined,
                color: colors.primaryForeground.withValues(alpha: 0.22),
                size: 90,
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 86),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'CONTINUE LEARNING',
                    style: AppTypography.badge.copyWith(
                      color: colors.primaryForeground.withValues(alpha: 0.82),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.appTextStyles.titleLarge.copyWith(
                      color: colors.primaryForeground,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.appTextStyles.labelSmall.copyWith(
                      color: colors.primaryForeground.withValues(alpha: 0.82),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '$completedTopics of $totalTopics topics',
                          style: context.appTextStyles.labelSmall.copyWith(
                            color: colors.primaryForeground.withValues(
                              alpha: 0.86,
                            ),
                          ),
                        ),
                      ),
                      Text(
                        '$percent%',
                        style: context.appTextStyles.labelSmall.copyWith(
                          color: colors.primaryForeground,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  AppProgressBar(
                    value: progress,
                    height: 5,
                    accentColor: colors.primaryForeground,
                    trackColor: colors.primaryForeground.withValues(
                      alpha: 0.26,
                    ),
                    semanticLabel: 'Continue learning progress',
                  ),
                  const SizedBox(height: AppSpacing.md),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.primaryForeground,
                      borderRadius: AppDimensions.radiusCircular,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Continue',
                            style: context.appTextStyles.labelLarge.copyWith(
                              color: colors.primary,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Icon(
                            Icons.arrow_forward,
                            color: colors.primary,
                            size: 17,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _showStreakSheet(
  BuildContext context,
  AsyncValue<Streak> streakAsync,
) {
  final streak = streakAsync.valueOrNull ?? Streak.empty;
  final count = streak.currentStreak;
  final colors = context.themeColors;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: colors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.lg,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: AppSpacing.md),
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Your streak',
                      style: sheetContext.appTextStyles.titleLarge.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(sheetContext).pop(),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              const _DailyRewardCard(),
              AppCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.md,
                ),
                child: Column(
                  children: [
                    StreakFlame(days: count),
                    const SizedBox(height: AppSpacing.md),
                    StreakWeekRow(currentStreak: count),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      count > 0
                          ? 'Play today to keep your streak alive'
                          : 'Play today to start your streak',
                      textAlign: TextAlign.center,
                      style: sheetContext.appTextStyles.bodyMedium.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                    const StreakRewardsStrip(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _DailyGoalSection extends ConsumerWidget {
  const _DailyGoalSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final missionsAsync = ref.watch(dailyMissionsControllerProvider);

    // With no goals there is nothing to show, so the section is left out
    // (an empty card with a dead button looks broken).
    return missionsAsync.when(
      loading: () => const _SectionGap(
        child: _DashboardLoadingCard(label: 'Loading daily goals'),
      ),
      error: (error, stackTrace) => const _SectionGap(
        child: _DashboardMessageCard(message: 'Could not load today\'s goals.'),
      ),
      data: (missions) {
        if (missions.isEmpty) return const SizedBox.shrink();
        final completed = missions
            .where((mission) => mission.isCompleted)
            .length;
        final total = missions.length;
        final progress = total == 0 ? 0.0 : completed / total;
        final readyToCollect = missions
            .where((mission) => mission.canClaim)
            .length;
        final allCollected = missions.every((mission) => mission.claimed);
        final footerText = readyToCollect > 0
            ? (readyToCollect == 1
                  ? '1 reward ready to collect'
                  : '$readyToCollect rewards ready to collect')
            : allCollected
            ? 'All rewards collected. New goals tomorrow!'
            : 'Finish goals to earn coins and gems';

        return _SectionGap(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SectionHeader(
                title: 'Today\'s goal',
                trailing: Text(
                  '$completed of $total',
                  style: context.appTextStyles.labelSmall.copyWith(
                    color: context.themeColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.md,
                        AppSpacing.md,
                        0,
                      ),
                      child: AppProgressBar(
                        value: progress,
                        height: 6,
                        semanticLabel: 'Today\'s goal progress',
                      ),
                    ),
                    for (final mission in missions)
                      _DailyMissionRow(mission: mission),
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.ms,
                      ),
                      decoration: BoxDecoration(
                        color: context.themeColors.primary.withValues(
                          alpha: 0.08,
                        ),
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(
                            AppDimensions.borderRadiusCard,
                          ),
                        ),
                      ),
                      child: Text(
                        footerText,
                        textAlign: TextAlign.center,
                        style: context.appTextStyles.labelLarge.copyWith(
                          color: context.themeColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DailyMissionRow extends ConsumerStatefulWidget {
  final DailyMission mission;

  const _DailyMissionRow({required this.mission});

  @override
  ConsumerState<_DailyMissionRow> createState() => _DailyMissionRowState();
}

class _DailyMissionRowState extends ConsumerState<_DailyMissionRow> {
  bool _collecting = false;

  Future<void> _collect() async {
    if (_collecting) return;
    final mission = widget.mission;
    setState(() => _collecting = true);
    final problem = await ref
        .read(dailyMissionsControllerProvider.notifier)
        .claim(mission.id);
    if (!mounted) return;
    setState(() => _collecting = false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(problem ?? '${mission.rewardLabel} collected!')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final mission = widget.mission;
    final colors = context.themeColors;
    final isCompleted = mission.isCompleted;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        0,
      ),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isCompleted
                  ? colors.warning.withValues(alpha: 0.14)
                  : Colors.transparent,
              border: Border.all(
                color: isCompleted
                    ? colors.warning.withValues(alpha: 0.45)
                    : colors.borderStrong,
              ),
            ),
            child: isCompleted
                ? Icon(Icons.check, color: colors.warning, size: 16)
                : null,
          ),
          const SizedBox(width: AppSpacing.ms),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  mission.title,
                  softWrap: true,
                  style: context.appTextStyles.bodyLarge.copyWith(
                    decoration: isCompleted ? TextDecoration.lineThrough : null,
                    decorationColor: colors.textSecondary,
                    color: isCompleted
                        ? colors.textSecondary
                        : colors.textPrimary,
                  ),
                ),
                if (!isCompleted)
                  Text(
                    '${mission.progressCount} of ${mission.targetCount}',
                    style: context.appTextStyles.labelSmall.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          if (mission.canClaim)
            AppPressable(
              key: Key('collect_goal_${mission.id}'),
              onTap: _collecting ? null : _collect,
              borderRadius: AppDimensions.radiusCircular,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: colors.primary,
                  borderRadius: AppDimensions.radiusCircular,
                ),
                child: _collecting
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        'Collect ${mission.rewardLabel}',
                        style: context.appTextStyles.labelSmall.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
            )
          else
            Text(
              mission.claimed ? 'Collected' : mission.rewardLabel,
              style: context.appTextStyles.labelSmall.copyWith(
                color: mission.claimed ? colors.success : colors.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
        ],
      ),
    );
  }
}

class _SubjectsSection extends ConsumerWidget {
  final AsyncValue<List<LearningPath>> pathsAsync;
  final String? selectedPathId;

  const _SubjectsSection({
    required this.pathsAsync,
    required this.selectedPathId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.4);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ScreenPadding(
          child: _SectionHeader(
            title: 'Your subjects',
            trailing: TextButton(
              onPressed: () => context.go(RouteNames.learningPath),
              child: const Text('See all'),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        pathsAsync.when(
          loading: () => const _ScreenPadding(
            child: _DashboardLoadingCard(label: 'Loading subjects'),
          ),
          error: (error, stackTrace) => const _ScreenPadding(
            child: _DashboardMessageCard(message: 'Could not load subjects.'),
          ),
          data: (paths) {
            if (paths.isEmpty) {
              return const _ScreenPadding(
                child: _DashboardMessageCard(message: 'No subjects yet.'),
              );
            }

            // The row runs to both screen edges, so a card cut off at the
            // edge clearly says "scroll for more"; the first card still lines
            // up with the rest of the screen.
            return SizedBox(
              height: 176 * scale,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: AppSpacing.horizontalScreen,
                itemCount: paths.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(width: AppSpacing.md),
                itemBuilder: (context, index) {
                  final path = paths[index];
                  final accent = _subjectAccentColor(context, index);
                  return _SubjectProgressCard(
                    path: path,
                    accent: accent,
                    isSelected: path.id == selectedPathId,
                    onTap: () => context.push(RouteNames.subjectPath(path.id)),
                  );
                },
              ),
            );
          },
        ),
      ],
    );
  }
}

class _SubjectProgressCard extends StatelessWidget {
  final LearningPath path;
  final Color accent;
  final bool isSelected;
  final VoidCallback onTap;

  const _SubjectProgressCard({
    required this.path,
    required this.accent,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    const progress = 0.0;

    return SizedBox(
      width: 255,
      child: AppPressable(
        onTap: onTap,
        borderRadius: AppDimensions.radiusCard,
        child: AppCard(
          padding: AppSpacing.paddingMd,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    // Room for two lines whatever the title, so every card
                    // lines up the same way.
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: _titleBlockHeight(context),
                      ),
                      child: Text(
                        path.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        softWrap: true,
                        style: context.appTextStyles.titleMedium,
                      ),
                    ),
                  ),
                  Icon(
                    isSelected ? Icons.my_location : Icons.folder_copy_outlined,
                    color: accent,
                    size: 20,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                '${path.topicCount} ${path.topicCount == 1 ? 'topic' : 'topics'}',
                style: context.appTextStyles.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.ms),
              Row(
                children: [
                  Expanded(
                    child: AppProgressBar(
                      value: progress,
                      accentColor: accent,
                      height: 5,
                      semanticLabel: '${path.title} progress',
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    '${(progress * 100).round()}%',
                    style: context.appTextStyles.labelSmall.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              AppBadge(
                label: _difficultyLabel(path.difficulty),
                variant: AppBadgeVariant.subjectAccent,
                accentColor: accent,
              ),
            ],
          ),
        ),
      ),
    );
  }

  double _titleBlockHeight(BuildContext context) {
    final style = context.appTextStyles.titleMedium;
    final lineHeight = (style.fontSize ?? 18) * (style.height ?? 1.3);
    return MediaQuery.textScalerOf(context).scale(lineHeight) * 2;
  }

  String _difficultyLabel(LearningPathDifficulty difficulty) {
    return switch (difficulty) {
      LearningPathDifficulty.beginner => 'Beginner',
      LearningPathDifficulty.intermediate => 'Growing',
      LearningPathDifficulty.advanced => 'Advanced',
    };
  }
}

class _QuickPracticeSection extends ConsumerWidget {
  final String? selectedPathId;

  const _QuickPracticeSection({required this.selectedPathId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionHeader(title: 'Quick practice'),
        const SizedBox(height: AppSpacing.sm),
        _QuickPracticeCards(selectedPathId: selectedPathId),
      ],
    );
  }
}

class _QuickPracticeCards extends ConsumerWidget {
  final String? selectedPathId;

  const _QuickPracticeCards({required this.selectedPathId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (selectedPathId == null) {
      // Nothing chosen yet: the cards lead to choosing a subject instead of
      // sitting there looking switched off.
      void pick() => context.go(RouteNames.learningPath);
      return _QuickPracticeRow(onQuiz: pick, onSuddenDeath: pick);
    }

    final chaptersAsync = ref.watch(chaptersProvider(selectedPathId!));
    return chaptersAsync.when(
      loading: () => const _QuickPracticeRow(),
      error: (error, stackTrace) => const _DashboardMessageCard(
        message: 'Quick practice is unavailable.',
      ),
      data: (chapters) {
        final chapter = chapters.isEmpty ? null : chapters.first;
        if (chapter == null) {
          return const _DashboardMessageCard(
            message: 'No practice topics available.',
          );
        }

        final topicsAsync = ref.watch(topicsProvider(chapter.id));
        return topicsAsync.when(
          loading: () => const _QuickPracticeRow(),
          error: (error, stackTrace) => const _DashboardMessageCard(
            message: 'Quick practice is unavailable.',
          ),
          data: (topics) {
            final topic =
                _firstIncompleteTopic(topics) ??
                (topics.isEmpty ? null : topics.first);
            return _QuickPracticeRow(
              onQuiz: topic == null
                  ? null
                  : () => context.push(
                      RouteNames.subjectPlayPath(selectedPathId!),
                    ),
              // Like the quiz card, it opens the Play screen (with Sudden Death
              // already chosen) instead of jumping straight into a game.
              onSuddenDeath: topic == null
                  ? null
                  : () => context.push(
                      RouteNames.playSetupPath(
                        subjectId: selectedPathId,
                        quizType: QuestionType.suddenDeath,
                      ),
                    ),
            );
          },
        );
      },
    );
  }
}

class _QuickPracticeRow extends StatelessWidget {
  final VoidCallback? onQuiz;
  final VoidCallback? onSuddenDeath;

  const _QuickPracticeRow({this.onQuiz, this.onSuddenDeath});

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _QuickPracticeCard(
              icon: Icons.quiz_rounded,
              title: 'Quick quiz',
              subtitle: '10 questions',
              accent: colors.primary,
              onTap: onQuiz,
            ),
          ),
          const SizedBox(width: AppSpacing.ms),
          Expanded(
            child: _QuickPracticeCard(
              icon: Icons.bolt_rounded,
              title: 'Sudden death',
              subtitle: 'Beat the clock',
              accent: AppColors.streakFire,
              onTap: onSuddenDeath,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickPracticeCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final VoidCallback? onTap;

  const _QuickPracticeCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final enabled = onTap != null;

    return AppPressable(
      onTap: onTap,
      borderRadius: AppDimensions.radiusCard,
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Opacity(
          opacity: enabled ? 1 : 0.62,
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: accent, size: 24),
              ),
              const SizedBox(width: AppSpacing.ms),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.appTextStyles.labelLarge.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.appTextStyles.labelSmall.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DailyRewardCard extends ConsumerWidget {
  const _DailyRewardCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rewardAsync = ref.watch(dailyRewardControllerProvider);
    final colors = context.themeColors;

    // No reward today (or it is still loading): nothing to show.
    final reward = rewardAsync.valueOrNull;
    if (reward == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppPressable(
        onTap: reward.claimedToday
            ? null
            : () {
                ref.read(dailyRewardControllerProvider.notifier).claim();
                HapticFeedback.mediumImpact();
              },
        borderRadius: AppDimensions.radiusCard,
        child: AppCard(
          padding: AppSpacing.paddingMd,
          variant: AppCardVariant.tinted,
          tintColor: colors.warning,
          child: Row(
            children: [
              Icon(
                reward.claimedToday ? Icons.check_circle : Icons.card_giftcard,
                color: reward.claimedToday ? colors.success : colors.warning,
              ),
              const SizedBox(width: AppSpacing.ms),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reward.claimedToday ? 'Claimed' : '+${reward.coins}',
                      style: context.appTextStyles.labelLarge,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Daily reward',
                      style: context.appTextStyles.labelSmall,
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: colors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

/// Premium floating game-HUD medallion for Shop, Chests, Spin, and Streak.
class _FloatingHudMedallion extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color primaryColor;
  final Color secondaryColor;
  final bool showDot;
  final VoidCallback onTap;

  const _FloatingHudMedallion({
    super.key,
    required this.icon,
    required this.label,
    required this.primaryColor,
    required this.secondaryColor,
    required this.onTap,
    this.showDot = false,
  });

  @override
  Widget build(BuildContext context) {
    final styles = context.appTextStyles;

    return AppPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: SizedBox(
        width: 52,
        height: 46,
        child: Stack(
          alignment: Alignment.topCenter,
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [primaryColor, secondaryColor],
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.72),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: primaryColor.withValues(alpha: 0.45),
                    blurRadius: 12,
                    offset: const Offset(0, 3),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 6,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Top glossy glass highlight.
                  Positioned(
                    top: 3,
                    left: 7,
                    right: 7,
                    child: Container(
                      height: 10,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white.withValues(alpha: 0.45),
                            Colors.white.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Icon(icon, color: Colors.white, size: 20),
                  ),
                ],
              ),
            ),
            if (showDot)
              Positioned(
                top: -1,
                right: 4,
                child: Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.8),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFEF4444).withValues(alpha: 0.6),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
              ),
            Positioned(
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                decoration: BoxDecoration(
                  color: const Color(0xFF0B1026),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: primaryColor.withValues(alpha: 0.85),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.4),
                      blurRadius: 4,
                    ),
                  ],
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  style: styles.labelSmall.copyWith(
                    color: Colors.white,
                    fontSize: 8.5,
                    letterSpacing: 0.4,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The side gutter of the screen. The page list itself has none, so a row can
/// run to the screen edge.
class _ScreenPadding extends StatelessWidget {
  final Widget child;

  const _ScreenPadding({required this.child});

  @override
  Widget build(BuildContext context) {
    return Padding(padding: AppSpacing.horizontalScreen, child: child);
  }
}

/// Space below a section that may be left out: it goes with the section, so
/// nothing is left over when the section is hidden.
class _SectionGap extends StatelessWidget {
  final Widget child;

  const _SectionGap({required this.child});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: child,
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const _SectionHeader({required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: context.appTextStyles.titleMedium.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// Shown when no learning path has been chosen yet: one clear next step
/// instead of an empty message.
class _ChoosePathCard extends StatelessWidget {
  final VoidCallback onTap;

  const _ChoosePathCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return AppPressable(
      key: const Key('choose_path_card'),
      onTap: onTap,
      borderRadius: AppDimensions.radiusCard,
      child: AppCard(
        padding: AppSpacing.paddingMd,
        variant: AppCardVariant.tinted,
        tintColor: colors.primary,
        child: Row(
          children: [
            Icon(Icons.explore_rounded, color: colors.primary, size: 30),
            const SizedBox(width: AppSpacing.ms),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pick your first subject',
                    style: context.appTextStyles.labelLarge,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Choose a learning path to unlock goals and practice.',
                    style: context.appTextStyles.labelSmall.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: colors.textSecondary),
          ],
        ),
      ),
    );
  }
}

class _DashboardLoadingCard extends StatelessWidget {
  final String label;

  const _DashboardLoadingCard({required this.label});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        children: [
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(label, style: context.appTextStyles.bodyMedium)),
        ],
      ),
    );
  }
}

class _DashboardMessageCard extends StatelessWidget {
  final String message;

  const _DashboardMessageCard({required this.message});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Text(message, style: context.appTextStyles.bodyMedium),
    );
  }
}

Topic? _firstIncompleteTopic(List<Topic> topics) {
  for (final topic in topics) {
    if (!topic.isCompleted) return topic;
  }
  return null;
}

Color _subjectAccentColor(BuildContext context, int index) {
  final colors = context.themeColors;
  final accents = [
    colors.subjectAccountancy,
    colors.subjectBusinessStudies,
    colors.subjectEconomics,
  ];
  return accents[index % accents.length];
}

class _HomeHeroCarousel extends ConsumerStatefulWidget {
  final Widget mascotCard;

  const _HomeHeroCarousel({required this.mascotCard});

  @override
  ConsumerState<_HomeHeroCarousel> createState() => _HomeHeroCarouselState();
}

class _HomeHeroCarouselState extends ConsumerState<_HomeHeroCarousel> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final battle = ref.watch(adminLiveBattleProvider);

    final cards = <Widget>[
      widget.mascotCard,
      _CarouselBattleCard(
        key: const Key('dashboard-admin-battle-card'),
        badgeText: battle?.isLiveNow == true ? 'LIVE BATTLE' : 'UPCOMING',
        badgeColor: colors.error,
        rightMeta: battle != null
            ? '${battle.joinedPlayers}/${battle.maxPlayers} Joined'
            : 'Open Room',
        title: battle?.title ?? 'Mega Class Battle',
        subtitle: battle != null
            ? '${battle.subjectLabel} • ${battle.questionCount} Qs • ${battle.mode.label}'
            : 'Accountancy • 10 Qs • MCQ Quiz',
        subtitleColor: const Color(0xFF1D4ED8),
        description:
            'Join your teacher/admin room using the live battle code or QR.',
        ctaLabel: 'Join',
        icon: Icons.emoji_events_rounded,
        backgroundImageAsset: 'assets/images/mega_class_battle_bg.jpg',
        onTap: () => context.push(
          battle != null
              ? '${RouteNames.multiplayer}?battleId=${Uri.encodeComponent(battle.id)}'
              : RouteNames.multiplayer,
        ),
      ),
      _CarouselBattleCard(
        key: const Key('dashboard-championship-battle-card'),
        badgeText: 'WEEKLY EVENT',
        badgeColor: AppColors.coinGold,
        badgeTextColor: Colors.black,
        rightMeta: 'Up to 100 Players',
        title: 'Championship Battle',
        subtitle: '50 Questions • Top Performers • Special Prizes',
        subtitleColor: const Color(0xFFB45309),
        description:
            'Compete against top learners across classes for weekly podium rewards.',
        ctaLabel: 'Enter',
        icon: Icons.workspace_premium_rounded,
        backgroundImageAsset: 'assets/images/championship_battle_bg.jpg',
        onTap: () => context.push(RouteNames.multiplayer),
      ),
      _CarouselBattleCard(
        key: const Key('dashboard-clan-battle-card'),
        badgeText: 'SQUAD VS SQUAD',
        badgeColor: colors.success,
        rightMeta: 'Team Arena',
        title: 'Clan Battle',
        subtitle: 'Class & College Rivalries • Earn Clan Points',
        subtitleColor: const Color(0xFF047857),
        description:
            'Team up with your squad, defend your rank, and climb the clan ladder.',
        ctaLabel: 'Battle',
        icon: Icons.shield_rounded,
        backgroundImageAsset: 'assets/images/clan_battle_bg.jpg',
        onTap: () => context.push(RouteNames.multiplayer),
      ),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 204,
          child: PageView.builder(
            key: const Key('home-hero-carousel'),
            controller: _pageController,
            itemCount: cards.length,
            onPageChanged: (index) => setState(() => _currentPage = index),
            itemBuilder: (context, index) => Padding(
              padding: AppSpacing.horizontalScreen,
              child: cards[index],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < cards.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: _currentPage == i ? 20 : 7,
                height: 7,
                decoration: BoxDecoration(
                  color: _currentPage == i
                      ? colors.primary
                      : colors.border.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _CarouselBattleCard extends StatelessWidget {
  final String badgeText;
  final Color badgeColor;
  final Color badgeTextColor;
  final String rightMeta;
  final String title;
  final String subtitle;
  final Color subtitleColor;
  final String description;
  final String ctaLabel;
  final IconData icon;
  final String backgroundImageAsset;
  final VoidCallback onTap;

  const _CarouselBattleCard({
    super.key,
    required this.badgeText,
    required this.badgeColor,
    this.badgeTextColor = Colors.white,
    required this.rightMeta,
    required this.title,
    required this.subtitle,
    required this.subtitleColor,
    required this.description,
    required this.ctaLabel,
    required this.icon,
    required this.backgroundImageAsset,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final textStyles = context.appTextStyles;

    return AppPressable(
      onTap: onTap,
      borderRadius: AppDimensions.radiusCard,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: AppDimensions.radiusCard,
          boxShadow: [
            BoxShadow(
              color: colors.primary.withValues(alpha: 0.22),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: AppDimensions.radiusCard,
          border: Border.all(
            color: colors.primary.withValues(alpha: 0.35),
            width: 1.2,
          ),
        ),
        child: ClipRRect(
          borderRadius: AppDimensions.radiusCard,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                backgroundImageAsset,
                fit: BoxFit.cover,
                alignment: Alignment.center,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    stops: const [0.0, 0.18, 0.38, 0.58],
                    colors: [
                      Colors.white,
                      Colors.white.withValues(alpha: 0.92),
                      Colors.white.withValues(alpha: 0.45),
                      Colors.white.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: AppSpacing.paddingMd,
                child: Stack(
                  children: [
                    Positioned(
                      top: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.82),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          rightMeta,
                          style: textStyles.caption.copyWith(
                            color: const Color(0xFF0F172A),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    FractionallySizedBox(
                      widthFactor: 0.62,
                      alignment: Alignment.centerLeft,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: badgeColor,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: badgeTextColor,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  badgeText,
                                  style: textStyles.labelSmall.copyWith(
                                    color: badgeTextColor,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                title,
                                style: textStyles.titleLarge.copyWith(
                                  color: const Color(0xFF0F172A),
                                  fontWeight: FontWeight.w800,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                subtitle,
                                style: textStyles.caption.copyWith(
                                  color: subtitleColor,
                                  fontWeight: FontWeight.w800,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                description,
                                style: textStyles.caption.copyWith(
                                  color: Colors.black,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.sm,
                            ),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [colors.primary, colors.violet],
                              ),
                              borderRadius: AppDimensions.radiusCircular,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  icon,
                                  color: Colors.white,
                                  size: 16,
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Text(
                                  ctaLabel,
                                  style: textStyles.labelLarge.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
