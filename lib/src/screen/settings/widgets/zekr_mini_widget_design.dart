import "package:al_furkan/src/screen/settings/widgets/widget_design_tokens.dart";
import "package:auto_size_text/auto_size_text.dart";
import "package:flutter/material.dart";

/// Compact mini Zekr / Ayah home-screen & lock-screen widget (2x1).
class ZekrMiniWidgetDesign extends StatelessWidget {
  static const Size canvasSize = Size(480, 220);

  final String zekrText;
  final String reference;
  final String fontFamily;
  final String themeId;
  final String styleId;
  final bool? isDark;
  final double fontSizeMultiplier;

  const ZekrMiniWidgetDesign({
    super.key,
    required this.zekrText,
    required this.reference,
    required this.fontFamily,
    required this.themeId,
    this.styleId = "ios_editorial",
    this.isDark,
    this.fontSizeMultiplier = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    final preset = WidgetDesignTokens.themeById(themeId);
    final style = WidgetVisualStyle.fromId(styleId);
    final resolvedFontFamily = fontFamily.isEmpty ? "NotoSans" : fontFamily;

    return WidgetCardShell(
      width: canvasSize.width,
      height: canvasSize.height,
      preset: preset,
      style: style,
      borderRadius: 34,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: Row(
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
                      maxFontSize: (38 * fontSizeMultiplier).clamp(16.0, 62.0),
                      maxLines: 3,
                      stepGranularity: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: preset.textColor,
                        fontFamily: resolvedFontFamily,
                        fontFamilyFallback: const [
                          "AmiriQuran-Regular",
                          "KFGQPC-Uthmanic-HAFS-Regular",
                        ],
                        height: 1.5,
                        fontWeight: FontWeight.w700,
                        fontSize: (30.0 * fontSizeMultiplier).clamp(16.0, 62.0),
                      ),
                    ),
                  ),
                ),
                if (reference.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    reference,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: preset.surahColor,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      fontFamily: "NotoSans",
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
