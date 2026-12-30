import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_theme_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_progress_bar.dart';
import '../../../../shared/widgets/game_scaffold.dart';
import '../../../../shared/widgets/theme_mode_menu.dart';
import '../../../career/presentation/providers/career_providers.dart';
import '../../../rewards/application/rewards_controller.dart';
import '../../../streaks/presentation/providers/streak_providers.dart';
import '../achievements.dart';
import '../providers/profile_providers.dart';
import '../widgets/achievements_section.dart';

/// Dedicated Achievements showcase screen (similar to Shop), keeping the
/// Profile screen clean while letting players browse all 10 trophies.
class AchievementsScreen extends ConsumerWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileControllerProvider).valueOrNull;
    final streak = ref.watch(streakControllerProvider).valueOrNull;
    final rewards = ref.watch(rewardsProvider);
    final career = ref.watch(careerProgressProvider);
    final colors = context.themeColors;
    final styles = context.appTextStyles;

    final items = computeAchievements(
      AchievementInputs(
        gamesPlayed: rewards.processedQuizIds.length,
        streak: streak?.currentStreak ?? 0,
        level: profile?.level ?? 1,
        hasSpun: rewards.lastSpinDate != null,
        careerStepsCompleted: career.completedStepIds.length,
        careerStars: career.totalStars,
      ),
    );
    final unlockedCount = items.where((a) => a.unlocked).length;
    final claimedIds = rewards.processedQuizIds
        .where((id) => id.startsWith('ach_'))
        .map((id) => id.substring(4))
        .toSet();
    final ratio = items.isEmpty ? 0.0 : unlockedCount / items.length;

    return GameScaffold(
      appBar: AppBar(
        title: const Text('Achievements'),
        actions: const [ThemeModeMenu(), SizedBox(width: AppSpacing.sm)],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppCard(
                variant: AppCardVariant.tinted,
                tintColor: colors.primary,
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Trophy Collection',
                          style: styles.titleMedium.copyWith(
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: colors.primary.withValues(alpha: 0.18),
                            borderRadius: AppDimensions.radiusCircular,
                          ),
                          child: Text(
                            '$unlockedCount / ${items.length} Unlocked',
                            style: styles.labelSmall.copyWith(
                              color: colors.primary,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    AppProgressBar(
                      value: ratio,
                      height: 8,
                      accentColor: colors.primary,
                      semanticLabel: 'Achievements progress',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              AchievementsSection(
                items: items,
                claimedIds: claimedIds,
                onClaim: (a) {
                  final granted = ref
                      .read(rewardsProvider.notifier)
                      .grantAchievementReward(
                        achievementId: a.id,
                        coins: a.rewardCoins,
                        gems: a.rewardGems,
                      );
                  if (granted) {
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          content: Text(
                            'Claimed ${a.rewardLabel} for ${a.title}!',
                          ),
                        ),
                      );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
