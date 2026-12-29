import "package:al_furkan/src/screen/settings/widgets/widget_design_tokens.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:auto_size_text/auto_size_text.dart";
import "package:flutter/material.dart";

/// Daily Ayah + Translation / Tafsir home-screen widget (4x3).
class AyahStudyWidgetDesign extends StatelessWidget {
  static const Size canvasSize = Size(960, 680);

  final String ayahText;
  final String surahName;
  final String? translationText;
  final String? tafsirText;
  final String? translationSource;
  final String? tafsirSource;
  final String studyMode; // "translation" | "tafsir" | "both"
  final String fontFamily;
  final String themeId;
  final String styleId;
  final double fontSizeMultiplier;

  const AyahStudyWidgetDesign({
    super.key,
    required this.ayahText,
    required this.surahName,
    this.translationText,
    this.tafsirText,
    this.translationSource,
    this.tafsirSource,
    this.studyMode = "translation",
    this.fontFamily = "",
    required this.themeId,
    this.styleId = "ios_editorial",
    this.fontSizeMultiplier = 1.0,
  });

  String _modeLabel() {
    switch (studyMode) {
      case "tafsir":
        return UiL10n.tStatic("تفسير مختصر");
      case "both":
        return UiL10n.tStatic("ترجمة وتفسير");
      default:
        return UiL10n.tStatic("ترجمة ما جيان");
    }
  }

  @override
  Widget build(BuildContext context) {
    final preset = WidgetDesignTokens.themeById(themeId);
    final style = WidgetVisualStyle.fromId(styleId);
    final resolvedFontFamily =
        fontFamily.isEmpty ? "KFGQPC-Uthmanic-HAFS-Regular" : fontFamily;
    const textFallback = [
      "AmiriQuran-Regular",
      "KFGQPC-Uthmanic-HAFS-Regular",
    ];

    final hasTranslation =
        translationText != null && translationText!.trim().isNotEmpty;
    final hasTafsir = tafsirText != null && tafsirText!.trim().isNotEmpty;

    return WidgetCardShell(
      width: canvasSize.width,
      height: canvasSize.height,
      preset: preset,
      style: style,
      borderRadius: 42,
      padding: const EdgeInsets.fromLTRB(42, 32, 42, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Row(
            textDirection: UiL10n.rtlStatic(),
            children: [
              Icon(
                Icons.auto_stories_rounded,
                size: 24,
                color: preset.accentColor,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  surahName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: preset.surahColor,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: preset.accentSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  _modeLabel(),
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: preset.accentColor,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Upper Arabic Hero
          Expanded(
            flex: studyMode == "both" ? 4 : 5,
            child: Center(
              child: AutoSizeText(
                ayahText,
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                minFontSize: 24,
                maxFontSize: (56 * fontSizeMultiplier).clamp(24.0, 82.0),
                maxLines: studyMode == "both" ? 2 : 3,
                stepGranularity: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: preset.textColor,
                  fontFamily: resolvedFontFamily,
                  fontFamilyFallback: textFallback,
                  height: 1.75,
                  fontWeight: FontWeight.w400,
                  fontSize: (46.0 * fontSizeMultiplier).clamp(24.0, 82.0),
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Lower Nested Study Container
          Expanded(
            flex: studyMode == "both" ? 6 : 5,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 20),
              decoration: BoxDecoration(
                color: preset.surfaceColor,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(
                  color: preset.borderColor.withValues(
                    alpha: preset.isDark ? 0.14 : 0.12,
                  ),
                  width: 1.2,
                ),
              ),
              child: _buildStudyBody(
                preset: preset,
                hasTranslation: hasTranslation,
                hasTafsir: hasTafsir,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStudyBody({
    required WidgetThemePreset preset,
    required bool hasTranslation,
    required bool hasTafsir,
  }) {
    final fallbackHint =
        UiL10n.tStatic("اضغط لفتح التطبيق وعرض الترجمة والتفسير");
    final textDir = UiL10n.zhEnabled ? TextDirection.ltr : TextDirection.rtl;

    if (studyMode == "both") {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(
            flex: 4,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              textDirection: textDir,
              children: [
                _tagBadge(
                  label: UiL10n.zhEnabled ? "译" : UiL10n.tStatic("ترجمة"),
                  preset: preset,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    hasTranslation ? translationText! : fallbackHint,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textDirection: textDir,
                    textAlign: TextAlign.start,
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 22,
                      height: 1.45,
                      fontWeight: FontWeight.w600,
                      color: preset.textColor.withValues(alpha: 0.94),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Divider(
              height: 1,
              color: preset.surahColor.withValues(alpha: 0.25),
            ),
          ),
          Expanded(
            flex: 5,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              textDirection: textDir,
              children: [
                _tagBadge(
                  label: UiL10n.zhEnabled ? "注" : UiL10n.tStatic("تفسير"),
                  preset: preset,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    hasTafsir ? tafsirText! : fallbackHint,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    textDirection: textDir,
                    textAlign: TextAlign.start,
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 20,
                      height: 1.45,
                      fontWeight: FontWeight.w400,
                      color: preset.surahColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final isTafsir = studyMode == "tafsir";
    final bodyText = isTafsir
        ? (hasTafsir
            ? tafsirText!
            : (hasTranslation ? translationText! : fallbackHint))
        : (hasTranslation
            ? translationText!
            : (hasTafsir ? tafsirText! : fallbackHint));
    final sourceLabel = isTafsir
        ? (tafsirSource?.trim().isNotEmpty == true
            ? tafsirSource!
            : UiL10n.tStatic("تفسير مختصر"))
        : (translationSource?.trim().isNotEmpty == true
            ? translationSource!
            : UiL10n.tStatic("ترجمة ما جيان"));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              bodyText,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              textDirection: textDir,
              textAlign: TextAlign.start,
              style: TextStyle(
                fontFamily: "NotoSans",
                fontSize: 25,
                height: 1.5,
                fontWeight: isTafsir ? FontWeight.w500 : FontWeight.w600,
                color: preset.textColor.withValues(alpha: 0.94),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          textDirection: textDir,
          children: [
            Container(
              width: 24,
              height: 3,
              decoration: BoxDecoration(
                color: preset.accentColor.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                sourceLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: textDir,
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: preset.surahColor.withValues(alpha: 0.9),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _tagBadge({
    required String label,
    required WidgetThemePreset preset,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: preset.accentSoft,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: "NotoSans",
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: preset.accentColor,
        ),
      ),
    );
  }
}
