import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../core/constants/feature_flags.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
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
import '../../../daily_missions/domain/entities/daily_mission.dart';
import '../../../daily_missions/presentation/providers/daily_mission_providers.dart';
import '../../../learning_paths/domain/entities/learning_path.dart';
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

    return ReminderHost(
      child: GameScaffold(
        body: SafeArea(
          bottom: false,
          child: ListView(
            // No side padding here: each block pads itself, so the subjects row
            // can run to the screen edges.
            padding: const EdgeInsets.only(top: AppSpacing.md, bottom: 96),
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
                child: _WhiteQuickTilesRow(
                  streakAsync: streakAsync,
                  rewards: rewards,
                ),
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
        ),
      ),
    );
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
        final readyToCollect = missions
            .where((mission) => mission.canClaim)
            .length;
        final allCollected = missions.every((mission) => mission.claimed);
        final colors = context.themeColors;
        final footerText = readyToCollect > 0
            ? (readyToCollect == 1
                  ? '1 reward ready to collect!'
                  : '$readyToCollect rewards ready to collect!')
            : allCollected
            ? 'All rewards collected. New goals tomorrow!'
            : 'Play a quick round to finish goals';

        return _SectionGap(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SectionHeader(
                title: 'Today\'s goal',
                trailing: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: allCollected
                        ? colors.success.withValues(alpha: 0.16)
                        : readyToCollect > 0
                        ? AppColors.coinGold.withValues(alpha: 0.18)
                        : colors.primary.withValues(alpha: 0.14),
                    borderRadius: AppDimensions.radiusCircular,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        allCollected
                            ? Icons.emoji_events_rounded
                            : readyToCollect > 0
                            ? Icons.card_giftcard_rounded
                            : Icons.bolt_rounded,
                        size: 14,
                        color: allCollected
                            ? colors.success
                            : readyToCollect > 0
                            ? AppColors.coinGold
                            : colors.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$completed of $total',
                        style: context.appTextStyles.labelSmall.copyWith(
                          color: allCollected
                              ? colors.success
                              : readyToCollect > 0
                              ? AppColors.coinGold
                              : colors.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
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
                        AppSpacing.xs,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Semantics(
                              label: 'Today\'s goal progress',
                              value: '$completed of $total',
                              child: Row(
                                children: [
                                  for (var i = 0; i < total; i++) ...[
                                    if (i > 0) const SizedBox(width: 6),
                                    Expanded(
                                      child: AnimatedContainer(
                                        duration: const Duration(
                                          milliseconds: 350,
                                        ),
                                        height: 10,
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              AppDimensions.radiusCircular,
                                          gradient: i < completed
                                              ? LinearGradient(
                                                  colors: [
                                                    colors.primary,
                                                    AppColors.coinGold,
                                                  ],
                                                )
                                              : null,
                                          color: i < completed
                                              ? null
                                              : colors.border.withValues(
                                                  alpha: 0.45,
                                                ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: allCollected
                                  ? colors.success.withValues(alpha: 0.16)
                                  : AppColors.coinGold.withValues(alpha: 0.16),
                            ),
                            child: Icon(
                              allCollected
                                  ? Icons.verified_rounded
                                  : Icons.emoji_events_rounded,
                              size: 16,
                              color: allCollected
                                  ? colors.success
                                  : AppColors.coinGold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    for (final mission in missions)
                      _DailyMissionRow(mission: mission),
                    const SizedBox(height: AppSpacing.md),
                    AppPressable(
                      onTap: (readyToCollect == 0 && !allCollected)
                          ? () => context.go(RouteNames.practice)
                          : null,
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(
                          AppDimensions.borderRadiusCard,
                        ),
                      ),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.ms,
                        ),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: readyToCollect > 0
                                ? [
                                    AppColors.coinGold.withValues(alpha: 0.20),
                                    colors.primary.withValues(alpha: 0.12),
                                  ]
                                : allCollected
                                ? [
                                    colors.success.withValues(alpha: 0.14),
                                    colors.success.withValues(alpha: 0.08),
                                  ]
                                : [
                                    colors.primary.withValues(alpha: 0.12),
                                    colors.violet.withValues(alpha: 0.08),
                                  ],
                          ),
                          borderRadius: const BorderRadius.vertical(
                            bottom: Radius.circular(
                              AppDimensions.borderRadiusCard,
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                footerText,
                                textAlign: TextAlign.center,
                                style: context.appTextStyles.labelLarge
                                    .copyWith(
                                      color: allCollected
                                          ? colors.success
                                          : readyToCollect > 0
                                          ? AppColors.coinGold
                                          : colors.primary,
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                            ),
                            if (readyToCollect == 0 && !allCollected) ...[
                              const SizedBox(width: 6),
                              Icon(
                                Icons.arrow_forward_rounded,
                                size: 16,
                                color: colors.primary,
                              ),
                            ],
                          ],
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
    final isClaimed = mission.claimed;
    final canClaim = mission.canClaim;
    final progress = mission.targetCount <= 0
        ? (isCompleted ? 1.0 : 0.0)
        : (mission.progressCount / mission.targetCount).clamp(0.0, 1.0);
    final isGemReward = mission.rewardLabel.toLowerCase().contains('gem');
    final rewardAccent = isGemReward ? AppColors.gemCyan : AppColors.coinGold;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        0,
      ),
      child: AppPressable(
        onTap: (!isCompleted && !canClaim && !isClaimed)
            ? () => context.go(RouteNames.practice)
            : null,
        borderRadius: AppDimensions.radiusMd,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.ms),
          decoration: BoxDecoration(
            borderRadius: AppDimensions.radiusMd,
            color: canClaim
                ? AppColors.coinGold.withValues(alpha: 0.10)
                : isClaimed
                ? colors.success.withValues(alpha: 0.06)
                : colors.backgroundSecondary.withValues(alpha: 0.55),
            border: Border.all(
              color: canClaim
                  ? AppColors.coinGold.withValues(alpha: 0.55)
                  : isClaimed
                  ? colors.success.withValues(alpha: 0.25)
                  : colors.border.withValues(alpha: 0.65),
              width: canClaim ? 1.3 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isClaimed
                      ? colors.success.withValues(alpha: 0.18)
                      : canClaim
                      ? AppColors.coinGold.withValues(alpha: 0.22)
                      : colors.primary.withValues(alpha: 0.14),
                ),
                child: Icon(
                  isClaimed
                      ? Icons.check_rounded
                      : canClaim
                      ? Icons.card_giftcard_rounded
                      : Icons.bolt_rounded,
                  color: isClaimed
                      ? colors.success
                      : canClaim
                      ? AppColors.coinGold
                      : colors.primary,
                  size: 18,
                ),
              ),
              const SizedBox(width: AppSpacing.ms),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      mission.title,
                      softWrap: true,
                      style: context.appTextStyles.labelLarge.copyWith(
                        decoration:
                            isClaimed ? TextDecoration.lineThrough : null,
                        decorationColor: colors.textSecondary,
                        color: isClaimed
                            ? colors.textSecondary
                            : colors.textPrimary,
                      ),
                    ),
                    if (!isCompleted) ...[
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Expanded(
                            child: AppProgressBar(
                              value: progress,
                              height: 5,
                              accentColor: colors.primary,
                              trackColor: colors.border.withValues(alpha: 0.55),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Text(
                            '${mission.progressCount} of ${mission.targetCount}',
                            style: context.appTextStyles.labelSmall.copyWith(
                              color: colors.textSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              if (canClaim)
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
                      gradient: const LinearGradient(
                        colors: [Color(0xFFF59E0B), Color(0xFFEAB308)],
                      ),
                      borderRadius: AppDimensions.radiusCircular,
                    ),
                    child: _collecting
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.black,
                            ),
                          )
                        : Text(
                            'Collect ${mission.rewardLabel}',
                            style: context.appTextStyles.labelSmall.copyWith(
                              color: Colors.black,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                  ),
                )
              else if (isClaimed)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colors.success.withValues(alpha: 0.14),
                    borderRadius: AppDimensions.radiusCircular,
                  ),
                  child: Text(
                    'Collected',
                    style: context.appTextStyles.labelSmall.copyWith(
                      color: colors.success,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: rewardAccent.withValues(alpha: 0.15),
                    borderRadius: AppDimensions.radiusCircular,
                    border: Border.all(
                      color: rewardAccent.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isGemReward
                            ? Icons.diamond_rounded
                            : Icons.monetization_on_rounded,
                        size: 13,
                        color: rewardAccent,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        mission.rewardLabel,
                        style: context.appTextStyles.labelSmall.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w800,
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
              onPressed: () => context.go(RouteNames.practice),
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
                    onTap: () => context.push(
                      RouteNames.playSetupPath(subjectId: path.id),
                    ),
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

/// Four floating-style white rounded-square quick tiles (Shop, Chests, Free
/// spin, Streak) matching the clean mobile-game reference style.
class _WhiteQuickTilesRow extends ConsumerWidget {
  final AsyncValue<Streak> streakAsync;
  final dynamic rewards;

  const _WhiteQuickTilesRow({
    required this.streakAsync,
    required this.rewards,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canSpin = rewards.canSpinOn(
      dateKey(ref.read(rewardsClockProvider)()),
    ) as bool;
    final chestReady = rewards.anyChestReady as bool;
    final streakCount = streakAsync.valueOrNull?.currentStreak ?? 0;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: _WhiteQuickTile(
            key: const Key('floating_shop_button'),
            icon: Image.asset(
              'assets/icons/quick_shop.png',
              width: 40,
              height: 40,
              fit: BoxFit.contain,
            ),
            label: 'Shop',
            onTap: () => context.push(RouteNames.shop),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _WhiteQuickTile(
            key: const Key('floating_chests_button'),
            icon: Image.asset(
              'assets/chests/golden/closed.png',
              width: 42,
              height: 42,
              fit: BoxFit.contain,
            ),
            label: chestReady ? 'Open' : 'Chests',
            badgeCount: chestReady ? 1 : null,
            onTap: () => context.push(RouteNames.chest),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _WhiteQuickTile(
            key: const Key('floating_spin_button'),
            icon: Image.asset(
              'assets/icons/quick_spin.png',
              width: 40,
              height: 40,
              fit: BoxFit.contain,
            ),
            label: canSpin ? 'Free spin' : 'Spin',
            badgeCount: canSpin ? 1 : null,
            onTap: () => context.push(RouteNames.spinWheel),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _WhiteQuickTile(
            key: const Key('floating_streak_button'),
            icon: const _StreakFlameIcon(size: 36),
            label: streakCount > 0 ? '$streakCount days' : 'Streak',
            onTap: () => _showStreakSheet(context, streakAsync),
          ),
        ),
      ],
    );
  }
}

class _WhiteQuickTile extends StatelessWidget {
  final Widget icon;
  final String label;
  final int? badgeCount;
  final VoidCallback onTap;

  const _WhiteQuickTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.badgeCount,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final styles = context.appTextStyles;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tileColor = isDark
        ? Colors.white
        : Color.alphaBlend(
            colors.primary.withValues(alpha: 0.10),
            colors.surfaceElevated,
          );
    final tileBorder = isDark
        ? colors.border.withValues(alpha: 0.35)
        : colors.borderStrong.withValues(alpha: 0.75);

    return AppPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: tileColor,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: tileBorder,
                    width: isDark ? 1 : 1.2,
                  ),
                ),
                child: icon,
              ),
              if (badgeCount != null)
                Positioned(
                  top: -5,
                  right: -5,
                  child: Container(
                    width: 20,
                    height: 20,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.8),
                    ),
                    child: Text(
                      '$badgeCount',
                      style: styles.labelSmall.copyWith(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        height: 1,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: styles.caption.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _StreakFlameIcon extends StatelessWidget {
  final double size;

  const _StreakFlameIcon({required this.size});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: const _StreakFlamePainter(),
    );
  }
}

class _StreakFlamePainter extends CustomPainter {
  const _StreakFlamePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final outer = Path()
      ..moveTo(w * 0.52, h * 0.06)
      ..cubicTo(w * 0.60, h * 0.24, w * 0.84, h * 0.36, w * 0.84, h * 0.62)
      ..cubicTo(w * 0.84, h * 0.83, w * 0.69, h * 0.94, w * 0.50, h * 0.94)
      ..cubicTo(w * 0.30, h * 0.94, w * 0.16, h * 0.82, w * 0.16, h * 0.62)
      ..cubicTo(w * 0.16, h * 0.45, w * 0.26, h * 0.34, w * 0.32, h * 0.26)
      ..cubicTo(w * 0.32, h * 0.38, w * 0.38, h * 0.42, w * 0.40, h * 0.36)
      ..cubicTo(w * 0.42, h * 0.24, w * 0.46, h * 0.14, w * 0.52, h * 0.06)
      ..close();

    final outerPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFF8C1A), Color(0xFFFF4D00), Color(0xFFD92B00)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(outer, outerPaint);

    final inner = Path()
      ..moveTo(w * 0.51, h * 0.34)
      ..cubicTo(w * 0.60, h * 0.48, w * 0.72, h * 0.56, w * 0.72, h * 0.70)
      ..cubicTo(w * 0.72, h * 0.84, w * 0.62, h * 0.90, w * 0.50, h * 0.90)
      ..cubicTo(w * 0.38, h * 0.90, w * 0.28, h * 0.82, w * 0.28, h * 0.70)
      ..cubicTo(w * 0.28, h * 0.56, w * 0.40, h * 0.48, w * 0.51, h * 0.34)
      ..close();

    final innerPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFE566), Color(0xFFFFAA00)],
      ).createShader(Rect.fromLTWH(0, h * 0.34, w, h * 0.56));
    canvas.drawPath(inner, innerPaint);

    final core = Path()
      ..moveTo(w * 0.50, h * 0.56)
      ..cubicTo(w * 0.57, h * 0.66, w * 0.62, h * 0.72, w * 0.62, h * 0.79)
      ..cubicTo(w * 0.62, h * 0.86, w * 0.57, h * 0.89, w * 0.50, h * 0.89)
      ..cubicTo(w * 0.43, h * 0.89, w * 0.38, h * 0.86, w * 0.38, h * 0.79)
      ..cubicTo(w * 0.38, h * 0.72, w * 0.43, h * 0.66, w * 0.50, h * 0.56)
      ..close();

    canvas.drawPath(core, Paint()..color = const Color(0xFFFFF7C2));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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
            ? '${battle.subjectLabel} â€¢ ${battle.questionCount} Qs â€¢ ${battle.mode.label}'
            : 'Accountancy â€¢ 10 Qs â€¢ MCQ Quiz',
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
        subtitle: '50 Questions â€¢ Top Performers â€¢ Special Prizes',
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
        subtitle: 'Class & College Rivalries â€¢ Earn Clan Points',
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
