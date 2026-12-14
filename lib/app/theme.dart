import 'package:flutter/material.dart';
import '../core/design_system/tokens.dart';

ThemeData buildCreatorTheme() {
  const colorScheme = ColorScheme.dark(
    surface: CreatorColors.surface,
    primary: CreatorColors.accent,
    secondary: CreatorColors.accentActive,
    error: CreatorColors.recordRed,
    onSurface: CreatorColors.textPrimary,
    onPrimary: CreatorColors.textPrimary,
    outline: CreatorColors.border,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: CreatorColors.background,
    cardColor: CreatorColors.surface,
    dividerColor: CreatorColors.border,
    appBarTheme: const AppBarTheme(
      backgroundColor: CreatorColors.background,
      foregroundColor: CreatorColors.textPrimary,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: CreatorTypography.title,
    ),
    textTheme: const TextTheme(
      displaySmall: CreatorTypography.display,
      headlineSmall: CreatorTypography.heading,
      titleMedium: CreatorTypography.title,
      bodyLarge: CreatorTypography.body,
      bodyMedium: CreatorTypography.bodySmall,
      labelSmall: CreatorTypography.caption,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: CreatorColors.accent,
        foregroundColor: CreatorColors.textPrimary,
        minimumSize: const Size(
          CreatorSpacing.minTouchTarget,
          CreatorSpacing.minTouchTarget,
        ),
        shape: const StadiumBorder(),
        textStyle: CreatorTypography.body.copyWith(fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: CreatorColors.textPrimary,
        side: const BorderSide(color: CreatorColors.border),
        minimumSize: const Size(
          CreatorSpacing.minTouchTarget,
          CreatorSpacing.minTouchTarget,
        ),
        shape: const StadiumBorder(),
        textStyle: CreatorTypography.body.copyWith(fontWeight: FontWeight.w500),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: CreatorColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(CreatorSpacing.cardRadius),
        ),
      ),
    ),
  );
}
