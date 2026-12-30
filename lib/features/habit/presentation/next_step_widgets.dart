import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/motion/app_motion.dart';
import '../../../app/router/route_names.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_theme_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../shared/widgets/app_pressable.dart';
import '../../../shared/widgets/app_progress_bar.dart';
import '../../../shared/widgets/app_top_toast.dart';
import '../../daily_missions/presentation/providers/daily_mission_providers.dart';
import '../domain/daily_ring.dart';
import '../domain/next_step.dart';
import 'daily_ring.dart';
import 'next_step_providers.dart';

/// On the home screen: the one thing to do next, with a big button. Left out
/// until the server has sent goals, so a server without them changes nothing.
class NextStepCard extends ConsumerWidget {
  const NextStepCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final step = ref.watch(nextStepProvider);
    if (step == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: _NextStepBody(
        key: const Key('next_step_card'),
        step: step,
        playLabel: 'Play now',
        onPlay: () => context.go(RouteNames.practice),
      ),
    );
  }
}

/// At the end of a game: what the game just did for today's goals and streak,
/// and what to do next. A reward that is ready can be collected right here.
///
/// It quietly shows nothing where there is no provider scope (some tests render
/// the result screens on their own) or no goals from the server.
class NextStepPanel extends StatelessWidget {
  /// A big, centred version with no card, for a screen of its own.
  final bool large;

  const NextStepPanel({super.key, this.large = false});

  @override
  Widget build(BuildContext context) {
    try {
      ProviderScope.containerOf(context, listen: false);
    } catch (_) {
      return const SizedBox.shrink();
    }
    return _NextStepPanelBody(large: large);
  }
}

class _NextStepPanelBody extends ConsumerWidget {
  final bool large;

  const _NextStepPanelBody({required this.large});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final step = ref.watch(nextStepProvider);
    if (step == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: _NextStepBody(
        key: const Key('next_step_panel'),
        step: step,
        heading: large ? null : 'Up next',
        large: large,
      ),
    );
  }
}

/// The shared look: an icon, a headline, a detail line, an optional progress bar
/// and an optional button.
class _NextStepBody extends ConsumerStatefulWidget {
  final NextStep step;
  final String? heading;

  /// A "Play" button for steps that are about playing; null leaves it out.
  final String? playLabel;
  final VoidCallback? onPlay;

  /// Big and centred, with no card around it.
  final bool large;

  const _NextStepBody({
    super.key,
    required this.step,
    this.heading,
    this.playLabel,
    this.onPlay,
    this.large = false,
  });

  @override
  ConsumerState<_NextStepBody> createState() => _NextStepBodyState();
}

class _NextStepBodyState extends ConsumerState<_NextStepBody> {
  bool _collecting = false;

  Future<void> _collect() async {
    if (_collecting) return;
    final step = widget.step;
    final label = rewardLabelOf(step);
    setState(() => _collecting = true);
    final problem = await collectNextStep(ref, step);
    if (!mounted) return;
    setState(() => _collecting = false);
    showTopToast(
      context,
      message: problem ?? '$label collected!',
      tone: problem == null ? AppToastTone.success : AppToastTone.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final styles = context.appTextStyles;
    final view = _viewOf(widget.step, colors);
    final segments = ringSegments(
      ref.watch(dailyMissionsControllerProvider).valueOrNull ?? const [],
    );

    final isCollect =
        widget.step is CollectGoal || widget.step is CollectStreakReward;
    String? actionLabel;
    VoidCallback? action;
    if (isCollect) {
      actionLabel = 'Collect ${rewardLabelOf(widget.step)}';
      action = _collecting ? null : _collect;
    } else if (widget.playLabel != null && widget.step is ContinueGoal) {
      actionLabel = widget.playLabel;
      action = widget.onPlay;
    }

    if (widget.large) {
      return _Reveal(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: segments.isNotEmpty
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        DailyRing(
                          key: const Key('daily_ring'),
                          segments: segments,
                          size: 132,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surfaceElevated,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: colors.border),
                          ),
                          child: Text(
                            'Daily Goals: ${ringDone(segments)} of ${segments.length} completed',
                            style: styles.labelSmall.copyWith(
                              color: colors.textSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    )
                  : Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: view.accent.withValues(alpha: 0.16),
                      ),
                      child: Icon(view.icon, color: view.accent, size: 52),
                    ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              view.title,
              key: const Key('next_step_title'),
              textAlign: TextAlign.center,
              style: styles.titleLarge.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              view.detail,
              key: const Key('next_step_detail'),
              textAlign: TextAlign.center,
              style: styles.bodyMedium.copyWith(color: colors.textSecondary),
            ),
            if (view.progress != null) ...[
              const SizedBox(height: AppSpacing.md),
              _FillIn(
                value: view.progress!,
                color: view.accent,
                label: view.detail,
              ),
            ],
            if (actionLabel != null) ...[
              const SizedBox(height: AppSpacing.lg),
              _ActionButton(
                key: const Key('next_step_action'),
                label: actionLabel,
                color: view.accent,
                busy: _collecting,
                onTap: action,
              ),
            ],
          ],
        ),
      );
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final badgeText = isCollect
        ? 'REWARD READY'
        : widget.step is AllGoalsDone
        ? 'ALL DONE'
        : 'DAILY QUEST';
    final badgeColor = isCollect
        ? colors.warning
        : widget.step is AllGoalsDone
        ? colors.success
        : colors.primary;
    final detailColor = isDark ? AppColors.coinGold : const Color(0xFFB45309);

    return _Reveal(
      child: Container(
        decoration: BoxDecoration(
          borderRadius: AppDimensions.radiusCard,
          boxShadow: [
            BoxShadow(
              color: badgeColor.withValues(alpha: 0.24),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: AppDimensions.radiusCard,
          border: Border.all(
            color: AppColors.coinGold.withValues(alpha: 0.42),
            width: 1.3,
          ),
        ),
        child: ClipRRect(
          borderRadius: AppDimensions.radiusCard,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 154),
            child: Stack(
              children: [
              Positioned.fill(
                child: Image.asset(
                  'assets/images/daily_quest_bg.webp',
                  fit: BoxFit.cover,
                  alignment: Alignment.centerRight,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      stops: const [0.0, 0.45, 0.72, 1.0],
                      colors: isDark
                          ? [
                              const Color(0xFF0B1026).withValues(alpha: 0.90),
                              const Color(0xFF0B1026).withValues(alpha: 0.68),
                              const Color(0xFF0B1026).withValues(alpha: 0.16),
                              Colors.transparent,
                            ]
                          : [
                              Colors.white.withValues(alpha: 0.97),
                              const Color(0xFFF3F0FF).withValues(alpha: 0.90),
                              const Color(0xFFF3F0FF).withValues(alpha: 0.35),
                              Colors.transparent,
                            ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.lg,
                ),
                child: FractionallySizedBox(
                  widthFactor: 0.72,
                  alignment: Alignment.centerLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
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
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  badgeText,
                                  style: styles.labelSmall.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (widget.heading != null) ...[
                            const SizedBox(width: AppSpacing.xs),
                            Text(
                              widget.heading!,
                              style: styles.labelSmall.copyWith(
                                color: Colors.white.withValues(alpha: 0.8),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: AppSpacing.ms),
                      Row(
                        children: [
                          if (segments.isNotEmpty)
                            Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isDark
                                    ? Colors.black.withValues(alpha: 0.35)
                                    : colors.surface,
                              ),
                              child: DailyRing(
                                key: const Key('daily_ring'),
                                segments: segments,
                                size: 62,
                                center: ringDone(segments) == segments.length
                                    ? Icon(
                                        Icons.check_rounded,
                                        color: isDark
                                            ? colors.warning
                                            : detailColor,
                                        size: 62 * 0.46,
                                      )
                                    : Text(
                                        '${ringDone(segments)}/${segments.length}',
                                        style: styles.labelLarge.copyWith(
                                          color: isDark
                                              ? Colors.white
                                              : const Color(0xFF0F172A),
                                          fontWeight: FontWeight.w900,
                                          fontSize: 62 * 0.26,
                                        ),
                                      ),
                              ),
                            )
                          else
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.coinGold.withValues(alpha: 0.16),
                              ),
                              child: Icon(
                                view.icon,
                                color: AppColors.coinGold,
                                size: 24,
                              ),
                            ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  view.title,
                                  key: const Key('next_step_title'),
                                  style: styles.titleMedium.copyWith(
                                    color: isDark
                                        ? Colors.white
                                        : const Color(0xFF0F172A),
                                    fontWeight: FontWeight.w900,
                                    shadows: isDark
                                        ? const [
                                            Shadow(
                                              color: Colors.black54,
                                              blurRadius: 6,
                                              offset: Offset(0, 1),
                                            ),
                                          ]
                                        : null,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  view.detail,
                                  key: const Key('next_step_detail'),
                                  style: styles.bodySmall.copyWith(
                                    color: detailColor,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (view.progress != null) ...[
                        const SizedBox(height: AppSpacing.sm),
                        _FillIn(
                          value: view.progress!,
                          color: AppColors.coinGold,
                          label: view.detail,
                        ),
                      ],
                      if (actionLabel != null) ...[
                        const SizedBox(height: AppSpacing.ms),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: _ActionButton(
                            key: const Key('next_step_action'),
                            label: actionLabel,
                            color: view.accent,
                            busy: _collecting,
                            compact: true,
                            onTap: action,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

/// What a step looks like: its words, colour, icon and progress.
class _StepView {
  final String title;
  final String detail;
  final IconData icon;
  final Color accent;
  final double? progress;

  const _StepView({
    required this.title,
    required this.detail,
    required this.icon,
    required this.accent,
    this.progress,
  });
}

_StepView _viewOf(NextStep step, AppThemeColors colors) {
  switch (step) {
    case CollectGoal(:final mission, :final readyCount):
      return _StepView(
        title: readyCount > 1
            ? '$readyCount Daily Rewards Ready!'
            : 'Daily Goal Complete!',
        detail: readyCount > 1
            ? 'Completed: ${mission.title} (${mission.rewardLabel})'
            : '${mission.title} · ${mission.rewardLabel}',
        icon: Icons.emoji_events_rounded,
        accent: colors.warning,
      );
    case CollectStreakReward(:final milestone, :final readyCount):
      return _StepView(
        title: readyCount > 1
            ? '$readyCount rewards ready!'
            : '${milestone.days}-day streak reward!',
        detail: 'Your streak earned a bonus',
        icon: Icons.local_fire_department_rounded,
        accent: colors.warning,
      );
    case ContinueGoal(:final mission):
      final remaining = mission.targetCount - mission.progressCount;
      return _StepView(
        title: mission.title,
        // (How many goals are done is shown by the ring.)
        detail:
            '${mission.progressCount} of ${mission.targetCount}'
            ' · ${mission.rewardLabel}',
        icon: remaining <= 1 ? Icons.bolt_rounded : Icons.flag_rounded,
        accent: colors.primary,
        progress: mission.targetCount == 0
            ? 0
            : mission.progressCount / mission.targetCount,
      );
    case AllGoalsDone(:final nextStreakReward, :final daysToNextStreakReward):
      return _StepView(
        title: 'All goals done today!',
        detail: nextStreakReward == null
            ? 'New goals tomorrow. See you then!'
            : '$daysToNextStreakReward more '
                  '${daysToNextStreakReward == 1 ? 'day' : 'days'} for the '
                  '${nextStreakReward.days}-day streak reward '
                  '(${nextStreakReward.rewardLabel})',
        icon: Icons.verified_rounded,
        accent: colors.success,
      );
  }
}

/// Fades in and slides up a little when it first appears.
class _Reveal extends StatelessWidget {
  final Widget child;

  const _Reveal({required this.child});

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduceMotion(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: AppMotion.duration(context, AppMotion.slow),
      curve: AppMotion.easeOut,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 12),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// A progress bar that fills from empty when it first appears, so a goal
/// visibly ticks up as the player arrives on the screen.
class _FillIn extends StatelessWidget {
  final double value;
  final Color color;
  final String label;

  const _FillIn({
    required this.value,
    required this.color,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduceMotion(context)) {
      return AppProgressBar(
        value: value,
        accentColor: color,
        semanticLabel: label,
      );
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value),
      duration: AppMotion.duration(context, AppMotion.celebration),
      curve: Curves.easeOutCubic,
      builder: (context, animated, _) => AppProgressBar(
        value: animated,
        accentColor: color,
        semanticLabel: label,
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final String label;
  final Color color;
  final bool busy;
  final bool compact;
  final VoidCallback? onTap;

  const _ActionButton({
    super.key,
    required this.label,
    required this.color,
    required this.busy,
    this.compact = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return AppPressable(
      onTap: onTap,
      borderRadius: AppDimensions.radiusCircular,
      child: Container(
        alignment: compact ? null : Alignment.center,
        padding: EdgeInsets.symmetric(
          horizontal: compact ? AppSpacing.md : AppSpacing.lg,
          vertical: compact ? AppSpacing.sm : AppSpacing.ms,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              color,
              color == colors.primary ? colors.violet : color,
            ],
          ),
          borderRadius: AppDimensions.radiusCircular,
        ),
        child: busy
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    'Collecting...',
                    style: context.appTextStyles.labelLarge.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              )
            : Text(
                label,
                style: context.appTextStyles.labelLarge.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
      ),
    );
  }
}
