import 'dart:math';
import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';

class CircularTwinPainter extends CustomPainter {
  final double resilienceIndex; // 0.0 to 1.0
  final double recoveryBalance; // 0.0 to 1.0
  final double autonomicStability; // 0.0 to 1.0
  final double animationProgress; // 0.0 to 1.0
  final bool isDark;

  CircularTwinPainter({
    required this.resilienceIndex,
    required this.recoveryBalance,
    required this.autonomicStability,
    required this.animationProgress,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = min(size.width, size.height) / 2 - 12;

    // Background track ring
    final trackPaint = Paint()
      ..color = isDark ? AppColors.darkDivider : const Color(0xFFF1F0FA)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10;

    // Layer 1: Resilience Index (Outer Ring - Lavender)
    final r1 = maxRadius;
    canvas.drawCircle(center, r1, trackPaint);
    final p1 = Paint()
      ..shader = const LinearGradient(
        colors: [AppColors.primary, AppColors.secondary],
      ).createShader(Rect.fromCircle(center: center, radius: r1))
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 10;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: r1),
      -pi / 2,
      2 * pi * resilienceIndex * animationProgress,
      false,
      p1,
    );

    // Layer 2: Autonomic Stability (Middle Ring - Mint)
    final r2 = maxRadius - 18;
    canvas.drawCircle(center, r2, trackPaint);
    final p2 = Paint()
      ..color = AppColors.accentMintDark
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 8;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: r2),
      -pi / 2,
      2 * pi * autonomicStability * animationProgress,
      false,
      p2,
    );

    // Layer 3: Recovery Balance (Inner Ring - Soft Coral/Orange)
    final r3 = maxRadius - 34;
    canvas.drawCircle(center, r3, trackPaint);
    final p3 = Paint()
      ..color = AppColors.warningOrange
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 7;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: r3),
      -pi / 2,
      2 * pi * recoveryBalance * animationProgress,
      false,
      p3,
    );
  }

  @override
  bool shouldRepaint(covariant CircularTwinPainter oldDelegate) {
    return oldDelegate.animationProgress != animationProgress ||
        oldDelegate.resilienceIndex != resilienceIndex ||
        oldDelegate.isDark != isDark;
  }
}

