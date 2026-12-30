import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_theme_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_pressable.dart';
import '../../../../shared/widgets/app_progress_bar.dart';
import '../achievements.dart';
import 'achievement_medal.dart';

/// A grid of badges: lit once earned, grey with a progress bar until then.
/// Tapping one says what it takes to earn it and lets you claim its reward.
class AchievementsSection extends StatelessWidget {
  final List<Achievement> items;
  final Set<String> claimedIds;
  final ValueChanged<Achievement>? onClaim;

  const AchievementsSection({
    super.key,
    required this.items,
    this.claimedIds = const <String>{},
    this.onClaim,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final styles = context.appTextStyles;
    final unlocked = items.where((a) => a.unlocked).length;
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.4);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Achievements',
                style: styles.titleMedium.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            Text(
              '$unlocked/${items.length}',
              key: const Key('achievements_count'),
              style: styles.labelLarge.copyWith(color: colors.textSecondary),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: AppSpacing.ms,
            crossAxisSpacing: AppSpacing.ms,
            mainAxisExtent: 132 * scale,
          ),
          itemBuilder: (context, index) {
            final item = items[index];
            final claimed = claimedIds.contains(item.id);
            return _BadgeTile(
              achievement: item,
              claimed: claimed,
              onTap: () => _showDetail(context, item, claimed),
            );
          },
        ),
      ],
    );
  }

  void _showDetail(BuildContext context, Achievement a, bool claimed) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: context.themeColors.surface,
      builder: (sheetContext) => _BadgeDetail(
        achievement: a,
        claimed: claimed,
        onClaim: onClaim == null
            ? null
            : () {
                Navigator.of(sheetContext).pop();
                onClaim!(a);
              },
      ),
    );
  }
}

class _BadgeTile extends StatelessWidget {
  final Achievement achievement;
  final bool claimed;
  final VoidCallback onTap;

  const _BadgeTile({
    required this.achievement,
    required this.claimed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final styles = context.appTextStyles;
    final a = achievement;
    final canClaim = a.unlocked && !claimed;

    return AppPressable(
      onTap: onTap,
      borderRadius: AppDimensions.radiusCard,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.cardBackground,
          borderRadius: AppDimensions.radiusCard,
          border: Border.all(
            color: canClaim
                ? AppColors.coinGold
                : a.unlocked
                ? a.color.withValues(alpha: 0.7)
                : colors.border,
            width: canClaim ? 1.6 : 1.0,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Column(
            children: [
              _BadgeIcon(achievement: a, size: 52),
              const SizedBox(height: AppSpacing.xs),
              Expanded(
                child: Center(
                  child: Text(
                    a.title,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: styles.labelSmall.copyWith(
                      fontWeight: FontWeight.w700,
                      color: a.unlocked
                          ? colors.textPrimary
                          : colors.textSecondary,
                    ),
                  ),
                ),
              ),
              if (canClaim)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.coinGold,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'CLAIM',
                    style: styles.caption.copyWith(
                      color: Colors.black,
                      fontWeight: FontWeight.w900,
                      fontSize: 9.5,
                    ),
                  ),
                )
              else if (a.unlocked)
                Text(
                  'Claimed ✓',
                  style: styles.caption.copyWith(
                    color: colors.success,
                    fontWeight: FontWeight.w800,
                    fontSize: 10,
                  ),
                )
              else
                AppProgressBar(
                  value: a.progress,
                  height: 4,
                  accentColor: a.color,
                  semanticLabel: '${a.title} progress',
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BadgeIcon extends StatelessWidget {
  final Achievement achievement;
  final double size;

  const _BadgeIcon({required this.achievement, required this.size});

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final a = achievement;
    final on = a.unlocked;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        AchievementMedalWidget(
          artwork: a.artwork,
          color: a.color,
          size: size,
          unlocked: on,
        ),
        if (!on)
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: colors.cardBackground,
                shape: BoxShape.circle,
                border: Border.all(color: colors.borderStrong),
              ),
              child: Icon(
                Icons.lock_rounded,
                size: size * 0.22,
                color: colors.textMuted,
              ),
            ),
          ),
      ],
    );
  }
}

class _BadgeDetail extends StatelessWidget {
  final Achievement achievement;
  final bool claimed;
  final VoidCallback? onClaim;

  const _BadgeDetail({
    required this.achievement,
    required this.claimed,
    this.onClaim,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final styles = context.appTextStyles;
    final a = achievement;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: _BadgeIcon(achievement: a, size: 84)),
            const SizedBox(height: AppSpacing.md),
            Text(
              a.title,
              textAlign: TextAlign.center,
              style: styles.titleLarge,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              a.description,
              textAlign: TextAlign.center,
              style: styles.bodyMedium.copyWith(color: colors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.sm),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.coinGold.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Reward: ${a.rewardLabel}',
                  style: styles.labelSmall.copyWith(
                    color: AppColors.coinGold,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (a.unlocked && !claimed && onClaim != null)
              AppButton(
                label: 'Claim ${a.rewardLabel}',
                onPressed: onClaim,
              )
            else if (a.unlocked)
              Text(
                'Reward Claimed ✓',
                textAlign: TextAlign.center,
                style: styles.labelLarge.copyWith(color: colors.success),
              )
            else ...[
              AppProgressBar(
                value: a.progress,
                height: 8,
                accentColor: a.color,
                semanticLabel: '${a.title} progress',
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                a.progressLabel,
                textAlign: TextAlign.center,
                style: styles.labelLarge.copyWith(color: colors.textSecondary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
