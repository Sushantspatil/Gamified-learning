import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_theme_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../shared/widgets/app_pressable.dart';
import '../providers/career_providers.dart';

/// Clean, readable Career Mode roadmap with 3D circular step pedestals,
/// glowing completed trail, 1-3 star arcs, and a clear current-step marker.
class CareerHexMap extends StatelessWidget {
  final List<CareerStep> steps;
  final String avatarId;
  final double topPadding;
  final double bottomPadding;
  final ValueChanged<CareerStep> onStepTap;

  const CareerHexMap({
    super.key,
    required this.steps,
    required this.avatarId,
    this.topPadding = 24,
    this.bottomPadding = 124,
    required this.onStepTap,
  });

  static const double _rowHeight = 122;

  double _xFactorFor(int index) {
    // Balanced S-curve so nodes and callout pills stay comfortably framed.
    return math.sin(index * 1.15) * 0.26;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final styles = context.appTextStyles;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenHeight = MediaQuery.sizeOf(context).height;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final totalHeight = math.max(
          topPadding + steps.length * _rowHeight + bottomPadding,
          screenHeight,
        );
        final points = <Offset>[
          for (var i = 0; i < steps.length; i++)
            Offset(
              width * (0.5 + _xFactorFor(i)),
              topPadding + i * _rowHeight + _rowHeight * 0.52,
            ),
        ];

        return SizedBox(
          height: totalHeight,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: _ScrollingCareerBackdrop(
                  width: width,
                  totalHeight: totalHeight,
                  isDark: isDark,
                  fallbackColor: colors.surface,
                ),
              ),
              Positioned.fill(
                child: CustomPaint(
                  painter: _CareerRoadPainter(
                    points: points,
                    steps: steps,
                    isDark: isDark,
                    primaryColor: colors.primary,
                  ),
                ),
              ),
              for (var i = 0; i < steps.length; i++)
                _CareerPedestalNode(
                  step: steps[i],
                  center: points[i],
                  maxWidth: width,
                  isDark: isDark,
                  colors: colors,
                  styles: styles,
                  onTap: () => onStepTap(steps[i]),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _ScrollingCareerBackdrop extends StatelessWidget {
  final double width;
  final double totalHeight;
  final bool isDark;
  final Color fallbackColor;

  const _ScrollingCareerBackdrop({
    required this.width,
    required this.totalHeight,
    required this.isDark,
    required this.fallbackColor,
  });

  @override
  Widget build(BuildContext context) {
    // Tile vertically with mirrored alternating segments so scrolling feels
    // continuous and grounded behind the steps with no hard seam.
    final tileHeight = math.max(width * 1.75, 640.0);
    final tileCount = (totalHeight / tileHeight).ceil().clamp(1, 12);

    final mistColor = isDark
        ? const Color(0xFF0E1530)
        : const Color(0xFFD0E2F8);

    return ClipRect(
      child: OverflowBox(
        alignment: Alignment.topCenter,
        minHeight: totalHeight,
        maxHeight: tileCount * tileHeight,
        child: Stack(
          children: [
            ColorFiltered(
              colorFilter: ColorFilter.mode(
                isDark
                    ? const Color(0xFF0B1026).withValues(alpha: 0.62)
                    : Colors.white.withValues(alpha: 0.14),
                BlendMode.srcATop,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < tileCount; i++)
                    Image.asset(
                      'assets/images/career_bg.png',
                      width: width,
                      height: tileHeight,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => SizedBox(
                        width: width,
                        height: tileHeight,
                        child: ColoredBox(color: fallbackColor),
                      ),
                    ),
                ],
              ),
            ),
            // Soft mist + layered fluffy cumulus clouds across each tile seam.
            for (var i = 1; i < tileCount; i++) ...[
              Positioned(
                left: 0,
                right: 0,
                top: i * tileHeight - 55,
                height: 110,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        mistColor.withValues(alpha: 0.0),
                        mistColor.withValues(alpha: 0.55),
                        mistColor.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: -width * 0.14,
                top: i * tileHeight - 85,
                width: width * 0.72,
                child: _CloudLayerImage(isDark: isDark),
              ),
              Positioned(
                right: -width * 0.12,
                top: i * tileHeight - 75,
                width: width * 0.70,
                child: Transform.flip(
                  flipX: true,
                  child: _CloudLayerImage(isDark: isDark),
                ),
              ),
              Positioned(
                left: width * 0.12,
                top: i * tileHeight - 62,
                width: width * 0.78,
                child: _CloudLayerImage(isDark: isDark),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CloudLayerImage extends StatelessWidget {
  final bool isDark;

  const _CloudLayerImage({required this.isDark});

  @override
  Widget build(BuildContext context) {
    final img = Image.asset(
      'assets/images/career_cloud.png',
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );

    if (!isDark) {
      return Opacity(opacity: 0.92, child: img);
    }

    return ColorFiltered(
      colorFilter: ColorFilter.mode(
        const Color(0xFF1A254B).withValues(alpha: 0.70),
        BlendMode.srcATop,
      ),
      child: Opacity(opacity: 0.88, child: img),
    );
  }
}

class _CareerRoadPainter extends CustomPainter {
  final List<Offset> points;
  final List<CareerStep> steps;
  final bool isDark;
  final Color primaryColor;

  const _CareerRoadPainter({
    required this.points,
    required this.steps,
    required this.isDark,
    required this.primaryColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Soft spotlight behind current step
    for (var i = 0; i < points.length; i++) {
      if (steps[i].status != CareerStepStatus.current) continue;
      final p = points[i];
      canvas.drawCircle(
        p,
        64,
        Paint()
          ..shader = RadialGradient(
            colors: [
              primaryColor.withValues(alpha: isDark ? 0.22 : 0.14),
              primaryColor.withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromCircle(center: p, radius: 64)),
      );
    }

    // Trail connecting steps
    for (var i = 0; i < points.length - 1; i++) {
      final p1 = points[i];
      final p2 = points[i + 1];
      final midY = (p1.dy + p2.dy) / 2;
      final path = Path()
        ..moveTo(p1.dx, p1.dy)
        ..cubicTo(p1.dx, midY, p2.dx, midY, p2.dx, p2.dy);

      final isDone = steps[i].status == CareerStepStatus.completed;
      if (isDone) {
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 7
            ..strokeCap = StrokeCap.round
            ..color = AppColors.coinGold.withValues(alpha: 0.90),
        );
      } else {
        final dotPaint = Paint()
          ..color = (isDark ? Colors.white : primaryColor).withValues(
            alpha: isDark ? 0.26 : 0.30,
          );
        for (final metric in path.computeMetrics()) {
          for (var d = 0.0; d < metric.length; d += 14.0) {
            final t = metric.getTangentForOffset(d);
            if (t != null) {
              canvas.drawCircle(t.position, 2.8, dotPaint);
            }
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(_CareerRoadPainter old) =>
      old.points != points || old.steps != steps || old.isDark != isDark;
}

class _CareerPedestalNode extends StatelessWidget {
  final CareerStep step;
  final Offset center;
  final double maxWidth;
  final bool isDark;
  final AppThemeColors colors;
  final AppTextStyles styles;
  final VoidCallback onTap;

  const _CareerPedestalNode({
    required this.step,
    required this.center,
    required this.maxWidth,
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

    final size = isCurrent ? 64.0 : 56.0;
    const depth = 6.0;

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
                                ? colors.primary.withValues(alpha: 0.42)
                                : Colors.black.withValues(
                                    alpha: isDark ? 0.35 : 0.14,
                                  ),
                            blurRadius: isCurrent ? 16 : 6,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                    ),
                  ),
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
                            alpha: isLocked ? 0.30 : 0.72,
                          ),
                          width: 2.2,
                        ),
                      ),
                      child: Center(
                        child: step.isMilestone && !isCompleted
                            ? Icon(
                                Icons.emoji_events_rounded,
                                size: isCurrent ? 26 : 22,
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
                                  fontSize: isCurrent ? 21 : 18,
                                ),
                              ),
                      ),
                    ),
                  ),
                  if (isCompleted || isLocked)
                    Positioned(
                      right: -2,
                      bottom: 2,
                      child: Container(
                        width: 20,
                        height: 20,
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
                          size: 11,
                          color: isCompleted ? Colors.white : colors.textMuted,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (isCompleted && step.stars > 0)
          Positioned(
            left: center.dx - 28,
            top: center.dy + size / 2 + depth + 2,
            width: 56,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var s = 1; s <= 3; s++)
                  Icon(
                    Icons.star_rounded,
                    size: s == 2 ? 15 : 13,
                    color: s <= step.stars
                        ? AppColors.coinGold
                        : (isDark ? Colors.white : Colors.black).withValues(
                            alpha: 0.22,
                          ),
                  ),
              ],
            ),
          ),
        if (isCurrent)
          Positioned(
            left: center.dx - 24,
            top: center.dy - size / 2 - 26,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: colors.primary,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Colors.white, width: 1.4),
              ),
              child: Text(
                step.stepNumber == 1 ? 'START' : 'NEXT',
                style: styles.caption.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 10,
                ),
              ),
            ),
          ),
        Positioned(
          left: labelX,
          top: center.dy - 18,
          width: labelW,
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
                        ? (isDark
                              ? AppColors.coinGold
                              : const Color(0xFFB45309))
                        : (isDark
                              ? Colors.white.withValues(alpha: 0.80)
                              : colors.textPrimary.withValues(alpha: 0.82)),
                    fontWeight: FontWeight.w900,
                    shadows: [
                      Shadow(
                        color: isDark
                            ? Colors.black.withValues(alpha: 0.85)
                            : Colors.white.withValues(alpha: 0.92),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                ),
                Text(
                  step.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: labelLeft ? TextAlign.end : TextAlign.start,
                  style: styles.labelSmall.copyWith(
                    color: isLocked
                        ? (isDark
                              ? Colors.white.withValues(alpha: 0.72)
                              : colors.textPrimary.withValues(alpha: 0.78))
                        : colors.textPrimary,
                    fontWeight: FontWeight.w700,
                    shadows: [
                      Shadow(
                        color: isDark
                            ? Colors.black.withValues(alpha: 0.85)
                            : Colors.white.withValues(alpha: 0.92),
                        blurRadius: 8,
                      ),
                    ],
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
