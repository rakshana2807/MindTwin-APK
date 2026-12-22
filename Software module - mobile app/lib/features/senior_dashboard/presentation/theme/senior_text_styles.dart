import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'senior_colors.dart';

class SeniorTextStyles {
  static TextStyle heading(double size, {Color color = SeniorColors.primaryText}) =>
      GoogleFonts.lexend(
        fontSize: size,
        fontWeight: FontWeight.w700,
        color: color,
        height: 1.25,
      );

  static TextStyle title(double size, {Color color = SeniorColors.primaryText}) =>
      GoogleFonts.lexend(
        fontSize: size,
        fontWeight: FontWeight.w600,
        color: color,
        height: 1.3,
      );

  static TextStyle body(double size,
          {Color color = SeniorColors.secondaryText,
          FontWeight weight = FontWeight.w500}) =>
      GoogleFonts.lexend(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: 1.45,
      );

  static TextStyle label(double size,
          {Color color = SeniorColors.primaryOrange}) =>
      GoogleFonts.lexend(
        fontSize: size,
        fontWeight: FontWeight.w600,
        color: color,
      );
}
