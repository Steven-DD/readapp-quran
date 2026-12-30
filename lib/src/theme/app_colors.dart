import 'package:flutter/material.dart';

/// ReadApp Quran Color System — Literary Editorial & Quiet Minimalism
/// Aligned with Stitch `DESIGN.md`:
/// - Light: Warm Paper (`#FFF9EF`) + Calm Sage Green (`#244636`) + Ochre Gold (`#78591E`)
/// - Dark: Deep Warm Obsidian (`#15130E`) + Soft Sage (`#A9CFB9`) + Warm Gold (`#E9C17B`)
class AppColors {
  AppColors._();

  // ── LIGHT MODE — Warm Paper & Calm Sage ──

  static const Color lightBackground = Color(0xFFFFF9EF);
  static const Color lightBackgroundSecondary = Color(0xFFF9F3E9);
  static const Color lightSurface = Color(0xFFF9F3E9);
  static const Color lightSurfaceSecondary = Color(0xFFF3EDE3);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightElevated = Color(0xFFEEE7DE);

  static const Color lightPrimary = Color(0xFF244636);
  static const Color lightPrimaryHover = Color(0xFF1B3629);
  static const Color lightPrimaryLight = Color(0xFFE6F0EA);
  static const Color lightPrimaryContainer = Color(0xFFD2E5DA);
  static const Color lightSecondary = Color(0xFF78591E);
  static const Color lightSecondaryContainer = Color(0xFFF7E7C4);

  static const Color lightAyahHighlight = Color(0xFFEFE4CE);
  static const Color lightAudioPlayerBg = Color(0xFFF3EDE3);

  static const Color lightTextMain = Color(0xFF1D1B16);
  static const Color lightTextSecondary = Color(0xFF414944);
  static const Color lightTextMuted = Color(0xFF6B7069);

  static const Color lightBorder = Color(0xFFE2DDD3);
  static const Color lightBorderSubtle = Color(0xFFEDE7DC);
  static const Color lightOutlineVariant = Color(0xFFDCD6CC);

  // ── DARK MODE — Deep Warm Obsidian & Soft Sage / Warm Gold ──

  static const Color darkBackground = Color(0xFF15130E);
  static const Color darkBackgroundSecondary = Color(0xFF100E0A);
  static const Color darkSurface = Color(0xFF1D1A14);
  static const Color darkSurfaceSecondary = Color(0xFF26221B);
  static const Color darkCard = Color(0xFF221F19);
  static const Color darkElevated = Color(0xFF2C2821);

  static const Color darkPrimary = Color(0xFFA9CFB9);
  static const Color darkPrimaryHover = Color(0xFFBCDCC9);
  static const Color darkPrimaryLight = Color(0xFF24342B);
  static const Color darkPrimaryContainer = Color(0xFF2D4538);
  static const Color darkSecondary = Color(0xFFE9C17B);
  static const Color darkSecondaryContainer = Color(0xFF3A2F1C);

  static const Color darkAyahHighlight = Color(0xFF2B3A31);
  static const Color darkAudioPlayerBg = Color(0xFF221F19);

  static const Color darkTextMain = Color(0xFFF1ECE4);
  static const Color darkTextSecondary = Color(0xFFC6BFA9);
  static const Color darkTextMuted = Color(0xFF8C857A);

  static const Color darkBorder = Color(0xFF363128);
  static const Color darkBorderSubtle = Color(0xFF26221B);
  static const Color darkOutlineVariant = Color(0xFF3A352C);

  // ── SHARED — Semantic Colors ──

  static const Color error = Color(0xFFBA1A1A);
  static const Color errorDark = Color(0xFFFFB4AB);
  static const Color success = Color(0xFF1E8449);
  static const Color successDark = Color(0xFF27AE60);
  static const Color warning = Color(0xFFB7950B);
  static const Color warningDark = Color(0xFFD4AC0D);
}
