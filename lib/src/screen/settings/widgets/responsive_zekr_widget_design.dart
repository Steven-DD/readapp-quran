import "package:al_furkan/src/screen/settings/widgets/widget_design_tokens.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:auto_size_text/auto_size_text.dart";
import "package:flutter/material.dart";

/// Responsive multi-size Daily Zekr home-screen widget.
/// Reflows cleanly across `1×1`, `2×1`, and `2×2`.
class ResponsiveZekrWidgetDesign extends StatelessWidget {
  final WidgetSizeBucket bucket;
  final String themeId;
  final String styleId;
  final bool? systemDark;
  final bool fullBleed;
  final bool translucent;
  final bool phaseGlow;
  final String? currentPrayerKey;

  final String zekrText;
  final String? translationText;
  final String reference;
  final String countLabel;
  final String fontFamily;
  final double fontSizeMultiplier;

  const ResponsiveZekrWidgetDesign({
    super.key,
    required this.bucket,
    required this.themeId,
    this.styleId = "ios_editorial",
    this.systemDark,
    this.fullBleed = false,
    this.translucent = false,
    this.phaseGlow = true,
    this.currentPrayerKey,
    required this.zekrText,
    this.translationText,
    required this.reference,
    this.countLabel = "",
    this.fontFamily = "",
    this.fontSizeMultiplier = 1.0,
  });

  static const List<String> _fallbackFonts = [
    "AmiriQuran-Regular",
    "KFGQPC-Uthmanic-HAFS-Regular",
  ];

  @override
  Widget build(BuildContext context) {
    final preset = WidgetDesignTokens.resolveTheme(
      themeId,
      systemDark: systemDark ?? false,
    );
    final style = WidgetVisualStyle.fromId(styleId);
    final size = bucket.canvasSize;
    final resolvedFont = fontFamily.isEmpty ? "NotoSans" : fontFamily;

    final double outerRadius;
    final EdgeInsets padding;
    switch (bucket) {
      case WidgetSizeBucket.s1x1:
        outerRadius = 38;
        padding = const EdgeInsets.all(22);
      case WidgetSizeBucket.s2x1:
        outerRadius = 32;
        padding = const EdgeInsets.symmetric(horizontal: 22, vertical: 18);
      default:
        outerRadius = 44;
        padding = const EdgeInsets.all(28);
    }

    return WidgetCardShell(
      width: size.width,
      height: size.height,
      preset: preset,
      style: style,
      borderRadius: outerRadius,
      padding: padding,
      fullBleed: fullBleed,
      translucent: translucent,
      phaseGlow: phaseGlow,
      currentPrayerKey: currentPrayerKey,
      child: switch (bucket) {
        WidgetSizeBucket.s1x1 => _build1x1(preset, resolvedFont),
        WidgetSizeBucket.s2x1 => _build2x1(preset, resolvedFont),
        _ => _build2x2(preset, resolvedFont),
      },
    );
  }

  Widget _build1x1(WidgetThemePreset preset, String resolvedFont) {
    final badge = countLabel.trim().isNotEmpty
        ? countLabel.trim()
        : (UiL10n.zhEnabled ? "每日赞词" : "ذكر");
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Center(
            child: AutoSizeText(
              zekrText,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              minFontSize: 18,
              maxFontSize: (34 * fontSizeMultiplier).clamp(18.0, 48.0),
              maxLines: 3,
              stepGranularity: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: preset.textColor,
                fontFamily: resolvedFont,
                fontFamilyFallback: _fallbackFonts,
                height: 1.48,
                fontWeight: FontWeight.w700,
                fontSize: (26 * fontSizeMultiplier).clamp(18.0, 48.0),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            decoration: BoxDecoration(
              color: preset.accentSoft,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              badge,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: "NotoSans",
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: preset.accentColor,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _build2x1(WidgetThemePreset preset, String resolvedFont) {
    return Row(
      children: [
        Container(
          width: 5,
          decoration: BoxDecoration(
            color: preset.accentColor.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Center(
                  child: AutoSizeText(
                    zekrText,
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    minFontSize: 16,
                    maxFontSize: (36 * fontSizeMultiplier).clamp(16.0, 56.0),
                    maxLines: 2,
                    stepGranularity: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: preset.textColor,
                      fontFamily: resolvedFont,
                      fontFamilyFallback: _fallbackFonts,
                      height: 1.5,
                      fontWeight: FontWeight.w700,
                      fontSize: (28 * fontSizeMultiplier).clamp(16.0, 56.0),
                    ),
                  ),
                ),
              ),
              if (reference.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  reference,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: preset.surahColor,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _build2x2(WidgetThemePreset preset, String resolvedFont) {
    final hasTrans =
        translationText != null && translationText!.trim().isNotEmpty;
    final footerText = <String>[
      if (reference.trim().isNotEmpty) reference.trim(),
      if (countLabel.trim().isNotEmpty) countLabel.trim(),
    ].join(" · ");

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: hasTrans ? 5 : 10,
          child: Center(
            child: AutoSizeText(
              zekrText,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              minFontSize: 20,
              maxFontSize: (46 * fontSizeMultiplier).clamp(20.0, 68.0),
              maxLines: hasTrans ? 3 : 4,
              stepGranularity: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: preset.textColor,
                fontFamily: resolvedFont,
                fontFamilyFallback: _fallbackFonts,
                height: 1.55,
                fontWeight: FontWeight.w700,
                fontSize: (34 * fontSizeMultiplier).clamp(20.0, 68.0),
              ),
            ),
          ),
        ),
        if (hasTrans) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Divider(
              height: 1,
              color: preset.surahColor.withValues(
                alpha: preset.isDark ? 0.22 : 0.16,
              ),
            ),
          ),
          Expanded(
            flex: 4,
            child: Center(
              child: Text(
                translationText!.trim(),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                textDirection:
                    UiL10n.zhEnabled ? TextDirection.ltr : TextDirection.rtl,
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 21,
                  height: 1.45,
                  fontWeight: FontWeight.w500,
                  color: preset.textColor.withValues(alpha: 0.88),
                ),
              ),
            ),
          ),
        ],
        if (footerText.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            footerText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: "NotoSans",
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: preset.surahColor,
            ),
          ),
        ],
      ],
    );
  }
}
