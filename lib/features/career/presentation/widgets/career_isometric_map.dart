import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_theme_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../shared/widgets/app_pressable.dart';
import '../../../profile/presentation/avatar_catalog.dart';
import '../providers/career_providers.dart';

/// Rich scenic Career Mode adventure map featuring layered mountain/sky
/// biome stages, a glowing stepping-stone trail, sleek 3D circular pedestal
/// level buttons, and original SkillVerse world props.
class CareerHexMap extends StatelessWidget {
  final List<CareerStep> steps;
  final String avatarId;
  final ValueChanged<CareerStep> onStepTap;

  const CareerHexMap({
    super.key,
    required this.steps,
    required this.avatarId,
    required this.onStepTap,
  });

  static const double _rowHeight = 132;

  double _xFactorFor(int index) {
    // Balanced S-curve so nodes and callout pills stay comfortably framed.
    return math.sin(index * 1.15) * 0.28;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final styles = context.appTextStyles;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final stageCount = math.max(1, (steps.length / 3).ceil());

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final totalHeight = math.max(steps.length * _rowHeight + 36, 260.0);
        final points = <Offset>[
          for (var i = 0; i < steps.length; i++)
            Offset(
              width * (0.5 + _xFactorFor(i)),
              i * _rowHeight + _rowHeight * 0.56,
            ),
        ];

        return ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: Container(
            height: totalHeight,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: colors.primary.withValues(alpha: isDark ? 0.30 : 0.22),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // 1. Scenic Layered Biome Landscape + Trail
                Positioned.fill(
                  child: CustomPaint(
                    painter: _CareerScenicBackgroundPainter(
                      points: points,
                      steps: steps,
                      isDark: isDark,
                      primaryColor: colors.primary,
                    ),
                  ),
                ),
                // 2. Stage Headers (Every 3 steps)
                for (var s = 0; s < stageCount; s++)
                  Positioned(
                    left: 14,
                    top: s * 3 * _rowHeight + 12,
                    child: _StageBannerChip(
                      stageIndex: s,
                      isDark: isDark,
                      colors: colors,
                      styles: styles,
                    ),
                  ),
                // 3. Original SkillVerse World Props
                for (var i = 0; i < steps.length; i++)
                  _SkillverseSpaceProp(
                    index: i,
                    stepCenter: points[i],
                    maxWidth: width,
                    isDark: isDark,
                    isMilestone: steps[i].isMilestone,
                  ),
                // 4. Sleek 3D Circular Pedestal Level Buttons + Labels
                for (var i = 0; i < steps.length; i++)
                  _CareerPedestalNode(
                    step: steps[i],
                    center: points[i],
                    maxWidth: width,
                    avatarId: avatarId,
                    isDark: isDark,
                    colors: colors,
                    styles: styles,
                    onTap: () => onStepTap(steps[i]),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StageBannerChip extends StatelessWidget {
  final int stageIndex;
  final bool isDark;
  final AppThemeColors colors;
  final AppTextStyles styles;

  const _StageBannerChip({
    required this.stageIndex,
    required this.isDark,
    required this.colors,
    required this.styles,
  });

  static const _stageNames = <String>[
    'FOUNDATION VALLEY',
    'EMERALD HIGHLANDS',
    'SUMMIT CITADEL',
    'COSMIC APEX',
  ];

  @override
  Widget build(BuildContext context) {
    final label = _stageNames[stageIndex % _stageNames.length];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: (isDark ? Colors.black : Colors.white).withValues(alpha: 0.36),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: Colors.white.withValues(alpha: isDark ? 0.18 : 0.55),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.explore_rounded,
            size: 12,
            color: isDark ? AppColors.coinGold : colors.primary,
          ),
          const SizedBox(width: 5),
          Text(
            'STAGE ${stageIndex + 1} · $label',
            style: styles.caption.copyWith(
              color: isDark ? Colors.white.withValues(alpha: 0.90) : colors.textPrimary,
              fontWeight: FontWeight.w900,
              fontSize: 10,
              letterSpacing: 0.7,
            ),
          ),
        ],
      ),
    );
  }
}

class _CareerScenicBackgroundPainter extends CustomPainter {
  final List<Offset> points;
  final List<CareerStep> steps;
  final bool isDark;
  final Color primaryColor;

  const _CareerScenicBackgroundPainter({
    required this.points,
    required this.steps,
    required this.isDark,
    required this.primaryColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Multi-stage scenic sky/terrain gradient
    final skyColors = isDark
        ? const <Color>[
            Color(0xFF0F172A), // Deep Indigo Night
            Color(0xFF132D46), // Ocean Dusk
            Color(0xFF1E1B4B), // Royal Violet
            Color(0xFF2E1065), // Cosmic Summit
          ]
        : const <Color>[
            Color(0xFFDBEAFE), // Crisp Morning Sky
            Color(0xFFD1FAE5), // Meadow Mist
            Color(0xFFEDE9FE), // Lavender Ridge
            Color(0xFFFEF3C7), // Golden Horizon
          ];

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: skyColors,
        ).createShader(Offset.zero & size),
    );

    // 2. Layered scenic mountain / hill ridges per 3-step stage
    final stageCount = math.max(1, (steps.length / 3).ceil());
    final stageHeight = size.height / stageCount;
    for (var s = 0; s < stageCount; s++) {
      final baseY = (s + 1) * stageHeight;
      final ridgeColor = isDark
          ? Colors.white.withValues(alpha: 0.045)
          : primaryColor.withValues(alpha: 0.07);
      final backRidgeColor = isDark
          ? Colors.black.withValues(alpha: 0.22)
          : Colors.white.withValues(alpha: 0.35);

      // Far soft hill wave
      final farHill = Path()
        ..moveTo(0, baseY - stageHeight * 0.45)
        ..quadraticBezierTo(
          size.width * 0.28,
          baseY - stageHeight * 0.68,
          size.width * 0.56,
          baseY - stageHeight * 0.46,
        )
        ..quadraticBezierTo(
          size.width * 0.82,
          baseY - stageHeight * 0.26,
          size.width,
          baseY - stageHeight * 0.50,
        )
        ..lineTo(size.width, baseY)
        ..lineTo(0, baseY)
        ..close();
      canvas.drawPath(farHill, Paint()..color = backRidgeColor);

      // Foreground mountain/ridge silhouette
      final nearHill = Path()
        ..moveTo(0, baseY - stageHeight * 0.18)
        ..quadraticBezierTo(
          size.width * 0.32,
          baseY - stageHeight * 0.36,
          size.width * 0.65,
          baseY - stageHeight * 0.16,
        )
        ..quadraticBezierTo(
          size.width * 0.86,
          baseY - stageHeight * 0.06,
          size.width,
          baseY - stageHeight * 0.24,
        )
        ..lineTo(size.width, baseY)
        ..lineTo(0, baseY)
        ..close();
      canvas.drawPath(nearHill, Paint()..color = ridgeColor);
    }

    // 3. Soft atmospheric spotlights behind milestone nodes
    for (var i = 0; i < points.length; i++) {
      if (!steps[i].isMilestone && steps[i].status != CareerStepStatus.current) {
        continue;
      }
      final p = points[i];
      final glowColor = steps[i].isMilestone
          ? AppColors.coinGold
          : primaryColor;
      canvas.drawCircle(
        p,
        66,
        Paint()
          ..shader = RadialGradient(
            colors: [
              glowColor.withValues(alpha: isDark ? 0.22 : 0.18),
              glowColor.withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromCircle(center: p, radius: 66)),
      );
    }

    // 4. Subtle starlight / floating dust motes
    final speckPaint = Paint()
      ..color = (isDark ? Colors.white : primaryColor).withValues(
        alpha: isDark ? 0.24 : 0.14,
      );
    for (var i = 0; i < 32; i++) {
      final sx = ((i * 83 + 17) % 100) / 100.0 * size.width;
      final sy = ((i * 149 + 29) % 100) / 100.0 * size.height;
      canvas.drawCircle(Offset(sx, sy), (i % 3 == 0) ? 1.8 : 1.1, speckPaint);
    }

    // 5. Smooth layered adventure trail between steps
    for (var i = 0; i < points.length - 1; i++) {
      final p1 = points[i];
      final p2 = points[i + 1];
      final midY = (p1.dy + p2.dy) / 2;
      final path = Path()
        ..moveTo(p1.dx, p1.dy)
        ..cubicTo(p1.dx, midY, p2.dx, midY, p2.dx, p2.dy);

      final isDone = steps[i].status == CareerStepStatus.completed;

      // Soft outer trail bed
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 16
          ..strokeCap = StrokeCap.round
          ..color = (isDark ? Colors.black : Colors.white).withValues(
            alpha: isDark ? 0.28 : 0.55,
          ),
      );

      if (isDone) {
        // Golden completed trail
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 8
            ..strokeCap = StrokeCap.round
            ..color = AppColors.coinGold.withValues(alpha: 0.92),
        );
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..strokeCap = StrokeCap.round
            ..color = Colors.white.withValues(alpha: 0.72),
        );
      } else {
        // Crisp dashed stepping-stone dots
        final dotPaint = Paint()
          ..color = (isDark ? Colors.white : primaryColor).withValues(
            alpha: isDark ? 0.35 : 0.38,
          );
        for (final metric in path.computeMetrics()) {
          for (var d = 0.0; d < metric.length; d += 14.0) {
            final t = metric.getTangentForOffset(d);
            if (t != null) {
              canvas.drawCircle(t.position, 3.0, dotPaint);
            }
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(_CareerScenicBackgroundPainter old) =>
      old.points != points || old.steps != steps || old.isDark != isDark;
}

class _CareerPedestalNode extends StatelessWidget {
  final CareerStep step;
  final Offset center;
  final double maxWidth;
  final String avatarId;
  final bool isDark;
  final AppThemeColors colors;
  final AppTextStyles styles;
  final VoidCallback onTap;

  const _CareerPedestalNode({
    required this.step,
    required this.center,
    required this.maxWidth,
    required this.avatarId,
    required this.isDark,
    required this.colors,
    required this.styles,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isCompleted = step.status == CareerStepStatus.completed;
    final isCurrent = step.status == CareerStepStatus.current;
    final isLocked = step.status == CareerStepStatus.locked;

    final size = isCurrent ? 68.0 : 58.0;
    const depth = 7.0;

    final Color topColor;
    final Color bottomColor;
    final Color lipColor;

    if (isCompleted) {
      topColor = const Color(0xFFFEF08A);
      bottomColor = AppColors.coinGold;
      lipColor = const Color(0xFFB45309);
    } else if (isCurrent) {
      topColor = const Color(0xFF38BDF8);
      bottomColor = colors.primary;
      lipColor = const Color(0xFF3730A3);
    } else {
      topColor = isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9);
      bottomColor = isDark ? const Color(0xFF1E293B) : const Color(0xFFCBD5E1);
      lipColor = isDark ? const Color(0xFF0F172A) : const Color(0xFF94A3B8);
    }

    final labelLeft = center.dx > maxWidth * 0.5;
    const labelW = 148.0;
    final labelX = labelLeft
        ? (center.dx - size / 2 - labelW - 10).clamp(8.0, maxWidth - labelW - 8)
        : (center.dx + size / 2 + 10).clamp(8.0, maxWidth - labelW - 8);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Sleek 3D Circular Pedestal Button
        Positioned(
          left: center.dx - size / 2,
          top: center.dy - size / 2,
          child: AppPressable(
            key: Key('career_step_${step.stepNumber}'),
            onTap: onTap,
            borderRadius: BorderRadius.circular(size / 2),
            child: SizedBox(
              width: size,
              height: size + depth,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // 3D Cylinder Bottom Lip
                  Positioned(
                    left: 0,
                    right: 0,
                    top: depth,
                    height: size,
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: lipColor,
                        boxShadow: [
                          BoxShadow(
                            color: isCurrent
                                ? colors.primary.withValues(alpha: 0.48)
                                : Colors.black.withValues(
                                    alpha: isDark ? 0.42 : 0.16,
                                  ),
                            blurRadius: isCurrent ? 18 : 8,
                            spreadRadius: isCurrent ? 2 : 0,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Glossy Top Face
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: size,
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [topColor, bottomColor],
                        ),
                        border: Border.all(
                          color: Colors.white.withValues(
                            alpha: isLocked ? 0.30 : 0.75,
                          ),
                          width: 2.5,
                        ),
                      ),
                      child: Container(
                        margin: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(
                              alpha: isLocked ? 0.14 : 0.35,
                            ),
                            width: 1.2,
                          ),
                        ),
                        child: Center(
                          child: step.isMilestone && !isCompleted
                              ? Icon(
                                  Icons.emoji_events_rounded,
                                  size: isCurrent ? 28 : 24,
                                  color: isCurrent
                                      ? Colors.white
                                      : (isDark
                                            ? AppColors.coinGold
                                            : const Color(0xFFB45309)),
                                )
                              : Text(
                                  '${step.stepNumber}',
                                  style: styles.titleLarge.copyWith(
                                    color: isCompleted
                                        ? const Color(0xFF451A03)
                                        : isCurrent
                                        ? Colors.white
                                        : (isDark
                                              ? const Color(0xFF94A3B8)
                                              : const Color(0xFF475569)),
                                    fontWeight: FontWeight.w900,
                                    fontSize: isCurrent ? 22 : 19,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ),
                  // Corner Status Badge
                  if (isCompleted || isLocked)
                    Positioned(
                      right: -2,
                      bottom: 2,
                      child: Container(
                        width: 21,
                        height: 21,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isCompleted
                              ? const Color(0xFF10B981)
                              : (isDark
                                    ? const Color(0xFF1E293B)
                                    : Colors.white),
                          border: Border.all(
                            color: isCompleted
                                ? Colors.white
                                : colors.borderStrong,
                            width: 1.8,
                          ),
                        ),
                        child: Icon(
                          isCompleted
                              ? Icons.check_rounded
                              : Icons.lock_rounded,
                          size: 12,
                          color: isCompleted ? Colors.white : colors.textMuted,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        // Curved 3-Star Arc below completed pedestal
        if (isCompleted && step.stars > 0)
          Positioned(
            left: center.dx - 28,
            top: center.dy + size / 2 + depth + 2,
            width: 56,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var s = 1; s <= 3; s++)
                  Transform.translate(
                    offset: Offset(0, s == 2 ? 2.5 : 0.0),
                    child: Icon(
                      Icons.star_rounded,
                      size: s == 2 ? 16 : 13,
                      color: s <= step.stars
                          ? AppColors.coinGold
                          : (isDark ? Colors.white : Colors.black).withValues(
                              alpha: 0.22,
                            ),
                    ),
                  ),
              ],
            ),
          ),
        // Hovering Avatar Pin on Current Step
        if (isCurrent)
          Positioned(
            left: center.dx - 24,
            top: center.dy - size / 2 - 32,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [colors.primary, const Color(0xFF06B6D4)],
                ),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Colors.white, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: colors.primary.withValues(alpha: 0.45),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    AvatarCatalog.iconFor(avatarId),
                    size: 13,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'YOU',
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
        // Floating Step Label Pill
        Positioned(
          left: labelX,
          top: center.dy - 24,
          width: labelW,
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: (isDark ? colors.surfaceElevated : colors.surface)
                    .withValues(alpha: isLocked ? 0.78 : 0.95),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isCurrent
                      ? colors.primary.withValues(alpha: 0.65)
                      : isCompleted
                      ? AppColors.coinGold.withValues(alpha: 0.50)
                      : colors.borderStrong.withValues(alpha: 0.45),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.07),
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
                    maxLines: 1,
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

/// Original SkillVerse space/academy vector props placed on alternating sides:
/// Energy Crystal, Ringed Planet, Knowledge Beacon, and Milestone Shrine.
class _SkillverseSpaceProp extends StatelessWidget {
  final int index;
  final Offset stepCenter;
  final double maxWidth;
  final bool isDark;
  final bool isMilestone;

  const _SkillverseSpaceProp({
    required this.index,
    required this.stepCenter,
    required this.maxWidth,
    required this.isDark,
    required this.isMilestone,
  });

  @override
  Widget build(BuildContext context) {
    if (index.isOdd && !isMilestone) return const SizedBox.shrink();

    final onRight = stepCenter.dx < maxWidth * 0.5;
    final propX = onRight ? maxWidth * 0.82 : maxWidth * 0.14;
    final propY = stepCenter.dy + 16;

    return Positioned(
      left: propX - 22,
      top: propY - 22,
      child: IgnorePointer(
        child: CustomPaint(
          size: const Size(44, 44),
          painter: _SpacePropPainter(
            variant: isMilestone ? 3 : (index ~/ 2) % 3,
            isDark: isDark,
          ),
        ),
      ),
    );
  }
}

class _SpacePropPainter extends CustomPainter {
  final int variant; // 0: Energy Crystal, 1: Ringed Planet, 2: Beacon, 3: Shrine
  final bool isDark;

  const _SpacePropPainter({required this.variant, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    switch (variant) {
      case 0:
        _drawEnergyCrystal(canvas, size);
      case 1:
        _drawRingedPlanet(canvas, size);
      case 2:
        _drawKnowledgeBeacon(canvas, size);
      default:
        _drawMilestoneShrine(canvas, size);
    }
  }

  void _drawEnergyCrystal(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    canvas.drawPath(
      Path()
        ..moveTo(cx, 4)
        ..lineTo(cx - 11, cy + 2)
        ..lineTo(cx, size.height - 5)
        ..close(),
      Paint()..color = const Color(0xFF38BDF8),
    );
    canvas.drawPath(
      Path()
        ..moveTo(cx, 4)
        ..lineTo(cx + 11, cy + 2)
        ..lineTo(cx, size.height - 5)
        ..close(),
      Paint()..color = const Color(0xFF818CF8),
    );
  }

  void _drawRingedPlanet(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    canvas.drawCircle(
      Offset(cx, cy),
      11,
      Paint()..color = const Color(0xFFA78BFA),
    );
    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(-0.35);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 34, height: 10),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = const Color(0xFF38BDF8).withValues(alpha: 0.85),
    );
    canvas.restore();
  }

  void _drawKnowledgeBeacon(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    canvas.drawCircle(
      Offset(cx, cy),
      13,
      Paint()..color = const Color(0xFF34D399).withValues(alpha: 0.25),
    );
    canvas.drawRect(
      Rect.fromCenter(center: Offset(cx, cy), width: 13, height: 13),
      Paint()..color = const Color(0xFF10B981),
    );
  }

  void _drawMilestoneShrine(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    canvas.drawCircle(
      Offset(cx, cy),
      14,
      Paint()..color = AppColors.coinGold.withValues(alpha: 0.28),
    );
    final star = Path()
      ..moveTo(cx, cy - 11)
      ..lineTo(cx + 3.5, cy - 3)
      ..lineTo(cx + 11, cy)
      ..lineTo(cx + 3.5, cy + 3)
      ..lineTo(cx, cy + 11)
      ..lineTo(cx - 3.5, cy + 3)
      ..lineTo(cx - 11, cy)
      ..lineTo(cx - 3.5, cy - 3)
      ..close();
    canvas.drawPath(star, Paint()..color = AppColors.coinGold);
  }

  @override
  bool shouldRepaint(_SpacePropPainter old) =>
      old.variant != variant || old.isDark != isDark;
}
