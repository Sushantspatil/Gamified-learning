import 'dart:math' as math;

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
import '../../../chapters/presentation/providers/chapter_providers.dart';
import '../../../learning_paths/domain/entities/learning_path.dart';
import '../../../learning_paths/presentation/providers/learning_path_providers.dart';
import '../../../profile/presentation/avatar_catalog.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../providers/career_providers.dart';

/// Interactive Step 1 -> Step N Career Journey roadmap.
class CareerScreen extends ConsumerWidget {
  const CareerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subjectsAsync = ref.watch(learningPathsProvider);
    final selectedId =
        ref.watch(selectedCareerSubjectProvider) ??
        ref.watch(selectedLearningPathControllerProvider).valueOrNull;
    final avatarId =
        ref.watch(profileControllerProvider).valueOrNull?.avatarId ?? 'robot';

    return GameScaffold(
      appBar: AppBar(title: const Text('Career Mode')),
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

            final subject = subjects.cast<LearningPath>().firstWhere(
              (s) => s.id == selectedId,
              orElse: () => subjects.first,
            );
            final chaptersAsync = ref.watch(chaptersProvider(subject.id));
            final progress = ref.watch(careerProgressProvider);

            return chaptersAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => _CareerEmptyState(
                message: 'Could not load career steps.',
                onRetry: () => ref.invalidate(chaptersProvider(subject.id)),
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

                final completedCount = steps
                    .where((s) => s.status == CareerStepStatus.completed)
                    .length;
                final earnedStars = steps.fold<int>(
                  0,
                  (sum, s) => sum + s.stars,
                );
                final maxStars = steps.length * 3;

                return ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    96,
                  ),
                  children: [
                    _CareerHeroCard(
                      subjectTitle: subject.title,
                      completed: completedCount,
                      total: steps.length,
                      earnedStars: earnedStars,
                      maxStars: maxStars,
                    ),
                    if (subjects.length > 1) ...[
                      const SizedBox(height: AppSpacing.md),
                      _SubjectSelectorStrip(
                        subjects: subjects,
                        selectedId: subject.id,
                        onSelect: (id) =>
                            ref
                                    .read(selectedCareerSubjectProvider.notifier)
                                    .state =
                                id,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    _WindingStepMap(
                      steps: steps,
                      avatarId: avatarId,
                      onStepTap: (step) => _onStepTap(context, ref, step),
                    ),
                  ],
                );
              },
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
  final String subjectTitle;
  final int completed;
  final int total;
  final int earnedStars;
  final int maxStars;

  const _CareerHeroCard({
    required this.subjectTitle,
    required this.completed,
    required this.total,
    required this.earnedStars,
    required this.maxStars,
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
    final ratio = total == 0 ? 0.0 : (completed / total).clamp(0.0, 1.0);
    final percent = (ratio * 100).round();
    final rank = _rankTitle(ratio);

    return Container(
      padding: AppSpacing.paddingMd,
      decoration: BoxDecoration(
        borderRadius: AppDimensions.radiusCard,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colors.primary.withValues(alpha: 0.22),
            colors.surfaceElevated,
          ],
        ),
        border: Border.all(
          color: colors.primary.withValues(alpha: 0.42),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.military_tech_rounded,
                      size: 14,
                      color: AppColors.coinGold,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      rank.toUpperCase(),
                      style: styles.labelSmall.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Icon(
                Icons.star_rounded,
                size: 15,
                color: AppColors.coinGold,
              ),
              const SizedBox(width: 2),
              Text(
                '$earnedStars/$maxStars',
                style: styles.labelSmall.copyWith(
                  color: AppColors.coinGold,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                '$completed / $total steps ($percent%)',
                style: styles.labelSmall.copyWith(
                  color: colors.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            subjectTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: styles.titleMedium.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppProgressBar(
            value: ratio,
            height: 8,
            accentColor: colors.primary,
            trackColor: colors.border.withValues(alpha: 0.5),
            semanticLabel: 'Career progress',
          ),
        ],
      ),
    );
  }
}

class _SubjectSelectorStrip extends StatelessWidget {
  final List<LearningPath> subjects;
  final String selectedId;
  final ValueChanged<String> onSelect;

  const _SubjectSelectorStrip({
    required this.subjects,
    required this.selectedId,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final styles = context.appTextStyles;

    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: subjects.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (context, index) {
          final subject = subjects[index];
          final active = subject.id == selectedId;
          return AppPressable(
            key: Key('career_subject_${subject.id}'),
            onTap: () => onSelect(subject.id),
            borderRadius: AppDimensions.radiusCircular,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: active ? colors.primary : colors.surfaceElevated,
                borderRadius: AppDimensions.radiusCircular,
                border: Border.all(
                  color: active ? colors.primary : colors.borderStrong,
                ),
              ),
              child: Text(
                subject.title,
                style: styles.labelSmall.copyWith(
                  color: active ? Colors.white : colors.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _WindingStepMap extends StatelessWidget {
  final List<CareerStep> steps;
  final String avatarId;
  final ValueChanged<CareerStep> onStepTap;

  const _WindingStepMap({
    required this.steps,
    required this.avatarId,
    required this.onStepTap,
  });

  static const double _rowHeight = 112;

  double _xFactorFor(int index) {
    // Smooth sine wave across center (-0.42 .. +0.42)
    return math.sin(index * 1.15) * 0.42;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final totalHeight = steps.length * _rowHeight;
        final points = <Offset>[
          for (var i = 0; i < steps.length; i++)
            Offset(
              width * (0.5 + _xFactorFor(i)),
              i * _rowHeight + _rowHeight * 0.45,
            ),
        ];

        return SizedBox(
          height: totalHeight,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _WindingPathPainter(
                    points: points,
                    steps: steps,
                    activeColor: colors.primary,
                    completedColor: AppColors.coinGold,
                    lockedColor: colors.borderStrong,
                  ),
                ),
              ),
              for (var i = 0; i < steps.length; i++)
                _CareerStepNode(
                  step: steps[i],
                  center: points[i],
                  maxWidth: width,
                  avatarId: avatarId,
                  onTap: () => onStepTap(steps[i]),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _WindingPathPainter extends CustomPainter {
  final List<Offset> points;
  final List<CareerStep> steps;
  final Color activeColor;
  final Color completedColor;
  final Color lockedColor;

  const _WindingPathPainter({
    required this.points,
    required this.steps,
    required this.activeColor,
    required this.completedColor,
    required this.lockedColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < points.length - 1; i++) {
      final p1 = points[i];
      final p2 = points[i + 1];
      final midY = (p1.dy + p2.dy) / 2;
      final path = Path()
        ..moveTo(p1.dx, p1.dy)
        ..cubicTo(p1.dx, midY, p2.dx, midY, p2.dx, p2.dy);

      final isDone = steps[i].status == CareerStepStatus.completed;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..color = isDone
            ? completedColor.withValues(alpha: 0.75)
            : lockedColor.withValues(alpha: 0.45);

      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_WindingPathPainter old) =>
      old.points != points || old.steps != steps;
}

class _CareerStepNode extends StatelessWidget {
  final CareerStep step;
  final Offset center;
  final double maxWidth;
  final String avatarId;
  final VoidCallback onTap;

  const _CareerStepNode({
    required this.step,
    required this.center,
    required this.maxWidth,
    required this.avatarId,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final styles = context.appTextStyles;
    final isCompleted = step.status == CareerStepStatus.completed;
    final isCurrent = step.status == CareerStepStatus.current;
    final isLocked = step.status == CareerStepStatus.locked;

    final nodeSize = isCurrent ? 64.0 : 56.0;
    final bgColor = isCompleted
        ? AppColors.coinGold
        : isCurrent
        ? colors.primary
        : colors.surfaceElevated;
    final borderColor = isCompleted
        ? const Color(0xFFF59E0B)
        : isCurrent
        ? colors.primary
        : colors.borderStrong;

    final labelLeft = center.dx > maxWidth * 0.52;
    const labelWidth = 136.0;
    final labelX = labelLeft
        ? (center.dx - nodeSize / 2 - labelWidth - 10).clamp(
            0.0,
            maxWidth - labelWidth,
          )
        : (center.dx + nodeSize / 2 + 10).clamp(0.0, maxWidth - labelWidth);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: center.dx - nodeSize / 2,
          top: center.dy - nodeSize / 2,
          child: AppPressable(
            key: Key('career_step_${step.stepNumber}'),
            onTap: onTap,
            borderRadius: BorderRadius.circular(nodeSize / 2),
            child: Container(
              width: nodeSize,
              height: nodeSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: bgColor,
                border: Border.all(color: borderColor, width: 3),
                boxShadow: isCurrent
                    ? [
                        BoxShadow(
                          color: colors.primary.withValues(alpha: 0.45),
                          blurRadius: 16,
                          spreadRadius: 2,
                        ),
                      ]
                    : null,
              ),
              child: Icon(
                isCompleted
                    ? Icons.check_rounded
                    : step.isMilestone
                    ? Icons.emoji_events_rounded
                    : isLocked
                    ? Icons.lock_rounded
                    : Icons.play_arrow_rounded,
                color: isCompleted
                    ? Colors.black
                    : isCurrent
                    ? Colors.white
                    : colors.textMuted,
                size: isCurrent ? 30 : 24,
              ),
            ),
          ),
        ),
        if (isCompleted && step.stars > 0)
          Positioned(
            left: center.dx - 24,
            top: center.dy + nodeSize / 2 + 2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: colors.surfaceElevated,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: AppColors.coinGold.withValues(alpha: 0.6),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var s = 1; s <= 3; s++)
                    Icon(
                      Icons.star_rounded,
                      size: 12,
                      color: s <= step.stars
                          ? AppColors.coinGold
                          : colors.borderStrong,
                    ),
                ],
              ),
            ),
          ),
        if (isCurrent)
          Positioned(
            left: center.dx - 24,
            top: center.dy - nodeSize / 2 - 24,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: colors.primary,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    AvatarCatalog.iconFor(avatarId),
                    size: 12,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    'PLAY',
                    style: styles.caption.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ),
        Positioned(
          left: labelX,
          top: center.dy - 22,
          width: labelWidth,
          child: GestureDetector(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: labelLeft
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                Text(
                  'Step ${step.stepNumber}',
                  style: styles.caption.copyWith(
                    color: isCurrent
                        ? colors.primary
                        : isCompleted
                        ? AppColors.coinGold
                        : colors.textSecondary,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  step.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: labelLeft ? TextAlign.end : TextAlign.start,
                  style: styles.labelSmall.copyWith(
                    color: isLocked ? colors.textMuted : colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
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
