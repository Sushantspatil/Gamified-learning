import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_theme_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../achievements.dart';
import 'achievement_medal.dart';

OverlayEntry? _activeAchievementBanner;

/// Shows a top-of-screen floating achievement banner (Xbox / Brawl Stars style)
/// that drops down below the status bar, grabs attention with the glowing 3D
/// medal, and auto-dismisses or opens [onTap] when tapped.
void showAchievementUnlockBanner(
  BuildContext context, {
  required Achievement achievement,
  String headerText = 'ACHIEVEMENT UNLOCKED!',
  String? subtitleOverride,
  String? actionLabel,
  VoidCallback? onTap,
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;

  _activeAchievementBanner?.remove();
  _activeAchievementBanner = null;

  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (ctx) => _AchievementBannerOverlay(
      achievement: achievement,
      headerText: headerText,
      subtitleOverride: subtitleOverride,
      actionLabel: actionLabel,
      onTap: onTap,
      onDismissed: () {
        if (_activeAchievementBanner == entry) {
          _activeAchievementBanner = null;
        }
        if (entry.mounted) {
          entry.remove();
        }
      },
    ),
  );

  _activeAchievementBanner = entry;
  overlay.insert(entry);
}

class _AchievementBannerOverlay extends StatefulWidget {
  final Achievement achievement;
  final String headerText;
  final String? subtitleOverride;
  final String? actionLabel;
  final VoidCallback? onTap;
  final VoidCallback onDismissed;

  const _AchievementBannerOverlay({
    required this.achievement,
    required this.headerText,
    this.subtitleOverride,
    this.actionLabel,
    this.onTap,
    required this.onDismissed,
  });

  @override
  State<_AchievementBannerOverlay> createState() =>
      _AchievementBannerOverlayState();
}

class _AchievementBannerOverlayState extends State<_AchievementBannerOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: const Offset(0, -1.2),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));

  Timer? _dismissTimer;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _controller.forward();
    _dismissTimer = Timer(const Duration(milliseconds: 3400), _dismiss);
  }

  Future<void> _dismiss() async {
    if (_dismissing || !mounted) return;
    _dismissing = true;
    _dismissTimer?.cancel();
    await _controller.reverse();
    if (mounted) {
      widget.onDismissed();
    }
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final styles = context.appTextStyles;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final a = widget.achievement;
    final topInset = MediaQuery.paddingOf(context).top;

    return Positioned(
      top: topInset + AppSpacing.sm,
      left: AppSpacing.md,
      right: AppSpacing.md,
      child: Material(
        color: Colors.transparent,
        child: SlideTransition(
          position: _slide,
          child: Dismissible(
            key: ValueKey('ach_banner_${a.id}_${widget.headerText}'),
            direction: DismissDirection.up,
            onDismissed: (_) {
              _dismissTimer?.cancel();
              widget.onDismissed();
            },
            child: GestureDetector(
              onTap: () {
                _dismiss();
                widget.onTap?.call();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm + 2,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isDark
                        ? [
                            const Color(0xFF1E223D),
                            a.color.withValues(alpha: 0.24),
                          ]
                        : [
                            colors.surface,
                            a.color.withValues(alpha: 0.14),
                          ],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AppColors.coinGold.withValues(alpha: 0.75),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.coinGold.withValues(
                        alpha: isDark ? 0.28 : 0.20,
                      ),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.14),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    AchievementMedalWidget(
                      artwork: a.artwork,
                      color: a.color,
                      size: 44,
                      unlocked: true,
                    ),
                    const SizedBox(width: AppSpacing.sm + 2),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.headerText,
                            style: styles.caption.copyWith(
                              color: AppColors.coinGold,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                              fontSize: 10,
                            ),
                          ),
                          Text(
                            a.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: styles.titleMedium.copyWith(
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            widget.subtitleOverride ?? a.rewardLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: styles.caption.copyWith(
                              color: colors.textSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (widget.actionLabel != null) ...[
                      const SizedBox(width: AppSpacing.xs),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.coinGold,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          widget.actionLabel!,
                          style: styles.caption.copyWith(
                            color: Colors.black,
                            fontWeight: FontWeight.w900,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
