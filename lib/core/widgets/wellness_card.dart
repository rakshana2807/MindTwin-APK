import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'icy_neumorphic_surface.dart';

class WellnessCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color? color;
  final Border? border;
  final double borderRadius;
  final List<BoxShadow>? boxShadow;

  const WellnessCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.margin,
    this.onTap,
    this.color,
    this.border,
    this.borderRadius = 22,
    this.boxShadow,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final p = IcyNeumorphicPalette(isDark);

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: color,
        gradient: color == null
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [p.cardTop, p.cardBottom],
              )
            : null,
        borderRadius: BorderRadius.circular(borderRadius),
        border: border ?? Border.all(color: p.rimBorder, width: 1.15),
        boxShadow: boxShadow ??
            (isDark ? AppColors.darkSoftShadow : AppColors.softShadow),
      ),
      child: onTap == null
          ? Padding(
              padding: padding ?? const EdgeInsets.all(20),
              child: child,
            )
          : Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(borderRadius),
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(borderRadius),
                child: Padding(
                  padding: padding ?? const EdgeInsets.all(20),
                  child: child,
                ),
              ),
            ),
    );
  }
}
