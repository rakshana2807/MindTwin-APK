import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../gamification/domain/gamification_models.dart';

/// Compact studio emblem badge representing the user's gender-locked 3D
/// Digital Twin in small profile headers and registration rows.
///
/// Interactive 3D rendering uses [Twin3DViewerWidget] backed by Three.js and
/// local `.glb` human character assets (`assets/avatars3d/`).
class TwinAvatarPortrait extends StatelessWidget {
  final CharacterAppearancePreference appearance;
  final double size;
  final Color? auraColor;

  const TwinAvatarPortrait({
    super.key,
    required this.appearance,
    this.size = 96,
    this.auraColor,
  });

  static String assetPathForAppearance(
    CharacterAppearancePreference appearance,
  ) {
    switch (appearance) {
      case CharacterAppearancePreference.male:
        return 'assets/avatars3d/male_twin.glb';
      case CharacterAppearancePreference.female:
      case CharacterAppearancePreference.neutral:
        return 'assets/avatars3d/female_twin.glb';
    }
  }

  static String semanticLabelForAppearance(
    CharacterAppearancePreference appearance,
  ) {
    switch (appearance) {
      case CharacterAppearancePreference.female:
        return 'Female Digital Twin Avatar';
      case CharacterAppearancePreference.male:
        return 'Male Digital Twin Avatar';
      case CharacterAppearancePreference.neutral:
        return 'Digital Twin Avatar';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = auraColor ??
        (appearance == CharacterAppearancePreference.male
            ? const Color(0xFF3B82F6)
            : AppColors.primary);
    final label = semanticLabelForAppearance(appearance);
    final iconData = appearance == CharacterAppearancePreference.male
        ? Icons.person_rounded
        : (appearance == CharacterAppearancePreference.female
            ? Icons.person_outline_rounded
            : Icons.view_in_ar_rounded);

    return Semantics(
      label: label,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? [
                    accent.withOpacity(0.28),
                    const Color(0xFF15243B),
                  ]
                : [
                    accent.withOpacity(0.16),
                    const Color(0xFFEAF3FE),
                  ],
          ),
          border: Border.all(
            color: accent.withOpacity(0.55),
            width: 2,
          ),
          boxShadow: [
            BoxShadow(
              color: accent.withOpacity(0.16),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(
              iconData,
              size: size * 0.50,
              color: accent,
            ),
            Positioned(
              right: size * 0.04,
              bottom: size * 0.04,
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: size * 0.09,
                  vertical: size * 0.03,
                ),
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: isDark ? AppColors.darkCard : Colors.white,
                    width: 1.2,
                  ),
                ),
                child: Text(
                  '3D',
                  style: TextStyle(
                    fontSize: (size * 0.16).clamp(7.5, 11.0),
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.0,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
