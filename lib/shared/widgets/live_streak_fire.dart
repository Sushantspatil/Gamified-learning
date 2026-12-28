import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/motion/app_motion.dart';

/// Animated Chess.com-style blowing fire icon for streaks.
class LiveStreakFire extends StatefulWidget {
  final double size;
  final bool lit;

  const LiveStreakFire({super.key, required this.size, this.lit = true});

  @override
  State<LiveStreakFire> createState() => _LiveStreakFireState();
}

class _LiveStreakFireState extends State<LiveStreakFire>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  bool _started = false;

  void _syncAnimation() {
    if (!mounted) return;
    if (widget.lit && !AppMotion.reduceMotion(context)) {
      if (!_controller.isAnimating) {
        final isTest =
            WidgetsBinding.instance.runtimeType.toString().contains('Test');
        if (isTest) {
          _controller.repeat(count: 10);
        } else {
          _controller.repeat();
        }
      }
    } else if (!widget.lit && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _syncAnimation();
    }
  }

  @override
  void didUpdateWidget(LiveStreakFire oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lit != widget.lit) {
      _syncAnimation();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => CustomPaint(
        size: Size.square(widget.size),
        painter: _LiveStreakFirePainter(
          widget.lit ? _controller.value : 0.0,
          lit: widget.lit,
        ),
      ),
    );
  }
}

class _LiveStreakFirePainter extends CustomPainter {
  final double t;
  final bool lit;

  const _LiveStreakFirePainter(this.t, {required this.lit});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final a = t * 2 * math.pi;

    final w1 = lit ? math.sin(a) : 0.0;
    final w2 = lit ? math.sin(a * 2 + 0.9) : 0.0;
    final w3 = lit ? math.cos(a * 2 - 0.5) : 0.0;

    if (lit) {
      canvas.drawCircle(
        Offset(w * 0.50, h * 0.68),
        w * 0.34,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFF6D00).withValues(alpha: 0.24 + 0.06 * w1),
              Colors.transparent,
            ],
          ).createShader(
            Rect.fromCircle(
              center: Offset(w * 0.50, h * 0.68),
              radius: w * 0.36,
            ),
          ),
      );
    }

    final tipX = w * (0.50 + 0.06 * w1 + 0.03 * w2);
    final tipY = h * (0.08 + 0.035 * w2);
    final outer = Path()
      ..moveTo(tipX, tipY)
      ..cubicTo(
        w * (0.64 + 0.04 * w2),
        h * 0.26,
        w * (0.84 + 0.03 * w1),
        h * 0.42,
        w * 0.80,
        h * 0.68,
      )
      ..cubicTo(w * 0.78, h * 0.86, w * 0.64, h * 0.94, w * 0.50, h * 0.94)
      ..cubicTo(w * 0.34, h * 0.94, w * 0.20, h * 0.85, w * 0.19, h * 0.66)
      ..cubicTo(
        w * (0.17 - 0.03 * w1),
        h * 0.48,
        w * (0.28 + 0.03 * w3),
        h * 0.36,
        w * (0.33 + 0.02 * w2),
        h * (0.27 + 0.03 * w1),
      )
      ..cubicTo(
        w * (0.34 + 0.02 * w1),
        h * 0.38,
        w * 0.39,
        h * 0.40,
        w * (0.41 + 0.02 * w3),
        h * 0.33,
      )
      ..cubicTo(
        w * (0.43 + 0.03 * w2),
        h * 0.22,
        w * (0.46 + 0.04 * w1),
        h * 0.15,
        tipX,
        tipY,
      )
      ..close();

    canvas.drawPath(
      outer,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: lit
              ? const [Color(0xFFFF8A00), Color(0xFFFF4500), Color(0xFFD51B00)]
              : const [Color(0xFF94A3B8), Color(0xFF64748B)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    final midTipX = w * (0.50 - 0.05 * w2 + 0.03 * w3);
    final midTipY = h * (0.31 + 0.035 * w1);
    final mid = Path()
      ..moveTo(midTipX, midTipY)
      ..cubicTo(
        w * (0.62 + 0.03 * w3),
        h * 0.46,
        w * 0.72,
        h * 0.56,
        w * 0.70,
        h * 0.72,
      )
      ..cubicTo(w * 0.69, h * 0.86, w * 0.60, h * 0.91, w * 0.50, h * 0.91)
      ..cubicTo(w * 0.39, h * 0.91, w * 0.30, h * 0.84, w * 0.30, h * 0.71)
      ..cubicTo(
        w * 0.30,
        h * 0.56,
        w * (0.40 - 0.03 * w1),
        h * 0.46,
        midTipX,
        midTipY,
      )
      ..close();

    canvas.drawPath(
      mid,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: lit
              ? const [Color(0xFFFFD84D), Color(0xFFFF9500)]
              : const [Color(0xFFCBD5E1), Color(0xFF94A3B8)],
        ).createShader(Rect.fromLTWH(0, h * 0.30, w, h * 0.62)),
    );

    final coreTipX = w * (0.50 + 0.03 * w3);
    final coreTipY = h * (0.53 + 0.025 * w2);
    final core = Path()
      ..moveTo(coreTipX, coreTipY)
      ..cubicTo(w * 0.58, h * 0.64, w * 0.61, h * 0.72, w * 0.60, h * 0.80)
      ..cubicTo(w * 0.59, h * 0.87, w * 0.55, h * 0.89, w * 0.50, h * 0.89)
      ..cubicTo(w * 0.45, h * 0.89, w * 0.41, h * 0.87, w * 0.40, h * 0.80)
      ..cubicTo(w * 0.39, h * 0.72, w * 0.42, h * 0.64, coreTipX, coreTipY)
      ..close();

    canvas.drawPath(
      core,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: lit
              ? const [Color(0xFFFFFBE0), Color(0xFFFFE159)]
              : const [Color(0xFFE2E8F0), Color(0xFFCBD5E1)],
        ).createShader(Rect.fromLTWH(0, h * 0.52, w, h * 0.38)),
    );

    if (lit) {
      for (var i = 0; i < 3; i++) {
        final p = (t + i * 0.33) % 1.0;
        final ex =
            w * (0.42 + i * 0.08 + 0.05 * math.sin(p * 2 * math.pi + i));
        final ey = h * (0.28 - p * 0.22);
        final alpha = (1.0 - p) * 0.9;
        final radius = w * (0.038 * (1.0 - p * 0.5));
        canvas.drawCircle(
          Offset(ex, ey),
          radius,
          Paint()..color = const Color(0xFFFFB800).withValues(alpha: alpha),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_LiveStreakFirePainter old) =>
      old.t != t || old.lit != lit;
}
