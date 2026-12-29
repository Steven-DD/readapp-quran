import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";

/// Visual style language for home-screen widgets:
/// - [iosEditorial]: Apple WidgetKit HIG inspired gradient card + subtle glow + hairline border.
/// - [materialYou]: Google Material 3 Glance inspired tonal surface + soft geometric shape.
/// - [classicMushaf]: Traditional Quranic double-hairline frame with delicate corner brackets.
enum WidgetVisualStyle {
  iosEditorial("ios_editorial"),
  materialYou("material_you"),
  classicMushaf("classic_mushaf");

  const WidgetVisualStyle(this.id);

  final String id;

  static WidgetVisualStyle fromId(String? id) {
    for (final style in WidgetVisualStyle.values) {
      if (style.id == id) return style;
    }
    return WidgetVisualStyle.iosEditorial;
  }

  String get localizedLabel {
    switch (this) {
      case WidgetVisualStyle.iosEditorial:
        return UiL10n.tStatic("بسيط (iOS)");
      case WidgetVisualStyle.materialYou:
        return UiL10n.tStatic("ماتيريال (Google M3)");
      case WidgetVisualStyle.classicMushaf:
        return UiL10n.tStatic("إطار مصحف كلاسيكي");
    }
  }
}

class WidgetThemePreset {
  final String id;
  final String nameKey;
  final bool isDark;
  final Color backgroundColor;
  final Color gradientEnd;
  final Color surfaceColor;
  final Color textColor;
  final Color surahColor;
  final Color borderColor;
  final Color accentColor;
  final Color accentSoft;

  const WidgetThemePreset({
    required this.id,
    required this.nameKey,
    required this.isDark,
    required this.backgroundColor,
    required this.gradientEnd,
    required this.surfaceColor,
    required this.textColor,
    required this.surahColor,
    required this.borderColor,
    required this.accentColor,
    required this.accentSoft,
  });

  /// Dynamically localized so background isolates and language switches
  /// always display the active locale.
  String get name => UiL10n.tStatic(nameKey);
}

class WidgetDesignTokens {
  WidgetDesignTokens._();

  static const List<WidgetThemePreset> availableThemes = [
    WidgetThemePreset(
      id: "graphite_glass",
      nameKey: "زجاج جرافيتي",
      isDark: true,
      backgroundColor: Color(0xFF1F2227),
      gradientEnd: Color(0xFF121417),
      surfaceColor: Color(0x14FFFFFF),
      textColor: Color(0xFFECE6DF),
      surahColor: Color(0xFFA6A9B0),
      borderColor: Color(0x2EFFFFFF),
      accentColor: Color(0xFFD8C3A5),
      accentSoft: Color(0x24D8C3A5),
    ),
    WidgetThemePreset(
      id: "midnight_ocean",
      nameKey: "أعماق المحيط",
      isDark: true,
      backgroundColor: Color(0xFF0F1B33),
      gradientEnd: Color(0xFF080F1E),
      surfaceColor: Color(0x17FFFFFF),
      textColor: Color(0xFFF8FAFC),
      surahColor: Color(0xFF94A3B8),
      borderColor: Color(0x2638BDF8),
      accentColor: Color(0xFF38BDF8),
      accentSoft: Color(0x2938BDF8),
    ),
    WidgetThemePreset(
      id: "graphite_glass_v2",
      nameKey: "ليلي زجاجي",
      isDark: true,
      backgroundColor: Color(0xFF18181B),
      gradientEnd: Color(0xFF09090B),
      surfaceColor: Color(0x14FFFFFF),
      textColor: Color(0xFFFAFAFA),
      surahColor: Color(0xFFA1A1AA),
      borderColor: Color(0x24FFFFFF),
      accentColor: Color(0xFFE4E4E7),
      accentSoft: Color(0x1FFFFFFF),
    ),
    WidgetThemePreset(
      id: "desert_sand",
      nameKey: "رمال صحراوية",
      isDark: false,
      backgroundColor: Color(0xFFFAF3E8),
      gradientEnd: Color(0xFFEDE0CE),
      surfaceColor: Color(0xB8FFFFFF),
      textColor: Color(0xFF3C3328),
      surahColor: Color(0xFF817564),
      borderColor: Color(0x245A4B3C),
      accentColor: Color(0xFF4F6D5E),
      accentSoft: Color(0x1F4F6D5E),
    ),
    WidgetThemePreset(
      id: "emerald_breeze",
      nameKey: "زمرد نقي",
      isDark: true,
      backgroundColor: Color(0xFF075942),
      gradientEnd: Color(0xFF042E24),
      surfaceColor: Color(0x1CFFFFFF),
      textColor: Color(0xFFECFDF5),
      surahColor: Color(0xFF7BE7BD),
      borderColor: Color(0x3034D399),
      accentColor: Color(0xFF34D399),
      accentSoft: Color(0x2934D399),
    ),
    WidgetThemePreset(
      id: "ruby_sunset",
      nameKey: "غروب ياقوتي",
      isDark: true,
      backgroundColor: Color(0xFF5A1116),
      gradientEnd: Color(0xFF2B070A),
      surfaceColor: Color(0x1AFFFFFF),
      textColor: Color(0xFFFEF2F2),
      surahColor: Color(0xFFFCA5A5),
      borderColor: Color(0x2EF87171),
      accentColor: Color(0xFFFB7185),
      accentSoft: Color(0x29FB7185),
    ),
    WidgetThemePreset(
      id: "sapphire_glow",
      nameKey: "وهج الياقوت الأزرق",
      isDark: true,
      backgroundColor: Color(0xFF1A2D6B),
      gradientEnd: Color(0xFF0E173A),
      surfaceColor: Color(0x1AFFFFFF),
      textColor: Color(0xFFEFF6FF),
      surahColor: Color(0xFF93C5FD),
      borderColor: Color(0x2E60A5FA),
      accentColor: Color(0xFF60A5FA),
      accentSoft: Color(0x2960A5FA),
    ),
    WidgetThemePreset(
      id: "amethyst_night",
      nameKey: "ليالي الجمشت",
      isDark: true,
      backgroundColor: Color(0xFF431173),
      gradientEnd: Color(0xFF20063B),
      surfaceColor: Color(0x1AFFFFFF),
      textColor: Color(0xFFFAF5FF),
      surahColor: Color(0xFFD8B4FE),
      borderColor: Color(0x2EC084FC),
      accentColor: Color(0xFFC084FC),
      accentSoft: Color(0x29C084FC),
    ),
    WidgetThemePreset(
      id: "coffee_mocha",
      nameKey: "موكا دافئة",
      isDark: false,
      backgroundColor: Color(0xFFFFF8F1),
      gradientEnd: Color(0xFFF7E5D3),
      surfaceColor: Color(0xB8FFFFFF),
      textColor: Color(0xFF431A09),
      surahColor: Color(0xFF9A441F),
      borderColor: Color(0x249A441F),
      accentColor: Color(0xFFD95D1E),
      accentSoft: Color(0x1DD95D1E),
    ),
    WidgetThemePreset(
      id: "light_crystal",
      nameKey: "بلور نقي",
      isDark: false,
      backgroundColor: Color(0xFFFFFFFF),
      gradientEnd: Color(0xFFF3F4F6),
      surfaceColor: Color(0xFFF5F7F8),
      textColor: Color(0xFF18181B),
      surahColor: Color(0xFF6B7280),
      borderColor: Color(0x1F18181B),
      accentColor: Color(0xFF1F7A5D),
      accentSoft: Color(0x1A1F7A5D),
    ),
    WidgetThemePreset(
      id: "mystic_forest",
      nameKey: "غابة صوفية",
      isDark: true,
      backgroundColor: Color(0xFF165B33),
      gradientEnd: Color(0xFF0A2E19),
      surfaceColor: Color(0x1CFFFFFF),
      textColor: Color(0xFFF0FDF4),
      surahColor: Color(0xFF86EFAC),
      borderColor: Color(0x2E4ADE80),
      accentColor: Color(0xFF4ADE80),
      accentSoft: Color(0x294ADE80),
    ),
    WidgetThemePreset(
      id: "olive_grove",
      nameKey: "بستان زيتون",
      isDark: false,
      backgroundColor: Color(0xFFF5F8F4),
      gradientEnd: Color(0xFFE4ECE2),
      surfaceColor: Color(0xB8FFFFFF),
      textColor: Color(0xFF253027),
      surahColor: Color(0xFF63786B),
      borderColor: Color(0x244B6355),
      accentColor: Color(0xFF3E6B52),
      accentSoft: Color(0x1E3E6B52),
    ),
  ];

  static WidgetThemePreset themeById(String? id) {
    if (id == null || id.isEmpty) return availableThemes[1];
    return availableThemes.firstWhere(
      (preset) => preset.id == id,
      orElse: () => availableThemes.first,
    );
  }
}

/// Shared visual container supporting iOS Editorial, Google Material 3,
/// and Classic Mushaf frames across all home-screen widgets.
class WidgetCardShell extends StatelessWidget {
  final double width;
  final double height;
  final WidgetThemePreset preset;
  final WidgetVisualStyle style;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final Widget child;

  const WidgetCardShell({
    super.key,
    required this.width,
    required this.height,
    required this.preset,
    required this.style,
    required this.borderRadius,
    required this.padding,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final isMaterial = style == WidgetVisualStyle.materialYou;
    final isClassic = style == WidgetVisualStyle.classicMushaf;

    return Container(
      width: width,
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: isMaterial ? preset.backgroundColor : null,
        gradient: isMaterial
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [preset.backgroundColor, preset.gradientEnd],
              ),
        borderRadius: BorderRadius.circular(borderRadius),
        border: isMaterial
            ? null
            : Border.all(
                color: preset.borderColor,
                width: isClassic ? 2.0 : 1.5,
              ),
      ),
      child: Stack(
        children: [
          if (style == WidgetVisualStyle.iosEditorial)
            Positioned(
              top: -height * 0.42,
              right: -width * 0.14,
              child: Container(
                width: width * 0.65,
                height: width * 0.65,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      preset.accentColor.withValues(
                        alpha: preset.isDark ? 0.14 : 0.10,
                      ),
                      preset.accentColor.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          if (style == WidgetVisualStyle.materialYou) ...[
            Positioned(
              bottom: -height * 0.35,
              right: -width * 0.12,
              child: Container(
                width: width * 0.56,
                height: width * 0.56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: preset.accentSoft,
                ),
              ),
            ),
            Positioned(
              top: -height * 0.28,
              left: -width * 0.10,
              child: Container(
                width: width * 0.34,
                height: width * 0.34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: preset.accentColor.withValues(
                    alpha: preset.isDark ? 0.07 : 0.06,
                  ),
                ),
              ),
            ),
          ],
          if (isClassic)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _ClassicMushafFramePainter(
                    color: preset.accentColor.withValues(
                      alpha: preset.isDark ? 0.42 : 0.35,
                    ),
                    borderRadius: (borderRadius - 12).clamp(8.0, 48.0),
                  ),
                ),
              ),
            ),
          Positioned.fill(
            child: Padding(
              padding: padding,
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

class _ClassicMushafFramePainter extends CustomPainter {
  final Color color;
  final double borderRadius;

  const _ClassicMushafFramePainter({
    required this.color,
    required this.borderRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final inset = 14.0;
    final rect = Rect.fromLTWH(
      inset,
      inset,
      size.width - inset * 2,
      size.height - inset * 2,
    );
    final borderPaint = Paint()
      ..color = color.withValues(alpha: color.a * 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(borderRadius)),
      borderPaint,
    );

    final cornerPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;

    final c = (size.shortestSide * 0.11).clamp(18.0, 38.0);
    final pad = inset + 8.0;

    // Top-left L bracket
    canvas.drawLine(Offset(pad, pad + c), Offset(pad, pad), cornerPaint);
    canvas.drawLine(Offset(pad, pad), Offset(pad + c, pad), cornerPaint);
    // Top-right L bracket
    canvas.drawLine(
      Offset(size.width - pad - c, pad),
      Offset(size.width - pad, pad),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(size.width - pad, pad),
      Offset(size.width - pad, pad + c),
      cornerPaint,
    );
    // Bottom-left L bracket
    canvas.drawLine(
      Offset(pad, size.height - pad - c),
      Offset(pad, size.height - pad),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(pad, size.height - pad),
      Offset(pad + c, size.height - pad),
      cornerPaint,
    );
    // Bottom-right L bracket
    canvas.drawLine(
      Offset(size.width - pad - c, size.height - pad),
      Offset(size.width - pad, size.height - pad),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(size.width - pad, size.height - pad - c),
      Offset(size.width - pad, size.height - pad),
      cornerPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ClassicMushafFramePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.borderRadius != borderRadius;
}

/// Maps canonical prayer keys to phase icons for prayer widgets.
IconData widgetPrayerPhaseIcon(String key) {
  switch (key) {
    case "fajr":
      return Icons.wb_twilight_rounded;
    case "sunrise":
      return Icons.wb_sunny_outlined;
    case "dhuhr":
      return Icons.wb_sunny_rounded;
    case "asr":
      return Icons.wb_cloudy_rounded;
    case "maghrib":
      return Icons.nights_stay_outlined;
    case "isha":
      return Icons.dark_mode_rounded;
    default:
      return Icons.access_time_rounded;
  }
}

/// Formats remaining minutes until next prayer using localized static strings.
String formatWidgetRemainingTime(int? remainingMinutes) {
  if (remainingMinutes == null) return "";
  if (remainingMinutes <= 0) {
    return UiL10n.tStatic("حان الوقت تقريباً");
  }
  final hours = remainingMinutes ~/ 60;
  final mins = remainingMinutes % 60;
  if (hours > 0) {
    return UiL10n.fmtStatic(
      "بعد {h} س و{m} د",
      {"h": hours, "m": mins},
    );
  }
  return UiL10n.fmtStatic("بعد {m} دقيقة", {"m": mins});
}
