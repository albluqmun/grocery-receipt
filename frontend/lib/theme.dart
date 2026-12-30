import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Colours of the logo and their companions. Each logo colour has one job: navy for the
/// header, text and chart line; blue for what can be tapped; orange for a price rise and
/// green for a fall.
abstract final class AppColors {
  static const navy = Color(0xFF182538);
  static const blue = Color(0xFF1E56F2);
  static const rise = Color(0xFFFFA41B);
  static const riseTint = Color(0xFFFFF1DC);
  static const riseText = Color(0xFF8A4A00);
  static const fall = Color(0xFF12B370);
  static const fallTint = Color(0xFFDFF5EB);
  static const fallText = Color(0xFF0A6B43);
  static const page = Color(0xFFEEF2F8);
  static const line = Color(0xFFE0E6EF);
  static const muted = Color(0xFF5B6779);
  static const selectedTint = Color(0xFFE1E9FE);
  static const selectedText = Color(0xFF1540B8);
}

final _buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));

final appTheme = ThemeData(
  colorScheme: ColorScheme.fromSeed(seedColor: AppColors.blue).copyWith(
    primary: AppColors.blue,
    onPrimary: Colors.white,
    surface: Colors.white,
    onSurface: AppColors.navy,
    onSurfaceVariant: AppColors.muted,
    surfaceContainerHighest: AppColors.page,
    outline: AppColors.muted,
    outlineVariant: AppColors.line,
    inverseSurface: AppColors.navy,
    onInverseSurface: Colors.white,
    secondaryContainer: AppColors.selectedTint, // selected period
    onSecondaryContainer: AppColors.selectedText,
  ),
  scaffoldBackgroundColor: AppColors.page,
  textTheme: const TextTheme(
    displaySmall: TextStyle(fontWeight: FontWeight.w700), // the big prices
    bodySmall: TextStyle(color: AppColors.muted),
  ),
  appBarTheme: const AppBarTheme(
    backgroundColor: AppColors.navy,
    foregroundColor: Colors.white,
    elevation: 0,
    scrolledUnderElevation: 0,
    // Without it the bar sets the browser's theme colour to transparent.
    systemOverlayStyle: SystemUiOverlayStyle(
      statusBarColor: AppColors.navy,
      statusBarBrightness: Brightness.dark,
      statusBarIconBrightness: Brightness.light,
    ),
  ),
  cardTheme: CardThemeData(
    color: Colors.white,
    elevation: 0,
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias, // the ink of the rows respects the corners
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: AppColors.line),
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(shape: _buttonShape),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      shape: _buttonShape,
      side: const BorderSide(color: AppColors.blue, width: 1.5),
      minimumSize: const Size(64, 44),
    ),
  ),
);
