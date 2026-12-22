import 'package:flutter/material.dart';
import 'senior_colors.dart';

class SeniorTheme {
  static ThemeData get themeData {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: SeniorColors.mainBg,
      canvasColor: SeniorColors.mainBg,
      cardColor: SeniorColors.whiteCard,
      dividerColor: SeniorColors.border,
      colorScheme: const ColorScheme.light(
        primary: SeniorColors.primaryOrange,
        onPrimary: Colors.white,
        secondary: SeniorColors.darkOrange,
        onSecondary: Colors.white,
        tertiary: SeniorColors.lightOrangeSurface,
        surface: SeniorColors.whiteCard,
        onSurface: SeniorColors.primaryText,
        error: SeniorColors.deepOrange,
      ),
      textTheme: base.textTheme.apply(
        fontFamily: 'Lexend',
        bodyColor: SeniorColors.primaryText,
        displayColor: SeniorColors.primaryText,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: SeniorColors.whiteCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: SeniorColors.mainBg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: SeniorColors.primaryOrange,
          foregroundColor: Colors.white,
          minimumSize: const Size(52, 54),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: SeniorColors.deepOrange,
          backgroundColor: SeniorColors.lightOrangeSurface,
          side: const BorderSide(color: SeniorColors.secondaryBorder, width: 1.4),
          minimumSize: const Size(52, 54),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: SeniorColors.whiteCard,
        hintStyle: const TextStyle(color: SeniorColors.secondaryText),
        labelStyle: const TextStyle(color: SeniorColors.secondaryText),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: SeniorColors.border, width: 1.4),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: SeniorColors.border, width: 1.4),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide:
              const BorderSide(color: SeniorColors.primaryOrange, width: 1.8),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: SeniorColors.deepOrange,
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
