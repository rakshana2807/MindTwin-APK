import 'package:flutter/material.dart';

class AppColors {
  // Primary Soft 3D Icy-Blue Palette
  static const Color primary = Color(0xFF2F74F5); // Luminous frost azure
  static const Color primaryLight = Color(0xFF60A5FA); // Soft sky highlight
  static const Color primaryDark = Color(0xFF1D4ED8); // Deep sapphire
  static const Color secondary = Color(0xFF93C5FD); // Icy blue glow
  static const Color secondaryLight = Color(0xFFDBEAFE); // Frosted ice mist

  // Background & Surface - Light
  static const Color background = Color(0xFFEAF2FC); // Soft icy canvas
  static const Color surface = Color(0xFFF6FAFF);
  static const Color card = Color(0xFFFAFDFF);
  static const Color divider = Color(0xFFD5E3F3);

  // Text Colors - Light
  static const Color textPrimary = Color(0xFF132440); // Deep slate navy
  static const Color textSecondary = Color(0xFF51688A);
  static const Color textMuted = Color(0xFF7B91B0);

  // Accent & Functional (kept vivid & calming for wellness charts/garden)
  static const Color accentMint = Color(0xFFB8EBD0);
  static const Color accentMintDark = Color(0xFF10B981);
  static const Color warningOrange = Color(0xFFFBBF24);
  static const Color warningOrangeDark = Color(0xFFD97706);
  static const Color errorRed = Color(0xFFEF4444);
  static const Color infoBlue = Color(0xFF60A5FA);

  // Dark Mode Palette (Midnight Frost Slate)
  static const Color darkBackground = Color(0xFF0A1322);
  static const Color darkSurface = Color(0xFF111E33);
  static const Color darkCard = Color(0xFF17253C);
  static const Color darkTextPrimary = Color(0xFFF1F6FF);
  static const Color darkTextSecondary = Color(0xFF9FB4D1);
  static const Color darkDivider = Color(0xFF263B5C);

  // Primary Blue Gradient Stops
  static const List<Color> primaryGradient = [
    Color(0xFF5DA4FF),
    Color(0xFF2F74F5),
    Color(0xFF1D4ED8),
  ];

  // Soft 3D Neumorphic Shadows (Light)
  static const List<BoxShadow> softShadow = [
    BoxShadow(
      color: Color(0xF2FFFFFF),
      offset: Offset(-5, -5),
      blurRadius: 14,
      spreadRadius: 0,
    ),
    BoxShadow(
      color: Color(0x4CAEC7E3),
      offset: Offset(6, 8),
      blurRadius: 18,
      spreadRadius: 0,
    ),
  ];

  static const List<BoxShadow> darkSoftShadow = [
    BoxShadow(
      color: Color(0x3D294166),
      offset: Offset(-4, -4),
      blurRadius: 12,
      spreadRadius: 0,
    ),
    BoxShadow(
      color: Color(0x70000000),
      offset: Offset(6, 8),
      blurRadius: 18,
      spreadRadius: 0,
    ),
  ];

  static const List<BoxShadow> glowShadow = [
    BoxShadow(
      color: Color(0x522F74F5),
      offset: Offset(0, 8),
      blurRadius: 22,
      spreadRadius: 0,
    ),
  ];
}
