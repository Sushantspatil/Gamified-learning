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
import '../../../../shared/widgets/theme_mode_menu.dart';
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

            final subject = subjects.cast<LearningPath>().firstWhere(
              (s) => s.id == selectedId,
              orElse: () => subjects.first,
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
                  total: previewSteps.length,
                  earnedStars: earnedStars,
                  maxStars: maxStars,
                  nextMilestoneStep: nextMilestone?.stepNumber,
                ),
                if (subjects.length > 1) ...[
                  const SizedBox(height: AppSpacing.md),
                  _SubjectSelectorStrip(
                    subjects: subjects,
                    selectedId: subject.id,
                    onSelect: (id) =>
                        ref.read(selectedCareerSubjectProvider.notifier).state =
                            id,
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                chaptersAsync.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: CircularProgressIndicator()),
                  ),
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
                    return _WindingStepMap(
                      steps: steps,
                      avatarId: avatarId,
                      onStepTap: (step) => _onStepTap(context, ref, step),
                    );
                  },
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
  final String subjectTitle;
  final int completed;
  final int total;
  final int earnedStars;
  final int maxStars;
  final int? nextMilestoneStep;

  const _CareerHeroCard({
    required this.subjectTitle,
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
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    subjectTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: styles.titleLarge.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    total == 0
                        ? 'Loading chapters...'
                        : '$completed / $total steps mastered ($percent%)',
                    style: styles.bodySmall.copyWith(
                      color: colors.textSecondary,
                      fontWeight: FontWeight.w700,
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

class _SubjectSelectorStrip extends StatefulWidget {
  final List<LearningPath> subjects;
  final String selectedId;
  final ValueChanged<String> onSelect;

  const _SubjectSelectorStrip({
    required this.subjects,
    required this.selectedId,
    required this.onSelect,
  });

  @override
  State<_SubjectSelectorStrip> createState() => _SubjectSelectorStripState();
}

class _SubjectSelectorStripState extends State<_SubjectSelectorStrip> {
  final ScrollController _scrollController = ScrollController();
  final Map<String, GlobalKey> _itemKeys = <String, GlobalKey>{};

  GlobalKey _keyFor(String id) =>
      _itemKeys.putIfAbsent(id, () => GlobalKey());

  @override
  void didUpdateWidget(covariant _SubjectSelectorStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedId != widget.selectedId) {
      _scrollSelectedIntoView();
    }
  }

  void _scrollSelectedIntoView() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _itemKeys[widget.selectedId]?.currentContext;
      if (ctx != null && mounted) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          alignment: 0.35,
        );
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final styles = context.appTextStyles;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SizedBox(
      height: 44,
      child: ListView.separated(
        key: const PageStorageKey<String>('career_subject_strip'),
        controller: _scrollController,
        scrollDirection: Axis.horizontal,
        itemCount: widget.subjects.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, index) {
          final subject = widget.subjects[index];
          final active = subject.id == widget.selectedId;
          return Container(
            key: _keyFor(subject.id),
            child: AppPressable(
              key: Key('career_subject_${subject.id}'),
              onTap: () => widget.onSelect(subject.id),
              borderRadius: AppDimensions.radiusCircular,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  gradient: active
                      ? LinearGradient(
                          colors: [
                            colors.primary,
                            colors.primary.withValues(alpha: 0.82),
                          ],
                        )
                      : null,
                  color: active
                      ? null
                      : isDark
                      ? colors.surfaceElevated
                      : colors.surface,
                  borderRadius: AppDimensions.radiusCircular,
                  border: Border.all(
                    color: active ? colors.primary : colors.borderStrong,
                    width: active ? 1.5 : 1.0,
                  ),
                  boxShadow: active
                      ? [
                          BoxShadow(
                            color: colors.primary.withValues(alpha: 0.32),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.auto_stories_rounded,
                      size: 15,
                      color: active ? Colors.white : colors.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      subject.title,
                      style: styles.labelSmall.copyWith(
                        color: active ? Colors.white : colors.textPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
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

  static const double _rowHeight = 128;

  double _xFactorFor(int index) {
    // Smooth sine wave across center (-0.34 .. +0.34)
    return math.sin(index * 1.1) * 0.34;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final styles = context.appTextStyles;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final zoneCount = (steps.length / 3).ceil();

    const zoneColors = <Color>[
      Color(0xFF6366F1), // Indigo
      Color(0xFF06B6D4), // Cyan
      Color(0xFFF59E0B), // Gold
      Color(0xFFEC4899), // Rose
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final totalHeight = steps.length * _rowHeight;
        final points = <Offset>[
          for (var i = 0; i < steps.length; i++)
            Offset(
              width * (0.5 + _xFactorFor(i)),
              i * _rowHeight + _rowHeight * 0.5,
            ),
        ];

        return SizedBox(
          height: totalHeight,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Themed Candy Crush-style Zone Islands (every 3 steps)
              for (var z = 0; z < zoneCount; z++)
                Positioned(
                  left: 0,
                  right: 0,
                  top: z * 3 * _rowHeight + 6,
                  height:
                      (math.min((z + 1) * 3, steps.length) - z * 3) *
                          _rowHeight -
                      12,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          zoneColors[z % zoneColors.length].withValues(
                            alpha: isDark ? 0.12 : 0.08,
                          ),
                          zoneColors[z % zoneColors.length].withValues(
                            alpha: isDark ? 0.03 : 0.02,
                          ),
                        ],
                      ),
                      border: Border.all(
                        color: zoneColors[z % zoneColors.length].withValues(
                          alpha: isDark ? 0.22 : 0.16,
                        ),
                      ),
                    ),
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 12, top: 8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: zoneColors[z % zoneColors.length].withValues(
                              alpha: isDark ? 0.24 : 0.14,
                            ),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'ZONE ${z + 1}',
                            style: styles.caption.copyWith(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.85)
                                  : zoneColors[z % zoneColors.length],
                              fontWeight: FontWeight.w900,
                              fontSize: 10,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              // Layered Winding Road
              Positioned.fill(
                child: CustomPaint(
                  painter: _WindingPathPainter(
                    points: points,
                    steps: steps,
                    roadBedColor: isDark
                        ? colors.surfaceElevated
                        : colors.border.withValues(alpha: 0.45),
                    completedColor: AppColors.coinGold,
                    lockedColor: colors.borderStrong,
                  ),
                ),
              ),
              // 3D Tactile Level Medallions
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
  final Color roadBedColor;
  final Color completedColor;
  final Color lockedColor;

  const _WindingPathPainter({
    required this.points,
    required this.steps,
    required this.roadBedColor,
    required this.completedColor,
    required this.lockedColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bedPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round
      ..color = roadBedColor;

    for (var i = 0; i < points.length - 1; i++) {
      final p1 = points[i];
      final p2 = points[i + 1];
      final midY = (p1.dy + p2.dy) / 2;
      final path = Path()
        ..moveTo(p1.dx, p1.dy)
        ..cubicTo(p1.dx, midY, p2.dx, midY, p2.dx, p2.dy);

      // Outer road bed
      canvas.drawPath(path, bedPaint);

      final isDone = steps[i].status == CareerStepStatus.completed;
      if (isDone) {
        final glowPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..strokeCap = StrokeCap.round
          ..color = completedColor.withValues(alpha: 0.9);
        final highlightPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: 0.55);
        canvas.drawPath(path, glowPaint);
        canvas.drawPath(path, highlightPaint);
      } else {
        // Dashed stepping-stone track for upcoming segments
        final dashPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.5
          ..strokeCap = StrokeCap.round
          ..color = lockedColor.withValues(alpha: 0.55);
        for (final metric in path.computeMetrics()) {
          var distance = 0.0;
          const dashLength = 7.0;
          const gapLength = 8.0;
          while (distance < metric.length) {
            final next = math.min(distance + dashLength, metric.length);
            canvas.drawPath(metric.extractPath(distance, next), dashPaint);
            distance += dashLength + gapLength;
          }
        }
      }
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isCompleted = step.status == CareerStepStatus.completed;
    final isCurrent = step.status == CareerStepStatus.current;
    final isLocked = step.status == CareerStepStatus.locked;

    final nodeSize = isCurrent ? 68.0 : 58.0;
    final topColor = isCompleted
        ? const Color(0xFFFDE047)
        : isCurrent
        ? colors.primary
        : isDark
        ? const Color(0xFF2B3252)
        : const Color(0xFFE2E8F0);
    final baseColor = isCompleted
        ? AppColors.coinGold
        : isCurrent
        ? colors.primary.withValues(alpha: 0.85)
        : isDark
        ? colors.surfaceElevated
        : const Color(0xFFCBD5E1);
    final lipColor = isCompleted
        ? const Color(0xFFB45309)
        : isCurrent
        ? const Color(0xFF3730A3)
        : isDark
        ? const Color(0xFF15192D)
        : const Color(0xFF94A3B8);

    final labelLeft = center.dx > maxWidth * 0.52;
    const labelWidth = 148.0;
    final labelX = labelLeft
        ? (center.dx - nodeSize / 2 - labelWidth - 12).clamp(
            8.0,
            maxWidth - labelWidth - 8,
          )
        : (center.dx + nodeSize / 2 + 12).clamp(
            8.0,
            maxWidth - labelWidth - 8,
          );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // 3D Medallion Button
        Positioned(
          left: center.dx - nodeSize / 2,
          top: center.dy - nodeSize / 2,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0.92, end: 1.0),
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutBack,
            builder: (context, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: AppPressable(
              key: Key('career_step_${step.stepNumber}'),
              onTap: onTap,
              borderRadius: BorderRadius.circular(nodeSize / 2),
              child: SizedBox(
                width: nodeSize,
                height: nodeSize + 5,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // 3D Bottom Lip
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 5,
                      height: nodeSize,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: lipColor,
                          boxShadow: [
                            BoxShadow(
                              color: isCurrent
                                  ? colors.primary.withValues(alpha: 0.45)
                                  : Colors.black.withValues(
                                      alpha: isDark ? 0.4 : 0.16,
                                    ),
                              blurRadius: isCurrent ? 18 : 8,
                              spreadRadius: isCurrent ? 2 : 0,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                      ),
                    ),
                    // Top Glossy Medallion Face
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      height: nodeSize,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [topColor, baseColor],
                          ),
                          border: Border.all(
                            color: Colors.white.withValues(
                              alpha: isLocked ? 0.2 : 0.65,
                            ),
                            width: 2.5,
                          ),
                        ),
                        child: Center(
                          child: step.isMilestone && !isCompleted
                              ? Icon(
                                  Icons.emoji_events_rounded,
                                  color: isCurrent
                                      ? Colors.white
                                      : colors.textMuted,
                                  size: isCurrent ? 30 : 25,
                                )
                              : Text(
                                  '${step.stepNumber}',
                                  style: styles.titleLarge.copyWith(
                                    color: isCompleted
                                        ? const Color(0xFF451A03)
                                        : isCurrent
                                        ? Colors.white
                                        : colors.textMuted,
                                    fontWeight: FontWeight.w900,
                                    fontSize: isCurrent ? 24 : 20,
                                  ),
                                ),
                        ),
                      ),
                    ),
                    // Corner Status Badge (Check / Lock / Milestone Prize)
                    if (isCompleted || isLocked)
                      Positioned(
                        right: -2,
                        bottom: 2,
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isCompleted
                                ? const Color(0xFF10B981)
                                : colors.surfaceElevated,
                            border: Border.all(
                              color: isCompleted
                                  ? Colors.white
                                  : colors.borderStrong,
                              width: 2,
                            ),
                          ),
                          child: Icon(
                            isCompleted
                                ? Icons.check_rounded
                                : Icons.lock_rounded,
                            size: 12,
                            color: isCompleted
                                ? Colors.white
                                : colors.textMuted,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        // Curved 3-Star Mastery Arc on Completed Steps
        if (isCompleted && step.stars > 0)
          Positioned(
            left: center.dx - 28,
            top: center.dy + nodeSize / 2 + 4,
            width: 56,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var s = 1; s <= 3; s++)
                  Transform.translate(
                    offset: Offset(0, s == 2 ? 3.0 : 0.0),
                    child: Icon(
                      Icons.star_rounded,
                      size: s == 2 ? 17 : 14,
                      color: s <= step.stars
                          ? AppColors.coinGold
                          : colors.borderStrong.withValues(alpha: 0.6),
                    ),
                  ),
              ],
            ),
          ),
        // Floating Player Avatar Pin on Current Step
        if (isCurrent)
          Positioned(
            left: center.dx - 28,
            top: center.dy - nodeSize / 2 - 28,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [colors.primary, const Color(0xFF4F46E5)],
                ),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Colors.white, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: colors.primary.withValues(alpha: 0.45),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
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
        // Floating Callout Pill for Step Number & Chapter Title
        Positioned(
          left: labelX,
          top: center.dy - 26,
          width: labelWidth,
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: (isDark ? colors.surfaceElevated : colors.surface)
                    .withValues(alpha: isLocked ? 0.72 : 0.94),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isCurrent
                      ? colors.primary.withValues(alpha: 0.6)
                      : isCompleted
                      ? AppColors.coinGold.withValues(alpha: 0.45)
                      : colors.borderStrong.withValues(alpha: 0.5),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.06),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: labelLeft
                    ? CrossAxisAlignment.end
                    : CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Step ${step.stepNumber}',
                        style: styles.caption.copyWith(
                          color: isCurrent
                              ? colors.primary
                              : isCompleted
                              ? (isDark
                                    ? AppColors.coinGold
                                    : const Color(0xFFB45309))
                              : colors.textSecondary,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      if (step.isMilestone) ...[
                        const SizedBox(width: 4),
                        Icon(
                          Icons.card_giftcard_rounded,
                          size: 12,
                          color: AppColors.coinGold,
                        ),
                      ],
                    ],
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
