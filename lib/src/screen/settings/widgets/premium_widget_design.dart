import "package:al_furkan/src/screen/settings/widgets/widget_design_tokens.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:auto_size_text/auto_size_text.dart";
import "package:flutter/material.dart";

export "package:al_furkan/src/screen/settings/widgets/widget_design_tokens.dart"
    show WidgetThemePreset, WidgetVisualStyle, WidgetDesignTokens;

/// Daily Ayah / Zekr home-screen widget (4x2).
class PremiumWidgetDesign extends StatelessWidget {
  static const Size canvasSize = Size(960, 480);

  final String ayahText;
  final String surahName;
  final String fontFamily;
  final String themeId;
  final String styleId;
  final String contentType; // "quran" or "azkar"
  final double fontSizeMultiplier;
  final String? hijriDate;

  const PremiumWidgetDesign({
    super.key,
    required this.ayahText,
    required this.surahName,
    required this.fontFamily,
    required this.themeId,
    this.styleId = "ios_editorial",
    this.contentType = "quran",
    this.fontSizeMultiplier = 1.0,
    this.hijriDate,
  });

  static List<WidgetThemePreset> get availableThemes =>
      WidgetDesignTokens.availableThemes;

  static WidgetThemePreset themeById(String id) =>
      WidgetDesignTokens.themeById(id);

  @override
  Widget build(BuildContext context) {
    final preset = WidgetDesignTokens.themeById(themeId);
    final style = WidgetVisualStyle.fromId(styleId);
    final isQuran = contentType == "quran";
    final resolvedFontFamily = fontFamily.isEmpty
        ? (isQuran ? "KFGQPC-Uthmanic-HAFS-Regular" : "NotoSans")
        : fontFamily;
    const textFallback = [
      "AmiriQuran-Regular",
      "KFGQPC-Uthmanic-HAFS-Regular",
    ];
    final eyebrow = UiL10n.tStatic(isQuran ? "الآية اليومية" : "الذكر اليومي");
    final hasHijri = hijriDate != null && hijriDate!.trim().isNotEmpty;

    return WidgetCardShell(
      width: canvasSize.width,
      height: canvasSize.height,
      preset: preset,
      style: style,
      borderRadius: 42,
      padding: const EdgeInsets.symmetric(horizontal: 46, vertical: 34),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Header Row
          Row(
            textDirection: UiL10n.rtlStatic(),
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: preset.accentSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  textDirection: UiL10n.rtlStatic(),
                  children: [
                    Icon(
                      isQuran
                          ? Icons.menu_book_rounded
                          : Icons.auto_awesome_rounded,
                      size: 20,
                      color: preset.accentColor,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      eyebrow,
                      style: TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: preset.accentColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: preset.surfaceColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      surahName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: preset.surahColor,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Center Hero Arabic Text
          Expanded(
            child: Center(
              child: AutoSizeText(
                ayahText,
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                minFontSize: 26,
                maxFontSize: (66 * fontSizeMultiplier).clamp(26.0, 96.0),
                maxLines: 3,
                stepGranularity: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: preset.textColor,
                  fontFamily: resolvedFontFamily,
                  fontFamilyFallback: textFallback,
                  height: isQuran ? 1.85 : 1.55,
                  fontWeight: isQuran ? FontWeight.w400 : FontWeight.w700,
                  fontSize: ((isQuran ? 50.0 : 44.0) * fontSizeMultiplier)
                      .clamp(26.0, 96.0),
                ),
              ),
            ),
          ),

          const SizedBox(height: 14),

          // Subtle Footer
          Row(
            textDirection: UiL10n.rtlStatic(),
            children: [
              Container(
                width: 48,
                height: 3.5,
                decoration: BoxDecoration(
                  color: preset.accentColor.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(width: 12),
              if (hasHijri)
                Expanded(
                  child: Text(
                    hijriDate!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 18,
                      fontWeight: FontWeight.w500,
                      color: preset.surahColor.withValues(alpha: 0.85),
                    ),
                  ),
                )
              else
                const Spacer(),
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: preset.accentColor.withValues(alpha: 0.55),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
