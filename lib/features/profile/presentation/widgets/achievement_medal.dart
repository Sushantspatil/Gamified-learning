import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../achievements.dart';

/// Bespoke 3D-styled vector medal for each SkillVerse achievement, with a
/// radial aura when unlocked and a muted metallic finish when locked.
class AchievementMedalWidget extends StatelessWidget {
  final AchievementArtwork artwork;
  final Color color;
  final double size;
  final bool unlocked;

  const AchievementMedalWidget({
    super.key,
    required this.artwork,
    required this.color,
    this.size = 54,
    this.unlocked = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final medal = CustomPaint(
      size: Size(size, size),
      painter: _AchievementMedalPainter(
        artwork: artwork,
        accent: unlocked
            ? color
            : (isDark ? const Color(0xFF475569) : const Color(0xFF94A3B8)),
        unlocked: unlocked,
        isDark: isDark,
      ),
    );

    if (!unlocked) {
      return Opacity(opacity: 0.58, child: medal);
    }

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Positioned(
            width: size * 1.28,
            height: size * 1.28,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    color.withValues(alpha: 0.42),
                    color.withValues(alpha: 0.14),
                    color.withValues(alpha: 0.0),
                  ],
                  stops: const [0.25, 0.65, 1.0],
                ),
              ),
            ),
          ),
          medal,
        ],
      ),
    );
  }
}

class _AchievementMedalPainter extends CustomPainter {
  final AchievementArtwork artwork;
  final Color accent;
  final bool unlocked;
  final bool isDark;

  const _AchievementMedalPainter({
    required this.artwork,
    required this.accent,
    required this.unlocked,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.44;

    // 3D drop shadow
    canvas.drawCircle(
      c.translate(0, size.height * 0.05),
      r,
      Paint()..color = Colors.black.withValues(alpha: isDark ? 0.45 : 0.18),
    );

    // Outer beveled metallic rim
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: unlocked
              ? [const Color(0xFFFEF08A), accent, const Color(0xFF92400E)]
              : [
                  const Color(0xFF94A3B8),
                  const Color(0xFF64748B),
                  const Color(0xFF334155),
                ],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );

    // Inner recessed face
    final innerR = r * 0.80;
    canvas.drawCircle(
      c,
      innerR,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.25, -0.25),
          colors: unlocked
              ? [accent.withValues(alpha: 0.92), const Color(0xFF0F172A)]
              : [const Color(0xFF334155), const Color(0xFF1E293B)],
        ).createShader(Rect.fromCircle(center: c, radius: innerR)),
    );

    // Crisp inner ring
    canvas.drawCircle(
      c,
      innerR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Colors.white.withValues(alpha: unlocked ? 0.55 : 0.22),
    );

    // Emblem art
    final emblemColor = unlocked ? Colors.white : const Color(0xFFCBD5E1);
    final highlightColor = unlocked
        ? const Color(0xFFFEF08A)
        : const Color(0xFF94A3B8);

    switch (artwork) {
      case AchievementArtwork.firstSpark:
        _drawBolt(canvas, c, innerR * 0.72, highlightColor);
      case AchievementArtwork.arenaContender:
        _drawShield(canvas, c, innerR * 0.66, emblemColor, accent);
      case AchievementArtwork.quizMaster:
        _drawTrophy(canvas, c, innerR * 0.68, highlightColor);
      case AchievementArtwork.grandChampion:
        _drawWingedCrown(canvas, c, innerR * 0.72, highlightColor, emblemColor);
      case AchievementArtwork.flameKeeper:
      case AchievementArtwork.unstoppable:
        _drawFlame(
          canvas,
          c,
          innerR * 0.70,
          artwork == AchievementArtwork.unstoppable
              ? highlightColor
              : const Color(0xFFFF8A1F),
          emblemColor,
        );
      case AchievementArtwork.careerConqueror:
        _drawCompassStar(canvas, c, innerR * 0.70, emblemColor, highlightColor);
      case AchievementArtwork.starCollector:
        _drawTripleStars(canvas, c, innerR * 0.72, highlightColor);
      case AchievementArtwork.risingStar:
        _drawFivePointStar(canvas, c, innerR * 0.68, highlightColor);
      case AchievementArtwork.luckySpinner:
        _drawGemDiamond(canvas, c, innerR * 0.66, emblemColor, accent);
    }
  }

  void _drawBolt(Canvas canvas, Offset c, double s, Color color) {
    final p = Path()
      ..moveTo(c.dx + s * 0.15, c.dy - s * 0.95)
      ..lineTo(c.dx - s * 0.55, c.dy + s * 0.1)
      ..lineTo(c.dx - s * 0.05, c.dy + s * 0.1)
      ..lineTo(c.dx - s * 0.2, c.dy + s * 0.95)
      ..lineTo(c.dx + s * 0.55, c.dy - s * 0.1)
      ..lineTo(c.dx + s * 0.05, c.dy - s * 0.1)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  void _drawShield(
    Canvas canvas,
    Offset c,
    double s,
    Color face,
    Color gem,
  ) {
    final p = Path()
      ..moveTo(c.dx, c.dy - s * 0.9)
      ..lineTo(c.dx + s * 0.8, c.dy - s * 0.5)
      ..lineTo(c.dx + s * 0.65, c.dy + s * 0.4)
      ..lineTo(c.dx, c.dy + s * 0.95)
      ..lineTo(c.dx - s * 0.65, c.dy + s * 0.4)
      ..lineTo(c.dx - s * 0.8, c.dy - s * 0.5)
      ..close();
    canvas.drawPath(p, Paint()..color = face);
    canvas.drawCircle(c, s * 0.30, Paint()..color = gem);
  }

  void _drawTrophy(Canvas canvas, Offset c, double s, Color gold) {
    final cup = Path()
      ..moveTo(c.dx - s * 0.65, c.dy - s * 0.75)
      ..lineTo(c.dx + s * 0.65, c.dy - s * 0.75)
      ..lineTo(c.dx + s * 0.42, c.dy + s * 0.15)
      ..lineTo(c.dx - s * 0.42, c.dy + s * 0.15)
      ..close();
    canvas.drawPath(cup, Paint()..color = gold);
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(c.dx, c.dy + s * 0.42),
        width: s * 0.24,
        height: s * 0.5,
      ),
      Paint()..color = gold,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(c.dx, c.dy + s * 0.72),
          width: s * 0.78,
          height: s * 0.22,
        ),
        const Radius.circular(3),
      ),
      Paint()..color = gold,
    );
  }

  void _drawWingedCrown(
    Canvas canvas,
    Offset c,
    double s,
    Color gold,
    Color gem,
  ) {
    final crown = Path()
      ..moveTo(c.dx - s * 0.75, c.dy + s * 0.45)
      ..lineTo(c.dx - s * 0.85, c.dy - s * 0.45)
      ..lineTo(c.dx - s * 0.35, c.dy)
      ..lineTo(c.dx, c.dy - s * 0.7)
      ..lineTo(c.dx + s * 0.35, c.dy)
      ..lineTo(c.dx + s * 0.85, c.dy - s * 0.45)
      ..lineTo(c.dx + s * 0.75, c.dy + s * 0.45)
      ..close();
    canvas.drawPath(crown, Paint()..color = gold);
    canvas.drawCircle(Offset(c.dx, c.dy + s * 0.15), s * 0.16, Paint()..color = gem);
  }

  void _drawFlame(
    Canvas canvas,
    Offset c,
    double s,
    Color outer,
    Color inner,
  ) {
    final p = Path()
      ..moveTo(c.dx, c.dy - s * 0.95)
      ..quadraticBezierTo(c.dx + s * 0.9, c.dy - s * 0.1, c.dx + s * 0.55, c.dy + s * 0.65)
      ..quadraticBezierTo(c.dx, c.dy + s * 1.05, c.dx - s * 0.55, c.dy + s * 0.65)
      ..quadraticBezierTo(c.dx - s * 0.9, c.dy - s * 0.1, c.dx, c.dy - s * 0.95)
      ..close();
    canvas.drawPath(p, Paint()..color = outer);
    canvas.drawCircle(Offset(c.dx, c.dy + s * 0.25), s * 0.30, Paint()..color = inner);
  }

  void _drawCompassStar(
    Canvas canvas,
    Offset c,
    double s,
    Color primary,
    Color gold,
  ) {
    final p = Path()
      ..moveTo(c.dx, c.dy - s)
      ..lineTo(c.dx + s * 0.28, c.dy - s * 0.28)
      ..lineTo(c.dx + s, c.dy)
      ..lineTo(c.dx + s * 0.28, c.dy + s * 0.28)
      ..lineTo(c.dx, c.dy + s)
      ..lineTo(c.dx - s * 0.28, c.dy + s * 0.28)
      ..lineTo(c.dx - s, c.dy)
      ..lineTo(c.dx - s * 0.28, c.dy - s * 0.28)
      ..close();
    canvas.drawPath(p, Paint()..color = primary);
    canvas.drawCircle(c, s * 0.22, Paint()..color = gold);
  }

  void _drawTripleStars(Canvas canvas, Offset c, double s, Color gold) {
    _drawFivePointStar(canvas, Offset(c.dx, c.dy - s * 0.28), s * 0.52, gold);
    _drawFivePointStar(
      canvas,
      Offset(c.dx - s * 0.52, c.dy + s * 0.35),
      s * 0.36,
      gold,
    );
    _drawFivePointStar(
      canvas,
      Offset(c.dx + s * 0.52, c.dy + s * 0.35),
      s * 0.36,
      gold,
    );
  }

  void _drawFivePointStar(Canvas canvas, Offset c, double r, Color color) {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final angle = -math.pi / 2 + i * math.pi / 5;
      final rad = i.isEven ? r : r * 0.44;
      final pt = Offset(c.dx + rad * math.cos(angle), c.dy + rad * math.sin(angle));
      if (i == 0) {
        p.moveTo(pt.dx, pt.dy);
      } else {
        p.lineTo(pt.dx, pt.dy);
      }
    }
    p.close();
    canvas.drawPath(p, Paint()..color = color);
  }

  void _drawGemDiamond(
    Canvas canvas,
    Offset c,
    double s,
    Color face,
    Color facet,
  ) {
    final p = Path()
      ..moveTo(c.dx, c.dy - s * 0.9)
      ..lineTo(c.dx + s * 0.78, c.dy)
      ..lineTo(c.dx, c.dy + s * 0.9)
      ..lineTo(c.dx - s * 0.78, c.dy)
      ..close();
    canvas.drawPath(p, Paint()..color = face);
    canvas.drawCircle(c, s * 0.28, Paint()..color = facet);
  }

  @override
  bool shouldRepaint(_AchievementMedalPainter old) =>
      old.artwork != artwork ||
      old.accent != accent ||
      old.unlocked != unlocked ||
      old.isDark != isDark;
}
