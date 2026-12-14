import 'package:flutter/material.dart';

/// Design tokens for CreatorLENS (Section 10).
/// Minimal, cinematic, dark-first palette with 4pt spacing grid.
abstract final class CreatorColors {
  static const Color background = Color(0xFF000000);
  static const Color surface = Color(0xFF0B0B0F);
  static const Color elevated = Color(0xFF14141A);
  static const Color border = Color(0xFF23232C);

  static const Color textPrimary = Color(0xFFF5F5F7);
  static const Color textSecondary = Color(0xFF9A9AA5);

  static const Color accent = Color(0xFF8B5CF6);
  static const Color accentActive = Color(0xFFA78BFA);

  static const Color recordRed = Color(0xFFFF3B30);
  static const Color warningAmber = Color(0xFFFFB020);
  static const Color successGreen = Color(0xFF34C759);
}

abstract final class CreatorSpacing {
  static const double s4 = 4.0;
  static const double s8 = 8.0;
  static const double s12 = 12.0;
  static const double s16 = 16.0;
  static const double s24 = 24.0;
  static const double s32 = 32.0;

  static const double cardRadius = 12.0;
  static const double pillRadius = 999.0;
  static const double minTouchTarget = 48.0;
}

abstract final class CreatorMotion {
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration standard = Duration(milliseconds: 220);
  static const Curve curve = Curves.easeOut;
}

abstract final class CreatorTypography {
  static const TextStyle caption = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    color: CreatorColors.textSecondary,
    letterSpacing: 0.2,
  );

  static const TextStyle bodySmall = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: CreatorColors.textPrimary,
  );

  static const TextStyle body = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: CreatorColors.textPrimary,
  );

  static const TextStyle title = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w600,
    color: CreatorColors.textPrimary,
  );

  static const TextStyle heading = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w600,
    color: CreatorColors.textPrimary,
    letterSpacing: -0.2,
  );

  static const TextStyle display = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    color: CreatorColors.textPrimary,
    letterSpacing: -0.4,
  );

  static TextStyle mono({
    double size = 13,
    FontWeight weight = FontWeight.w600,
    Color color = CreatorColors.textPrimary,
  }) {
    return TextStyle(
      fontFamily: 'monospace',
      fontFeatures: const [FontFeature.tabularFigures()],
      fontSize: size,
      fontWeight: weight,
      color: color,
    );
  }
}
