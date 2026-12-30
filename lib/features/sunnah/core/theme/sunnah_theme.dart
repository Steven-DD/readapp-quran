import 'package:al_furkan/src/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// Unified Sunnah Theme — directly wired to the repository's Stitch
/// Warm Paper & Calm Sage design tokens in [AppColors].
class SunnahTheme {
  // ═══════════════════════════════════════════
  // COLORS (unified with AppColors)
  // ═══════════════════════════════════════════

  static const Color bgPrimary = AppColors.lightBackground;
  static const Color bgDark = AppColors.darkBackground;

  static const Color surface = AppColors.lightCard;
  static const Color surfaceDark = AppColors.darkCard;

  static const Color surfaceVariant = AppColors.lightSurface;
  static const Color surfaceVariantDark = AppColors.darkSurface;

  static const Color green = AppColors.lightPrimary;
  static const Color greenDark = AppColors.darkPrimary;
  static const Color greenLight = AppColors.lightPrimaryLight;

  static const Color gold = AppColors.lightSecondary;
  static const Color goldDark = AppColors.darkSecondary;
  static const Color goldLight = AppColors.lightSecondaryContainer;

  static const Color textPrimary = AppColors.lightTextMain;
  static const Color textPrimaryDark = AppColors.darkTextMain;
  static const Color textSecondary = AppColors.lightTextSecondary;
  static const Color textSecondaryDark = AppColors.darkTextSecondary;
  static const Color textMuted = AppColors.lightTextMuted;
  static const Color textMutedDark = AppColors.darkTextMuted;

  static const Color border = AppColors.lightBorder;
  static const Color borderDark = AppColors.darkBorder;
  static const Color borderLight = AppColors.lightBorderSubtle;

  // Semantic colors
  static const Color success = AppColors.success;
  static const Color successLight = Color(0xFFD1FAE5);
  static const Color warning = AppColors.warning;
  static const Color warningLight = Color(0xFFFEF3C7);
  static const Color error = AppColors.error;
  static const Color errorLight = Color(0xFFFEE2E2);
  static const Color info = Color(0xFF3B82F6);
  static const Color infoLight = Color(0xFFDBEAFE);

  // Badge colors
  static const Color badgeRukn = Color(0xFFB42318);
  static const Color badgeRuknLight = Color(0xFFFEE4E2);
  static const Color badgeSunnah = AppColors.lightSecondary;
  static const Color badgeSunnahLight = AppColors.lightSecondaryContainer;

  // ═══════════════════════════════════════════
  // DIMENSIONS (Editorial 18px / 0.8px hairline)
  // ═══════════════════════════════════════════

  static const double space4 = 4.0;
  static const double space8 = 8.0;
  static const double space12 = 12.0;
  static const double space16 = 16.0;
  static const double space20 = 20.0;
  static const double space24 = 24.0;
  static const double space32 = 32.0;
  static const double space40 = 40.0;

  static const double radiusSmall = 10.0;
  static const double radiusMedium = 14.0;
  static const double radiusLarge = 16.0;
  static const double radiusXLarge = 18.0;

  static const double borderThin = 0.6;
  static const double borderStandard = 0.8;
  static const double borderThick = 1.4;

  static const double touchTarget = 44.0;

  static const double iconSmall = 16.0;
  static const double iconMedium = 20.0;
  static const double iconLarge = 22.0;
  static const double iconXLarge = 24.0;

  static const int durationFast = 200;
  static const int durationNormal = 260;
  static const int durationSlow = 360;
  static const int durationStagger = 40;

  // ═══════════════════════════════════════════
  // MODE-AWARE HELPERS
  // ═══════════════════════════════════════════

  static Color getPrimaryColor(bool isDark) =>
      isDark ? AppColors.darkPrimary : AppColors.lightPrimary;

  static Color getGoldColor(bool isDark) =>
      isDark ? AppColors.darkSecondary : AppColors.lightSecondary;

  static Color getBgColor(bool isDark) =>
      isDark ? AppColors.darkBackground : AppColors.lightBackground;

  static Color getSurfaceColor(bool isDark) =>
      isDark ? AppColors.darkCard : AppColors.lightCard;

  static Color getSurfaceVariantColor(bool isDark) =>
      isDark ? AppColors.darkSurface : AppColors.lightSurface;

  static Color getTextPrimaryColor(bool isDark) =>
      isDark ? AppColors.darkTextMain : AppColors.lightTextMain;

  static Color getTextSecondaryColor(bool isDark) =>
      isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

  static Color getTextMutedColor(bool isDark) =>
      isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

  static Color getBorderColor(bool isDark) =>
      isDark ? AppColors.darkBorder : AppColors.lightBorder;
}
