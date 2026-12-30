import 'package:flutter/material.dart';

/// Shared calm, high-damping motion tokens for 《古兰经诵读》.
///
/// Mirrors Material 3 Expressive spatial vs. effects separation and
/// Apple Fluid Interfaces reduced-motion accessibility, without adding
/// any external animation dependencies.
class AppMotion {
  AppMotion._();

  // ── Durations ─────────────────────────────────────────────────────────────
  static const Duration stateChange = Duration(milliseconds: 140);
  static const Duration effectsFast = Duration(milliseconds: 160);
  static const Duration effectsDefault = Duration(milliseconds: 240);
  static const Duration spatialFast = Duration(milliseconds: 220);
  static const Duration spatialDefault = Duration(milliseconds: 300);
  static const Duration spatialSlow = Duration(milliseconds: 420);
  static const Duration arcSweep = Duration(milliseconds: 650);

  // ── Curves ────────────────────────────────────────────────────────────────
  static const Curve spatialCurve = Curves.easeOutCubic;
  static const Curve spatialEnter = Cubic(0.2, 0.0, 0.0, 1.0);
  static const Curve spatialExit = Cubic(0.3, 0.0, 1.0, 1.0);
  static const Curve effectsCurve = Curves.easeOut;
  static const Curve arcCurve = Curves.easeOutQuart;

  // ── High-damping calm springs (minimal overshoot) ─────────────────────────
  static const SpringDescription springSnappy = SpringDescription(
    mass: 1.0,
    stiffness: 320.0,
    damping: 32.0,
  );

  static const SpringDescription springGentle = SpringDescription(
    mass: 1.0,
    stiffness: 200.0,
    damping: 26.0,
  );

  // ── Accessibility helpers ─────────────────────────────────────────────────
  static bool reduceMotion(BuildContext context) {
    return MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  static Duration duration(BuildContext context, Duration normal) {
    return reduceMotion(context) ? Duration.zero : normal;
  }

  static Curve curve(BuildContext context, Curve normal) {
    return reduceMotion(context) ? Curves.linear : normal;
  }
}
