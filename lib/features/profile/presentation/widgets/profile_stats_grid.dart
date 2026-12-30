import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_theme_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../shared/widgets/animated_count_text.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_pressable.dart';
import '../../../../shared/widgets/currency_icon.dart';
import '../../../../shared/widgets/live_streak_fire.dart';

/// Four tiles: streak, coins, gems, and selected subjects. Coins and gems
/// open the wallet; subjects open profile editing.
class ProfileStatsGrid extends StatelessWidget {
  final int streak;
  final int coins;
  final int gems;
  final int subjectCount;
  final VoidCallback onWallet;
  final VoidCallback? onSubjects;
  final VoidCallback? onStreak;

  const ProfileStatsGrid({
    super.key,
    required this.streak,
    required this.coins,
    required this.gems,
    required this.subjectCount,
    required this.onWallet,
    this.onSubjects,
    this.onStreak,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _StatTile(
                customIcon: LiveStreakFire(size: 26, lit: streak > 0),
                color: AppColors.streakFire,
                value: streak,
                label: 'Day streak',
                onTap: onStreak,
              ),
            ),
            const SizedBox(width: AppSpacing.ms),
            Expanded(
              child: _StatTile(
                customIcon: const SkillverseCoinIcon(size: 24),
                color: AppColors.coinGold,
                value: coins,
                label: 'Coins',
                onTap: onWallet,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.ms),
        Row(
          children: [
            Expanded(
              child: _StatTile(
                customIcon: const SkillverseGemIcon(size: 24),
                color: AppColors.gemCyan,
                value: gems,
                label: 'Gems',
                onTap: onWallet,
              ),
            ),
            const SizedBox(width: AppSpacing.ms),
            Expanded(
              child: _StatTile(
                icon: Icons.auto_stories_rounded,
                color: AppColors.xpPurple,
                value: subjectCount,
                label: 'Subjects',
                onTap: onSubjects,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  final IconData? icon;
  final Widget? customIcon;
  final Color color;
  final int value;
  final String label;
  final VoidCallback? onTap;

  const _StatTile({
    this.icon,
    this.customIcon,
    required this.color,
    required this.value,
    required this.label,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final styles = context.appTextStyles;

    final tile = AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.ms,
        vertical: AppSpacing.ms,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: customIcon ?? Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: AppSpacing.ms),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: AnimatedCountText(
                    value: value,
                    style: styles.titleLarge.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: styles.labelSmall.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return tile;
    return AppPressable(
      onTap: onTap,
      borderRadius: AppDimensions.radiusCard,
      child: tile,
    );
  }
}
