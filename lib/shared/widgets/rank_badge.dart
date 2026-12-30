import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_theme_colors.dart';
import '../../app/theme/app_typography.dart';

class RankTierInfo {
  final int tier;
  final String title;
  final int minLevel;
  final String assetPath;
  final Color glowColor;
  final double glowIntensity;

  const RankTierInfo({
    required this.tier,
    required this.title,
    required this.minLevel,
    required this.assetPath,
    required this.glowColor,
    required this.glowIntensity,
  });
}

/// Maps player levels to 10 progressive HD Rank Badges with increasing glow.
abstract final class RankBadgeCatalog {
  static const List<RankTierInfo> tiers = [
    RankTierInfo(
      tier: 1,
      title: 'Iron',
      minLevel: 1,
      assetPath: 'assets/badges/rank_1.png',
      glowColor: Color(0xFF94A3B8),
      glowIntensity: 0.0,
    ),
    RankTierInfo(
      tier: 2,
      title: 'Bronze',
      minLevel: 3,
      assetPath: 'assets/badges/rank_2.png',
      glowColor: Color(0xFFD97706),
      glowIntensity: 0.14,
    ),
    RankTierInfo(
      tier: 3,
      title: 'Emerald',
      minLevel: 5,
      assetPath: 'assets/badges/rank_3.png',
      glowColor: Color(0xFF10B981),
      glowIntensity: 0.26,
    ),
    RankTierInfo(
      tier: 4,
      title: 'Platinum',
      minLevel: 8,
      assetPath: 'assets/badges/rank_4.png',
      glowColor: Color(0xFF06B6D4),
      glowIntensity: 0.38,
    ),
    RankTierInfo(
      tier: 5,
      title: 'Gold',
      minLevel: 11,
      assetPath: 'assets/badges/rank_5.png',
      glowColor: AppColors.coinGold,
      glowIntensity: 0.50,
    ),
    RankTierInfo(
      tier: 6,
      title: 'Sapphire',
      minLevel: 15,
      assetPath: 'assets/badges/rank_6.png',
      glowColor: Color(0xFF3B82F6),
      glowIntensity: 0.62,
    ),
    RankTierInfo(
      tier: 7,
      title: 'Amethyst',
      minLevel: 20,
      assetPath: 'assets/badges/rank_7.png',
      glowColor: Color(0xFFA855F7),
      glowIntensity: 0.74,
    ),
    RankTierInfo(
      tier: 8,
      title: 'Ruby',
      minLevel: 26,
      assetPath: 'assets/badges/rank_8.png',
      glowColor: Color(0xFFEF4444),
      glowIntensity: 0.84,
    ),
    RankTierInfo(
      tier: 9,
      title: 'Mythic',
      minLevel: 33,
      assetPath: 'assets/badges/rank_9.png',
      glowColor: Color(0xFFC084FC),
      glowIntensity: 0.92,
    ),
    RankTierInfo(
      tier: 10,
      title: 'Legend',
      minLevel: 41,
      assetPath: 'assets/badges/rank_10.png',
      glowColor: Color(0xFFF59E0B),
      glowIntensity: 1.0,
    ),
  ];

  static RankTierInfo forLevel(int level) {
    var current = tiers.first;
    for (final tier in tiers) {
      if (level >= tier.minLevel) {
        current = tier;
      } else {
        break;
      }
    }
    return current;
  }

  static RankTierInfo? nextTierForLevel(int level) {
    for (final tier in tiers) {
      if (level < tier.minLevel) return tier;
    }
    return null;
  }
}

/// Renders the HD Rank Badge for [level] with a progressive outer glow that
/// intensifies on higher ranks.
class RankBadgeWidget extends StatelessWidget {
  final int level;
  final double size;
  final bool showGlow;
  final bool locked;

  const RankBadgeWidget({
    super.key,
    required this.level,
    this.size = 44,
    this.showGlow = true,
    this.locked = false,
  });

  @override
  Widget build(BuildContext context) {
    final tier = RankBadgeCatalog.forLevel(level);
    final intensity = (showGlow && !locked) ? tier.glowIntensity : 0.0;

    final badgeImage = Image.asset(
      tier.assetPath,
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => Icon(
        Icons.military_tech_rounded,
        size: size * 0.8,
        color: tier.glowColor,
      ),
    );

    final content = locked
        ? Opacity(
            opacity: 0.36,
            child: ColorFiltered(
              colorFilter: const ColorFilter.matrix(<double>[
                0.2126, 0.7152, 0.0722, 0, 0,
                0.2126, 0.7152, 0.0722, 0, 0,
                0.2126, 0.7152, 0.0722, 0, 0,
                0, 0, 0, 1, 0,
              ]),
              child: badgeImage,
            ),
          )
        : badgeImage;

    if (intensity <= 0.0) {
      return SizedBox(width: size, height: size, child: Center(child: content));
    }

    final glowSize = size * (1.16 + intensity * 0.24);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // Progressive radial glow scales with rank tier.
          Positioned(
            width: glowSize,
            height: glowSize,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    tier.glowColor.withValues(alpha: 0.22 + intensity * 0.38),
                    tier.glowColor.withValues(alpha: intensity * 0.16),
                    tier.glowColor.withValues(alpha: 0.0),
                  ],
                  stops: const [0.25, 0.65, 1.0],
                ),
                boxShadow: intensity >= 0.45
                    ? [
                        BoxShadow(
                          color: tier.glowColor.withValues(
                            alpha: 0.18 + intensity * 0.28,
                          ),
                          blurRadius: size * (0.24 + intensity * 0.26),
                          spreadRadius: intensity * 2.5,
                        ),
                      ]
                    : null,
              ),
            ),
          ),
          content,
        ],
      ),
    );
  }
}

/// Opens a bottom sheet displaying all 10 Rank Badge tiers and the player's
/// current progress.
Future<void> showRankRoadmapSheet(
  BuildContext context, {
  required int currentLevel,
}) {
  final currentTier = RankBadgeCatalog.forLevel(currentLevel);
  final nextTier = RankBadgeCatalog.nextTierForLevel(currentLevel);

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.themeColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      final colors = sheetContext.themeColors;
      final styles = sheetContext.appTextStyles;
      final isDark = Theme.of(sheetContext).brightness == Brightness.dark;

      return SafeArea(
        top: false,
        child: DraggableScrollableSheet(
          initialChildSize: 0.72,
          minChildSize: 0.50,
          maxChildSize: 0.90,
          expand: false,
          builder: (_, scrollController) => Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.borderStrong,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    RankBadgeWidget(level: currentLevel, size: 52),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${currentTier.title} · Lv $currentLevel',
                            style: styles.titleMedium.copyWith(
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            nextTier == null
                                ? 'Maximum Rank Achieved!'
                                : 'Next Rank: ${nextTier.title} at Lv ${nextTier.minLevel}',
                            style: styles.bodySmall.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Expanded(
                  child: GridView.builder(
                    controller: scrollController,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: AppSpacing.sm,
                          crossAxisSpacing: AppSpacing.sm,
                          childAspectRatio: 1.15,
                        ),
                    itemCount: RankBadgeCatalog.tiers.length,
                    itemBuilder: (_, index) {
                      final tier = RankBadgeCatalog.tiers[index];
                      final unlocked = currentLevel >= tier.minLevel;
                      final isCurrent = tier.tier == currentTier.tier;

                      return Container(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: isCurrent
                              ? tier.glowColor.withValues(
                                  alpha: isDark ? 0.18 : 0.12,
                                )
                              : colors.surfaceElevated,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: isCurrent
                                ? tier.glowColor
                                : colors.borderStrong.withValues(
                                    alpha: unlocked ? 0.65 : 0.35,
                                  ),
                            width: isCurrent ? 1.8 : 1.0,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            RankBadgeWidget(
                              level: tier.minLevel,
                              size: 54,
                              locked: !unlocked,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              tier.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: styles.labelSmall.copyWith(
                                color: unlocked
                                    ? colors.textPrimary
                                    : colors.textMuted,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              unlocked
                                  ? (isCurrent ? 'Current' : 'Unlocked')
                                  : 'Unlocks Lv ${tier.minLevel}',
                              style: styles.caption.copyWith(
                                color: isCurrent
                                    ? tier.glowColor
                                    : colors.textSecondary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

