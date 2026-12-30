import 'dart:math' as math;

import 'package:al_furkan/src/theme/app_motion.dart';
import 'package:flutter/material.dart';

/// Visual geometry for the reusable solar progress arc.
enum SolarArcStyle {
  /// 270° open ring ideal for compact 1×1 / 2×2 gauges.
  ring270,

  /// 180° sky horizon arch ideal for 4×4 dashboards and Prayer Times hero.
  horizon180,
}

/// Draws a restrained solar/prayer progress arc with optional prayer nodes
/// and a glowing sun/moon position indicator dot.
class SolarArcPainter extends CustomPainter {
  final double progress;
  final Color trackColor;
  final Color activeColor;
  final Color glowColor;
  final double strokeWidth;
  final SolarArcStyle style;
  final int nodeCount;
  final bool showNodes;

  const SolarArcPainter({
    required this.progress,
    required this.trackColor,
    required this.activeColor,
    required this.glowColor,
    this.strokeWidth = 6.0,
    this.style = SolarArcStyle.ring270,
    this.nodeCount = 5,
    this.showNodes = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final clamped = progress.clamp(0.0, 1.0);
    final pad = strokeWidth * 1.45;
    final double startAngle;
    final double totalSweep;
    final Rect arcRect;

    if (style == SolarArcStyle.horizon180) {
      final availableWidth = math.max(1.0, size.width - pad * 2);
      final availableHeight = math.max(1.0, size.height - pad * 2);
      final radius = math.min(availableWidth / 2, availableHeight);
      final center = Offset(size.width / 2, size.height - pad);
      arcRect = Rect.fromCircle(center: center, radius: radius);
      startAngle = math.pi;
      totalSweep = math.pi;
    } else {
      final side = math.max(1.0, math.min(size.width, size.height) - pad * 2);
      final center = Offset(size.width / 2, size.height / 2);
      arcRect = Rect.fromCircle(center: center, radius: side / 2);
      startAngle = 3 * math.pi / 4; // 135°
      totalSweep = 3 * math.pi / 2; // 270°
    }

    // Track arc
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(arcRect, startAngle, totalSweep, false, trackPaint);

    // Optional discrete prayer nodes along the arc
    if (showNodes && nodeCount > 1) {
      final radius = arcRect.width / 2;
      final center = arcRect.center;
      for (int i = 0; i < nodeCount; i++) {
        final t = i / (nodeCount - 1);
        final angle = startAngle + totalSweep * t;
        final pos = Offset(
          center.dx + radius * math.cos(angle),
          center.dy + radius * math.sin(angle),
        );
        final reached = t <= clamped + 0.001;
        final nodePaint = Paint()
          ..color = reached
              ? activeColor
              : trackColor.withValues(alpha: math.min(1.0, trackColor.a * 1.8))
          ..style = PaintingStyle.fill;
        canvas.drawCircle(pos, strokeWidth * 0.62, nodePaint);
      }
    }

    // Active elapsed arc
    final activeSweep = totalSweep * clamped;
    if (activeSweep > 0.001) {
      final activePaint = Paint()
        ..color = activeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(arcRect, startAngle, activeSweep, false, activePaint);
    }

    // Sun/moon indicator dot with soft ambient halo
    final indicatorAngle = startAngle + activeSweep;
    final indicatorPos = Offset(
      arcRect.center.dx + (arcRect.width / 2) * math.cos(indicatorAngle),
      arcRect.center.dy + (arcRect.width / 2) * math.sin(indicatorAngle),
    );
    final haloPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          glowColor.withValues(alpha: 0.45),
          glowColor.withValues(alpha: 0.0),
        ],
      ).createShader(
        Rect.fromCircle(center: indicatorPos, radius: strokeWidth * 2.4),
      );
    canvas.drawCircle(indicatorPos, strokeWidth * 2.4, haloPaint);

    final dotPaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.fill;
    canvas.drawCircle(indicatorPos, strokeWidth * 0.92, dotPaint);

    final corePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.92)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(indicatorPos, strokeWidth * 0.36, corePaint);
  }

  @override
  bool shouldRepaint(covariant SolarArcPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.glowColor != glowColor ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.style != style ||
        oldDelegate.nodeCount != nodeCount ||
        oldDelegate.showNodes != showNodes;
  }
}

/// Reusable animated or static solar arc container shared across in-app views
/// and offscreen home-screen widget renders.
class SolarArcWidget extends StatelessWidget {
  final double progress;
  final Color trackColor;
  final Color activeColor;
  final Color? glowColor;
  final double strokeWidth;
  final SolarArcStyle style;
  final int nodeCount;
  final bool showNodes;

  /// Set to `false` when rasterizing offscreen PNGs for home-screen widgets.
  final bool animate;
  final Widget? centerChild;
  final AlignmentGeometry centerAlignment;

  const SolarArcWidget({
    super.key,
    required this.progress,
    required this.trackColor,
    required this.activeColor,
    this.glowColor,
    this.strokeWidth = 6.0,
    this.style = SolarArcStyle.ring270,
    this.nodeCount = 5,
    this.showNodes = false,
    this.animate = false,
    this.centerChild,
    this.centerAlignment = Alignment.center,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedGlow = glowColor ?? activeColor;
    final clamped = progress.clamp(0.0, 1.0);

    Widget buildArc(double value) {
      return CustomPaint(
        painter: SolarArcPainter(
          progress: value,
          trackColor: trackColor,
          activeColor: activeColor,
          glowColor: resolvedGlow,
          strokeWidth: strokeWidth,
          style: style,
          nodeCount: nodeCount,
          showNodes: showNodes,
        ),
        child: centerChild == null
            ? const SizedBox.expand()
            : Align(alignment: centerAlignment, child: centerChild),
      );
    }

    if (!animate) {
      return buildArc(clamped);
    }

    return RepaintBoundary(
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0.0, end: clamped),
        duration: AppMotion.duration(context, AppMotion.arcSweep),
        curve: AppMotion.curve(context, AppMotion.arcCurve),
        builder: (_, value, _) => buildArc(value),
      ),
    );
  }
}
