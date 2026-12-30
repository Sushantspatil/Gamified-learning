import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_theme_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_pressable.dart';
import '../../../../shared/widgets/app_progress_bar.dart';
import '../../../../shared/widgets/game_scaffold.dart';
import '../../../../shared/widgets/theme_mode_menu.dart';
import '../../../chapters/presentation/providers/chapter_providers.dart';
import '../../../learning_paths/domain/entities/learning_path.dart';
import '../../../learning_paths/presentation/providers/learning_path_providers.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../providers/career_providers.dart';
import '../widgets/career_isometric_map.dart';

/// Interactive Step 1 -> Step N Career Journey roadmap.
class CareerScreen extends ConsumerWidget {
  const CareerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subjectsAsync = ref.watch(learningPathsProvider);
    final avatarId =
        ref.watch(profileControllerProvider).valueOrNull?.avatarId ?? 'robot';

    return GameScaffold(
      appBar: AppBar(
        title: const Text('Career Mode'),
        actions: const [ThemeModeMenu(), SizedBox(width: AppSpacing.sm)],
      ),
      body: SafeArea(
        child: subjectsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => _CareerEmptyState(
            message: 'Could not load your career journey.',
            onRetry: () => ref.invalidate(learningPathsProvider),
          ),
          data: (subjects) {
            if (subjects.isEmpty) {
              return const _CareerEmptyState(
                message: 'No career steps available yet.',
              );
            }

            final subjectsList = subjects.cast<LearningPath>();
            final activePathId =
                ref.watch(selectedLearningPathControllerProvider).valueOrNull;
            final subject = subjectsList.firstWhere(
              (s) => s.id == activePathId,
              orElse: () => subjectsList.first,
            );
            final chaptersAsync = ref.watch(chaptersProvider(subject.id));
            final progress = ref.watch(careerProgressProvider);
            final loadedChapters = chaptersAsync.valueOrNull;
            final previewSteps = loadedChapters == null
                ? const <CareerStep>[]
                : buildCareerSteps(
                    subject: subject,
                    chapters: loadedChapters,
                    progress: progress,
                  );
            final completedCount = previewSteps
                .where((s) => s.status == CareerStepStatus.completed)
                .length;
            final earnedStars = previewSteps.fold<int>(
              0,
              (sum, s) => sum + s.stars,
            );
            final maxStars = previewSteps.length * 3;
            CareerStep? nextMilestone;
            for (final s in previewSteps) {
              if (s.isMilestone && s.status != CareerStepStatus.completed) {
                nextMilestone = s;
                break;
              }
            }

            CareerStep? currentStep;
            for (final s in previewSteps) {
              if (s.status == CareerStepStatus.current) {
                currentStep = s;
                break;
              }
            }
            currentStep ??= previewSteps.isNotEmpty ? previewSteps.last : null;

            return Stack(
              children: [
                ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    124,
                  ),
                  children: [
                    _CareerHeroCard(
                      completed: completedCount,
                      total: previewSteps.length,
                      earnedStars: earnedStars,
                      maxStars: maxStars,
                      nextMilestoneStep: nextMilestone?.stepNumber,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    chaptersAsync.when(
                      loading: () => const Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                      error: (error, _) => _CareerEmptyState(
                        message: 'Could not load career steps.',
                        onRetry: () =>
                            ref.invalidate(chaptersProvider(subject.id)),
                      ),
                      data: (chapters) {
                        final steps = buildCareerSteps(
                          subject: subject,
                          chapters: chapters,
                          progress: progress,
                        );
                        if (steps.isEmpty) {
                          return const _CareerEmptyState(
                            message: 'No career steps available yet.',
                          );
                        }
                        return CareerHexMap(
                          steps: steps,
                          avatarId: avatarId,
                          onStepTap: (step) => _onStepTap(context, ref, step),
                        );
                      },
                    ),
                  ],
                ),
                if (currentStep != null)
                  Positioned(
                    left: AppSpacing.md,
                    right: AppSpacing.md,
                    bottom: AppSpacing.sm,
                    child: _StickyPlayBar(
                      step: currentStep,
                      onPlay: () {
                        ref.read(activeCareerStepProvider.notifier).state =
                            currentStep;
                        context.push(
                          RouteNames.playSetupPath(
                            subjectId: currentStep!.subjectId,
                            chapterId: currentStep.chapterId,
                          ),
                        );
                      },
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _onStepTap(BuildContext context, WidgetRef ref, CareerStep step) {
    if (step.status == CareerStepStatus.locked) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Complete Step ${step.stepNumber - 1} to unlock Step ${step.stepNumber}!',
            ),
          ),
        );
      return;
    }

    final milestoneClaimed = ref
        .read(careerProgressProvider)
        .isMilestoneClaimed(step.id);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.themeColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => _CareerStepSheet(
        step: step,
        milestoneClaimed: milestoneClaimed,
        onPlay: () {
          ref.read(activeCareerStepProvider.notifier).state = step;
          Navigator.of(sheetContext).pop();
          context.push(
            RouteNames.playSetupPath(
              subjectId: step.subjectId,
              chapterId: step.chapterId,
            ),
          );
        },
        onComplete: step.status == CareerStepStatus.completed
            ? null
            : () async {
                Navigator.of(sheetContext).pop();
                await ref
                    .read(careerProgressProvider.notifier)
                    .markCompleted(step.id);
              },
      ),
    );
  }
}

class _CareerHeroCard extends StatelessWidget {
  final int completed;
  final int total;
  final int earnedStars;
  final int maxStars;
  final int? nextMilestoneStep;

  const _CareerHeroCard({
    required this.completed,
    required this.total,
    required this.earnedStars,
    required this.maxStars,
    this.nextMilestoneStep,
  });

  String _rankTitle(double ratio) {
    if (ratio >= 1.0) return 'Legend';
    if (ratio >= 0.65) return 'Master';
    if (ratio >= 0.30) return 'Scholar';
    return 'Explorer';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final styles = context.appTextStyles;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ratio = total == 0 ? 0.0 : (completed / total).clamp(0.0, 1.0);
    final percent = (ratio * 100).round();
    final rank = _rankTitle(ratio);

    return ClipRRect(
      borderRadius: AppDimensions.radiusCard,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: AppDimensions.radiusCard,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? [
                    colors.primary.withValues(alpha: 0.34),
                    const Color(0xFF1A1F3C),
                    colors.surfaceElevated,
                  ]
                : [
                    colors.primary.withValues(alpha: 0.18),
                    const Color(0xFFEEF2FF),
                    colors.surface,
                  ],
          ),
          border: Border.all(
            color: colors.primary.withValues(alpha: isDark ? 0.52 : 0.35),
            width: 1.4,
          ),
          boxShadow: [
            BoxShadow(
              color: colors.primary.withValues(alpha: isDark ? 0.22 : 0.10),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -28,
              top: -28,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      colors.primary.withValues(alpha: 0.26),
                      colors.primary.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: AppSpacing.paddingMd,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: colors.primary.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: colors.primary.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.military_tech_rounded,
                              size: 15,
                              color: AppColors.coinGold,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              rank.toUpperCase(),
                              style: styles.labelSmall.copyWith(
                                color: colors.primary,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.coinGold.withValues(
                            alpha: isDark ? 0.16 : 0.14,
                          ),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AppColors.coinGold.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.star_rounded,
                              size: 15,
                              color: AppColors.coinGold,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              '$earnedStars/$maxStars',
                              style: styles.labelSmall.copyWith(
                                color: isDark
                                    ? AppColors.coinGold
                                    : const Color(0xFFB45309),
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    total == 0
                        ? 'Loading journey...'
                        : '$completed / $total steps mastered ($percent%)',
                    style: styles.titleMedium.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppProgressBar(
                    value: ratio,
                    height: 10,
                    accentColor: colors.primary,
                    trackColor: colors.border.withValues(alpha: 0.5),
                    semanticLabel: 'Career progress',
                  ),
                  if (nextMilestoneStep != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Icon(
                          Icons.emoji_events_rounded,
                          size: 14,
                          color: AppColors.coinGold,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Next milestone: Step $nextMilestoneStep (+50 Coins, +10 Gems)',
                          style: styles.caption.copyWith(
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
          ],
        ),
      ),
    );
  }
}

class _StickyPlayBar extends StatelessWidget {
  final CareerStep step;
  final VoidCallback onPlay;

  const _StickyPlayBar({required this.step, required this.onPlay});

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final styles = context.appTextStyles;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: (isDark ? const Color(0xFF14182D) : colors.surface).withValues(
          alpha: 0.96,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.primary.withValues(alpha: 0.4)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.14),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: colors.primary.withValues(alpha: 0.4)),
            ),
            child: Center(
              child: Text(
                '${step.stepNumber}',
                style: styles.titleMedium.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: AppPressable(
              key: const Key('career_bottom_play'),
              onTap: onPlay,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                height: 44,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [colors.primary, const Color(0xFF4F46E5)],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: colors.primary.withValues(alpha: 0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'PLAY',
                      style: styles.titleMedium.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CareerStepSheet extends StatelessWidget {
  final CareerStep step;
  final bool milestoneClaimed;
  final VoidCallback onPlay;
  final VoidCallback? onComplete;

  const _CareerStepSheet({
    required this.step,
    required this.milestoneClaimed,
    required this.onPlay,
    this.onComplete,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final styles = context.appTextStyles;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'STEP ${step.stepNumber} · ${step.subjectName}',
                    style: styles.labelSmall.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                if (step.stars > 0)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var s = 1; s <= 3; s++)
                        Icon(
                          Icons.star_rounded,
                          size: 18,
                          color: s <= step.stars
                              ? AppColors.coinGold
                              : colors.borderStrong,
                        ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              step.title,
              style: styles.titleLarge.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${step.topicCount} topics ready to play · Score 60%+ to pass',
              style: styles.bodyMedium.copyWith(color: colors.textSecondary),
            ),
            if (step.isMilestone) ...[
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.coinGold.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.coinGold.withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.emoji_events_rounded,
                      size: 18,
                      color: AppColors.coinGold,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        milestoneClaimed
                            ? 'Milestone bonus claimed (+${step.milestoneCoins} Coins, +${step.milestoneGems} Gems)'
                            : 'Milestone bonus: +${step.milestoneCoins} Coins & +${step.milestoneGems} Gems',
                        style: styles.labelSmall.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              key: const Key('career_step_play'),
              label: 'Play Step Quiz',
              onPressed: onPlay,
            ),
            if (onComplete != null) ...[
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                key: const Key('career_step_complete'),
                label: 'Mark Step Complete',
                variant: AppButtonVariant.secondary,
                onPressed: onComplete,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CareerEmptyState extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const _CareerEmptyState({required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: AppSpacing.paddingLg,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            if (onRetry != null) ...[
              const SizedBox(height: AppSpacing.md),
              AppButton(label: 'Retry', onPressed: onRetry),
            ],
          ],
        ),
      ),
    );
  }
}
