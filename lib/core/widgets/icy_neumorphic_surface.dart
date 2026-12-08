import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

/// Soft 3D icy-blue & white neumorphic visual design tokens and reusable
/// building blocks used across the MindTwin AI application.
class IcyNeumorphicPalette {
  final bool isDark;

  const IcyNeumorphicPalette(this.isDark);

  Color get canvasTop =>
      isDark ? const Color(0xFF091220) : const Color(0xFFF4F9FF);
  Color get canvasMid =>
      isDark ? const Color(0xFF101C30) : const Color(0xFFEAF2FC);
  Color get canvasBottom =>
      isDark ? const Color(0xFF0C1728) : const Color(0xFFDFECFA);

  Color get orbPrimary => isDark
      ? const Color(0xFF2563EB).withOpacity(0.18)
      : const Color(0xFFCAE1FC).withOpacity(0.78);
  Color get orbSecondary => isDark
      ? const Color(0xFF38BDF8).withOpacity(0.12)
      : Colors.white.withOpacity(0.92);

  Color get cardTop =>
      isDark ? const Color(0xFF18273E) : const Color(0xFFFBFEFF);
  Color get cardBottom =>
      isDark ? const Color(0xFF121E32) : const Color(0xFFEDF5FE);

  Color get rimBorder => isDark
      ? const Color(0xFF2F486E).withOpacity(0.55)
      : Colors.white.withOpacity(0.92);

  Color get inputFill =>
      isDark ? const Color(0xFF0E192B) : const Color(0xFFE9F2FC);
  Color get inputFocusFill =>
      isDark ? const Color(0xFF132138) : const Color(0xFFF4F9FF);
  Color get inputBorder => isDark
      ? const Color(0xFF2B4166).withOpacity(0.65)
      : const Color(0xFFCFDFF2);

  Color get accentBlue =>
      isDark ? AppColors.primaryLight : AppColors.primary;
  Color get accentBlueLight =>
      isDark ? const Color(0xFF38BDF8) : const Color(0xFF5DA4FF);
  Color get accentBlueDeep =>
      isDark ? AppColors.primary : AppColors.primaryDark;

  Color get textPrimary =>
      isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
  Color get textSecondary =>
      isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
  Color get textMuted =>
      isDark ? const Color(0xFF7087A8) : AppColors.textMuted;

  Color get divider => isDark
      ? AppColors.darkDivider.withOpacity(0.8)
      : AppColors.divider;

  List<BoxShadow> get elevatedShadows =>
      isDark ? AppColors.darkSoftShadow : AppColors.softShadow;

  List<BoxShadow> get softOrbShadows => isDark
      ? [
          BoxShadow(
            color: const Color(0xFF2E4970).withOpacity(0.35),
            offset: const Offset(-3, -3),
            blurRadius: 10,
          ),
          BoxShadow(
            color: Colors.black.withOpacity(0.45),
            offset: const Offset(4, 6),
            blurRadius: 14,
          ),
        ]
      : [
          BoxShadow(
            color: Colors.white.withOpacity(0.95),
            offset: const Offset(-4, -4),
            blurRadius: 12,
          ),
          BoxShadow(
            color: const Color(0xFFA9C4E2).withOpacity(0.42),
            offset: const Offset(5, 7),
            blurRadius: 15,
          ),
        ];
}

class IcyNeumorphicBackdrop extends StatelessWidget {
  final Widget child;

  const IcyNeumorphicBackdrop({
    super.key,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [p.canvasTop, p.canvasMid, p.canvasBottom],
          stops: const [0.0, 0.48, 1.0],
        ),
      ),
      child: CustomPaint(
        painter: _IcyOrbBackdropPainter(
          orbPrimary: p.orbPrimary,
          orbSecondary: p.orbSecondary,
        ),
        child: SizedBox.expand(child: child),
      ),
    );
  }
}

class _IcyOrbBackdropPainter extends CustomPainter {
  final Color orbPrimary;
  final Color orbSecondary;

  const _IcyOrbBackdropPainter({
    required this.orbPrimary,
    required this.orbSecondary,
  });

  @override
  void paint(Canvas canvas, Size size) {
    _paintOrb(
      canvas,
      center: Offset(size.width - 60, 40),
      radius: 130,
      color: orbPrimary,
    );
    _paintOrb(
      canvas,
      center: const Offset(30, 230),
      radius: 110,
      color: orbSecondary,
    );
    _paintOrb(
      canvas,
      center: Offset(size.width - 70, size.height - 20),
      radius: 120,
      color: orbPrimary,
    );
  }

  void _paintOrb(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required Color color,
  }) {
    final rect = Rect.fromCircle(center: center, radius: radius);
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [color, color.withOpacity(0.0)],
      ).createShader(rect);
    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(covariant _IcyOrbBackdropPainter oldDelegate) {
    return oldDelegate.orbPrimary != orbPrimary ||
        oldDelegate.orbSecondary != orbSecondary;
  }
}

class IcyNeumorphicCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final VoidCallback? onTap;
  final Color? accentTint;

  const IcyNeumorphicCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.margin,
    this.borderRadius = 24,
    this.onTap,
    this.accentTint,
  });

  @override
  Widget build(BuildContext context) {
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );

    final decoration = BoxDecoration(
      borderRadius: BorderRadius.circular(borderRadius),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: accentTint != null
            ? [
                Color.alphaBlend(
                  accentTint!.withOpacity(p.isDark ? 0.14 : 0.08),
                  p.cardTop,
                ),
                p.cardBottom,
              ]
            : [p.cardTop, p.cardBottom],
      ),
      border: Border.all(color: p.rimBorder, width: 1.2),
      boxShadow: p.elevatedShadows,
    );

    return Container(
      margin: margin,
      decoration: decoration,
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(borderRadius),
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(borderRadius),
                child: Padding(padding: padding, child: child),
              ),
            ),
    );
  }
}

class IcyNeumorphicIconOrb extends StatelessWidget {
  final IconData icon;
  final double size;
  final double iconSize;
  final Color? iconColor;
  final VoidCallback? onTap;
  final String? tooltip;

  const IcyNeumorphicIconOrb({
    super.key,
    required this.icon,
    this.size = 44,
    this.iconSize = 20,
    this.iconColor,
    this.onTap,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );

    final orb = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [p.cardTop, p.cardBottom],
        ),
        border: Border.all(color: p.rimBorder, width: 1.2),
        boxShadow: p.softOrbShadows,
      ),
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Center(
            child: Icon(
              icon,
              size: iconSize,
              color: iconColor ?? p.accentBlue,
            ),
          ),
        ),
      ),
    );

    if (tooltip != null && tooltip!.isNotEmpty) {
      return Tooltip(message: tooltip!, child: orb);
    }
    return orb;
  }
}

class IcySectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const IcySectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                  color: p.textPrimary,
                ),
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: TextStyle(
                    fontSize: 12,
                    color: p.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 8),
          trailing!,
        ],
      ],
    );
  }
}

class IcyFrostBadge extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color? color;
  final Color? fillColor;

  const IcyFrostBadge({
    super.key,
    required this.label,
    this.icon,
    this.color,
    this.fillColor,
  });

  @override
  Widget build(BuildContext context) {
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );
    final fg = color ?? p.accentBlue;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: fillColor ?? fg.withOpacity(p.isDark ? 0.18 : 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: fg.withOpacity(p.isDark ? 0.28 : 0.18),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class IcyEmptyStateCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  const IcyEmptyStateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );

    return IcyNeumorphicCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IcyNeumorphicIconOrb(
            icon: icon,
            size: 62,
            iconSize: 28,
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              height: 1.45,
              color: p.textSecondary,
            ),
          ),
          if (action != null) ...[
            const SizedBox(height: 16),
            action!,
          ],
        ],
      ),
    );
  }
}

class IcyLoadingCard extends StatelessWidget {
  final String message;

  const IcyLoadingCard({
    super.key,
    this.message = 'Loading...',
  });

  @override
  Widget build(BuildContext context) {
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: IcyNeumorphicCard(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: p.accentBlue),
              const SizedBox(height: 14),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: p.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class IcyNeumorphicTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData? prefixIcon;
  final Widget? suffixIcon;
  final bool obscureText;
  final TextInputType keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onFieldSubmitted;
  final String? Function(String?)? validator;
  final bool enabled;

  const IcyNeumorphicTextField({
    super.key,
    required this.controller,
    required this.label,
    required this.hint,
    this.prefixIcon,
    this.suffixIcon,
    this.obscureText = false,
    this.keyboardType = TextInputType.text,
    this.textInputAction,
    this.onFieldSubmitted,
    this.validator,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.1,
              color: p.textPrimary,
            ),
          ),
        ),
        TextFormField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          onFieldSubmitted: onFieldSubmitted,
          validator: validator,
          enabled: enabled,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: p.textPrimary,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
              fontSize: 14.5,
              color: p.textMuted,
            ),
            filled: true,
            fillColor: p.inputFill,
            prefixIcon: prefixIcon != null
                ? Container(
                    margin: const EdgeInsets.only(left: 10, right: 6),
                    padding: const EdgeInsets.all(8),
                    child: Icon(
                      prefixIcon,
                      size: 20,
                      color: p.accentBlue,
                    ),
                  )
                : null,
            suffixIcon: suffixIcon,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 17,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: p.inputBorder, width: 1.1),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: p.inputBorder, width: 1.1),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: p.accentBlue, width: 1.6),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: const BorderSide(color: AppColors.errorRed, width: 1.3),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: const BorderSide(color: AppColors.errorRed, width: 1.6),
            ),
          ),
        ),
      ],
    );
  }
}

class IcyGradientButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;
  final double height;

  const IcyGradientButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.isLoading = false,
    this.icon,
    this.height = 54,
  });

  @override
  Widget build(BuildContext context) {
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );
    final enabled = onPressed != null && !isLoading;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      opacity: enabled ? 1.0 : 0.72,
      child: Container(
        height: height,
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [p.accentBlueLight, p.accentBlue, p.accentBlueDeep],
          ),
          border: Border.all(
            color: Colors.white.withOpacity(p.isDark ? 0.22 : 0.45),
            width: 1.1,
          ),
          boxShadow: [
            BoxShadow(
              color: p.accentBlue.withOpacity(p.isDark ? 0.34 : 0.36),
              offset: const Offset(0, 10),
              blurRadius: 22,
              spreadRadius: -2,
            ),
            BoxShadow(
              color: Colors.white.withOpacity(p.isDark ? 0.08 : 0.65),
              offset: const Offset(-2, -2),
              blurRadius: 8,
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: enabled ? onPressed : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                child: isLoading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (icon != null) ...[
                            Icon(icon, color: Colors.white, size: 19),
                            const SizedBox(width: 8),
                          ],
                          Flexible(
                            child: Text(
                              text,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
