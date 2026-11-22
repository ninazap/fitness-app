import 'package:flutter/material.dart';

class AppColors {
  static const primary = Color(0xFF7B2D3B);
  static const primaryLight = Color(0xFF9E4A5A);
  static const background = Color(0xFFF5F5F5);
  static const surface = Colors.white;
  static const textPrimary = Color(0xFF1A1A1A);
  static const textSecondary = Color(0xFF6B6B6B);
  static const chip = Color(0xFFF0E6E8);
  static const stroke = Color(0xFFE7E2E3);
  static const success = Color(0xFF2E7D5B);
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: false,
    primarySwatch: Colors.red,
    scaffoldBackgroundColor: AppColors.background,
    fontFamily: 'Roboto',
  );
  return base.copyWith(
    colorScheme: base.colorScheme.copyWith(primary: AppColors.primary),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: AppColors.textPrimary,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: AppColors.textPrimary,
        fontSize: 20,
        fontWeight: FontWeight.bold,
      ),
    ),
    sliderTheme: base.sliderTheme.copyWith(
      activeTrackColor: AppColors.primary,
      inactiveTrackColor: AppColors.chip,
      thumbColor: AppColors.primary,
      overlayColor: AppColors.primary.withValues(alpha: 0.12),
      valueIndicatorColor: AppColors.primary,
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.textPrimary,
    ),
    dividerTheme: const DividerThemeData(color: AppColors.stroke, thickness: 1),
  );
}

const h1 = TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppColors.textPrimary);
const h2 = TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.textPrimary);
const h3 = TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary);
const body = TextStyle(fontSize: 15, color: AppColors.textPrimary, height: 1.35);
const secondary = TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.3);
const caption = TextStyle(fontSize: 12, color: AppColors.textSecondary);

BoxDecoration cardDecoration({Color? color, double radius = 16}) => BoxDecoration(
      color: color ?? AppColors.surface,
      borderRadius: BorderRadius.circular(radius),
      boxShadow: const [
        BoxShadow(color: Color(0x0D000000), blurRadius: 10, offset: Offset(0, 4)),
      ],
    );

BoxDecoration softDecoration({Color? color, double radius = 12}) => BoxDecoration(
      color: color ?? AppColors.chip,
      borderRadius: BorderRadius.circular(radius),
    );
