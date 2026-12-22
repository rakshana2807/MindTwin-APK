import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// MindTwin AI Child — Neon Claymorphism Design Tokens
class ChildClayColors {
  static const Color primaryBg = Color(0xFF100B24);
  static const Color secondaryBg = Color(0xFF1A1238);
  static const Color cardBg = Color(0xFF25194B);
  static const Color deepPurple = Color(0xFF321C63);
  static const Color neonPurple = Color(0xFFA855F7);
  static const Color electricViolet = Color(0xFF8B5CF6);
  static const Color primaryCta = Color(0xFF6D28D9);
  static const Color neonPink = Color(0xFFF472D0);
  static const Color cyanAccent = Color(0xFF67E8F9);
  static const Color lavenderText = Color(0xFFD8C8F2);
  static const Color whiteText = Color(0xFFFFFFFF);
  static const Color outlineGlow = Color(0xFF6D4AFF);
}

class ChildTheme {
  static ThemeData get themeData {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: ChildClayColors.primaryBg,
      canvasColor: ChildClayColors.secondaryBg,
      cardColor: ChildClayColors.cardBg,
      dividerColor: ChildClayColors.outlineGlow.withOpacity(0.28),
      colorScheme: const ColorScheme.dark(
        primary: ChildClayColors.neonPurple,
        onPrimary: ChildClayColors.whiteText,
        secondary: ChildClayColors.cyanAccent,
        onSecondary: ChildClayColors.primaryBg,
        tertiary: ChildClayColors.neonPink,
        surface: ChildClayColors.cardBg,
        onSurface: ChildClayColors.whiteText,
        error: ChildClayColors.neonPink,
      ),
      textTheme: GoogleFonts.nunitoTextTheme(base.textTheme).apply(
        bodyColor: ChildClayColors.whiteText,
        displayColor: ChildClayColors.whiteText,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: ChildClayColors.cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: ChildClayColors.secondaryBg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: ChildClayColors.primaryCta,
          foregroundColor: ChildClayColors.whiteText,
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ChildClayColors.lavenderText,
          side: BorderSide(
            color: ChildClayColors.outlineGlow.withOpacity(0.55),
          ),
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ChildClayColors.cardBg,
        hintStyle: const TextStyle(color: ChildClayColors.lavenderText),
        labelStyle: const TextStyle(color: ChildClayColors.lavenderText),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(
            color: ChildClayColors.outlineGlow.withOpacity(0.4),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(
            color: ChildClayColors.outlineGlow.withOpacity(0.4),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: ChildClayColors.deepPurple,
        contentTextStyle: const TextStyle(color: ChildClayColors.whiteText),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

class ChildClayText {
  static TextStyle display(double size, {Color color = ChildClayColors.whiteText}) =>
      GoogleFonts.poppins(
        fontSize: size,
        fontWeight: FontWeight.w700,
        color: color,
      );

  static TextStyle title(double size, {Color color = ChildClayColors.whiteText}) =>
      GoogleFonts.poppins(
        fontSize: size,
        fontWeight: FontWeight.w700,
        color: color,
      );

  static TextStyle body(double size,
          {Color color = ChildClayColors.lavenderText,
          FontWeight weight = FontWeight.w600}) =>
      GoogleFonts.nunito(
        fontSize: size,
        fontWeight: weight,
        color: color,
      );

  static TextStyle label(double size,
          {Color color = ChildClayColors.lavenderText}) =>
      GoogleFonts.nunito(
        fontSize: size,
        fontWeight: FontWeight.w700,
        color: color,
      );
}

class ChildClayCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color? backgroundColor;
  final Color? borderColor;
  final double borderWidth;
  final VoidCallback? onTap;
  final Gradient? gradient;
  final bool glow;

  const ChildClayCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 24,
    this.backgroundColor,
    this.borderColor,
    this.borderWidth = 1.2,
    this.onTap,
    this.gradient,
    this.glow = false,
  });

  @override
  Widget build(BuildContext context) {
    final content = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? (backgroundColor ?? ChildClayColors.cardBg) : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: borderColor ?? ChildClayColors.outlineGlow.withOpacity(0.38),
          width: borderWidth,
        ),
        boxShadow: [
          BoxShadow(
            color: (glow ? ChildClayColors.primaryCta : ChildClayColors.primaryBg)
                .withOpacity(glow ? 0.42 : 0.65),
            blurRadius: glow ? 24 : 18,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: ChildClayColors.lavenderText.withOpacity(0.08),
            blurRadius: 6,
            offset: const Offset(-2, -2),
          ),
        ],
      ),
      child: child,
    );

    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(borderRadius),
        child: content,
      ),
    );
  }
}

class ChildClayButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color? iconColor;
  final VoidCallback? onPressed;
  final bool primary;

  const ChildClayButton({
    super.key,
    required this.label,
    this.icon,
    this.iconColor,
    this.onPressed,
    this.primary = true,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: primary
                ? ChildClayColors.primaryCta
                : ChildClayColors.deepPurple,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: primary
                  ? ChildClayColors.neonPurple.withOpacity(0.75)
                  : ChildClayColors.outlineGlow.withOpacity(0.55),
              width: 1.3,
            ),
            boxShadow: [
              BoxShadow(
                color: (primary
                        ? ChildClayColors.primaryCta
                        : ChildClayColors.primaryBg)
                    .withOpacity(0.45),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 20,
                  color: iconColor ??
                      (primary
                          ? ChildClayColors.whiteText
                          : ChildClayColors.neonPink),
                ),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ChildClayText.label(
                    14.5,
                    color: primary
                        ? ChildClayColors.whiteText
                        : ChildClayColors.lavenderText,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ChildClayIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? iconColor;
  final Color? backgroundColor;
  final bool showBadge;

  const ChildClayIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.iconColor,
    this.backgroundColor,
    this.showBadge = false,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: backgroundColor ?? ChildClayColors.cardBg,
            border: Border.all(
              color: ChildClayColors.outlineGlow.withOpacity(0.4),
            ),
            boxShadow: [
              BoxShadow(
                color: ChildClayColors.primaryBg.withOpacity(0.6),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                icon,
                size: 23,
                color: iconColor ?? ChildClayColors.lavenderText,
              ),
              if (showBadge)
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: ChildClayColors.neonPink,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class ChildAssetAvatar extends StatelessWidget {
  final String assetPath;
  final double size;
  final double borderRadius;
  final Color borderColor;
  final IconData fallbackIcon;

  const ChildAssetAvatar({
    super.key,
    required this.assetPath,
    this.size = 48,
    this.borderRadius = 24,
    this.borderColor = ChildClayColors.neonPurple,
    this.fallbackIcon = Icons.auto_awesome_rounded,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: borderColor.withOpacity(0.75), width: 2),
        color: ChildClayColors.deepPurple,
        boxShadow: [
          BoxShadow(
            color: borderColor.withOpacity(0.32),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        assetPath,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Icon(
          fallbackIcon,
          color: ChildClayColors.cyanAccent,
          size: size * 0.5,
        ),
      ),
    );
  }
}

class ChildSectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onActionTap;

  const ChildSectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onActionTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ChildClayText.title(18),
          ),
        ),
        if (actionLabel != null && onActionTap != null)
          TextButton(
            onPressed: onActionTap,
            child: Text(
              actionLabel!,
              style: ChildClayText.label(13, color: ChildClayColors.cyanAccent),
            ),
          ),
      ],
    );
  }
}

class ChildLoadingState extends StatelessWidget {
  final String message;

  const ChildLoadingState({super.key, this.message = 'Loading stardust...'});

  @override
  Widget build(BuildContext context) {
    return ChildClayCard(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(color: ChildClayColors.cyanAccent),
          const SizedBox(height: 14),
          Text(message, textAlign: TextAlign.center, style: ChildClayText.body(14)),
        ],
      ),
    );
  }
}

class ChildEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const ChildEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return ChildClayCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 44, color: ChildClayColors.neonPink),
          const SizedBox(height: 10),
          Text(title, textAlign: TextAlign.center, style: ChildClayText.title(17)),
          const SizedBox(height: 6),
          Text(subtitle, textAlign: TextAlign.center, style: ChildClayText.body(13.5)),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 14),
            ChildClayButton(label: actionLabel!, onPressed: onAction),
          ],
        ],
      ),
    );
  }
}
