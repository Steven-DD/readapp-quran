import "package:al_furkan/src/screen/settings/widgets/widget_design_tokens.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:auto_size_text/auto_size_text.dart";
import "package:flutter/material.dart";

/// Responsive multi-size Daily Ayah & Study home-screen widget.
/// Reflows cleanly across `2×1`, `2×2`, `4×2`, and `4×4` (with dual footer
/// actions visually aligned to Android's dual-hotspot overlay).
class ResponsiveAyahWidgetDesign extends StatelessWidget {
  final WidgetSizeBucket bucket;
  final String themeId;
  final String styleId;
  final bool? systemDark;
  final bool fullBleed;
  final bool translucent;
  final bool phaseGlow;
  final String? currentPrayerKey;

  final String ayahText;
  final String surahName;
  final String? translationText;
  final String? translationSource;
  final String? tafsirText;
  final String? tafsirSource;
  final String studyMode; // "translation" | "tafsir" | "both"
  final String contentType; // "quran" | "azkar"
  final String fontFamily;
  final double fontSizeMultiplier;
  final String? hijriDate;

  const ResponsiveAyahWidgetDesign({
    super.key,
    required this.bucket,
    required this.themeId,
    this.styleId = "ios_editorial",
    this.systemDark,
    this.fullBleed = false,
    this.translucent = false,
    this.phaseGlow = true,
    this.currentPrayerKey,
    required this.ayahText,
    required this.surahName,
    this.translationText,
    this.translationSource,
    this.tafsirText,
    this.tafsirSource,
    this.studyMode = "translation",
    this.contentType = "quran",
    this.fontFamily = "",
    this.fontSizeMultiplier = 1.0,
    this.hijriDate,
  });

  String get _resolvedFontFamily {
    if (fontFamily.isNotEmpty) return fontFamily;
    return contentType == "quran" ? "KFGQPC-Uthmanic-HAFS-Regular" : "NotoSans";
  }

  static const List<String> _textFallback = [
    "AmiriQuran-Regular",
    "KFGQPC-Uthmanic-HAFS-Regular",
  ];

  bool get _hasTranslation =>
      translationText != null && translationText!.trim().isNotEmpty;
  bool get _hasTafsir => tafsirText != null && tafsirText!.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final preset = WidgetDesignTokens.resolveTheme(
      themeId,
      systemDark: systemDark ?? false,
    );
    final style = WidgetVisualStyle.fromId(styleId);
    final size = bucket.canvasSize;

    final double outerRadius;
    final EdgeInsets padding;
    switch (bucket) {
      case WidgetSizeBucket.s1x1:
        outerRadius = 36;
        padding = const EdgeInsets.all(20);
      case WidgetSizeBucket.s2x1:
        outerRadius = 32;
        padding = const EdgeInsets.symmetric(horizontal: 24, vertical: 18);
      case WidgetSizeBucket.s2x2:
        outerRadius = 44;
        padding = const EdgeInsets.all(30);
      case WidgetSizeBucket.s4x2:
        outerRadius = 40;
        padding = const EdgeInsets.symmetric(horizontal: 36, vertical: 28);
      case WidgetSizeBucket.s4x4:
        outerRadius = 46;
        padding = const EdgeInsets.fromLTRB(38, 34, 38, 0);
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
      child: _buildForBucket(preset, outerRadius),
    );
  }

  Widget _buildForBucket(WidgetThemePreset preset, double outerRadius) {
    switch (bucket) {
      case WidgetSizeBucket.s1x1:
      case WidgetSizeBucket.s2x1:
        return _build2x1(preset);
      case WidgetSizeBucket.s2x2:
        return _build2x2(preset);
      case WidgetSizeBucket.s4x2:
        return _build4x2(preset);
      case WidgetSizeBucket.s4x4:
        return _build4x4(preset, outerRadius);
    }
  }

  // ── 2×1: Minimal Strip (Accent Bar + Arabic Phrase + Source Caption) ──
  Widget _build2x1(WidgetThemePreset preset) {
    return Row(
      children: [
        Container(
          width: 5,
          decoration: BoxDecoration(
            color: preset.accentColor.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: Center(
                  child: AutoSizeText(
                    ayahText,
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    minFontSize: 18,
                    maxFontSize: (38 * fontSizeMultiplier).clamp(18.0, 56.0),
                    maxLines: 2,
                    stepGranularity: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: preset.textColor,
                      fontFamily: _resolvedFontFamily,
                      fontFamilyFallback: _textFallback,
                      height: 1.55,
                      fontWeight: contentType == "quran"
                          ? FontWeight.w400
                          : FontWeight.w700,
                      fontSize: (30 * fontSizeMultiplier).clamp(18.0, 56.0),
                    ),
                  ),
                ),
              ),
              if (surahName.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  surahName,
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
          ),
        ),
      ],
    );
  }

  // ── 2×2: Pure Arabic Hero Verse with Quiet Header & Generous Whitespace ──
  Widget _build2x2(WidgetThemePreset preset) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          surahName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: "NotoSans",
            fontSize: 21,
            fontWeight: FontWeight.w600,
            color: preset.surahColor,
          ),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: Center(
            child: AutoSizeText(
              ayahText,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              minFontSize: 24,
              maxFontSize: (56 * fontSizeMultiplier).clamp(24.0, 82.0),
              maxLines: 4,
              stepGranularity: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: preset.textColor,
                fontFamily: _resolvedFontFamily,
                fontFamilyFallback: _textFallback,
                height: contentType == "quran" ? 1.8 : 1.55,
                fontWeight:
                    contentType == "quran" ? FontWeight.w400 : FontWeight.w700,
                fontSize: (44 * fontSizeMultiplier).clamp(24.0, 82.0),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Center(
          child: Container(
            width: 52,
            height: 3.5,
            decoration: BoxDecoration(
              color: preset.accentColor.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
      ],
    );
  }

  // ── 4×2: Editorial Bilingual Card (Arabic + 2-line Chinese Translation) ──
  Widget _build4x2(WidgetThemePreset preset) {
    final isQuran = contentType == "quran";
    final eyebrow = UiL10n.tStatic(isQuran ? "الآية اليومية" : "الذكر اليومي");
    final textDir = UiL10n.zhEnabled ? TextDirection.ltr : TextDirection.rtl;
    final subText = _hasTranslation
        ? translationText!.trim()
        : (hijriDate?.trim().isNotEmpty == true ? hijriDate!.trim() : "");

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Quiet editorial header (no stacked pills)
        Row(
          textDirection: UiL10n.rtlStatic(),
          children: [
            Icon(
              isQuran ? Icons.menu_book_rounded : Icons.auto_awesome_rounded,
              size: 20,
              color: preset.accentColor,
            ),
            const SizedBox(width: 8),
            Text(
              eyebrow,
              style: TextStyle(
                fontFamily: "NotoSans",
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: preset.accentColor,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                surahName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                  color: preset.surahColor,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Expanded(
          flex: subText.isNotEmpty ? 6 : 10,
          child: Center(
            child: AutoSizeText(
              ayahText,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              minFontSize: 22,
              maxFontSize: (52 * fontSizeMultiplier).clamp(22.0, 74.0),
              maxLines: subText.isNotEmpty ? 2 : 3,
              stepGranularity: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: preset.textColor,
                fontFamily: _resolvedFontFamily,
                fontFamilyFallback: _textFallback,
                height: isQuran ? 1.75 : 1.5,
                fontWeight: isQuran ? FontWeight.w400 : FontWeight.w700,
                fontSize: (40 * fontSizeMultiplier).clamp(22.0, 74.0),
              ),
            ),
          ),
        ),
        if (subText.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Divider(
              height: 1,
              color: preset.surahColor.withValues(alpha: preset.isDark ? 0.22 : 0.16),
            ),
          ),
          Expanded(
            flex: 4,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                subText,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textDirection: textDir,
                textAlign: TextAlign.start,
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 22,
                  height: 1.42,
                  fontWeight: FontWeight.w500,
                  color: preset.textColor.withValues(alpha: 0.88),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  // ── 4×4: Full Study Card (Concentric Inner Box + Dual-Hotspot Footer) ──
  Widget _build4x4(WidgetThemePreset preset, double outerRadius) {
    final innerRadius = WidgetDesignTokens.concentricRadius(outerRadius, 28);
    final textDir = UiL10n.zhEnabled ? TextDirection.ltr : TextDirection.rtl;
    final fallbackHint =
        UiL10n.tStatic("اضغط لفتح التطبيق وعرض الترجمة والتفسير");
    final modeLabel = switch (studyMode) {
      "tafsir" => UiL10n.tStatic("تفسير مختصر"),
      "both" => UiL10n.tStatic("ترجمة وتفسير"),
      _ => UiL10n.tStatic("ترجمة ما جيان"),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Quiet editorial header
        Row(
          textDirection: UiL10n.rtlStatic(),
          children: [
            Icon(
              Icons.auto_stories_rounded,
              size: 22,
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
            const SizedBox(width: 10),
            Text(
              modeLabel,
              style: TextStyle(
                fontFamily: "NotoSans",
                fontSize: 19,
                fontWeight: FontWeight.w600,
                color: preset.accentColor,
              ),
            ),
          ],
        ),

        const SizedBox(height: 18),

        // Arabic hero verse
        Expanded(
          flex: 4,
          child: Center(
            child: AutoSizeText(
              ayahText,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              minFontSize: 24,
              maxFontSize: (58 * fontSizeMultiplier).clamp(24.0, 82.0),
              maxLines: 3,
              stepGranularity: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: preset.textColor,
                fontFamily: _resolvedFontFamily,
                fontFamilyFallback: _textFallback,
                height: 1.78,
                fontWeight: FontWeight.w400,
                fontSize: (46 * fontSizeMultiplier).clamp(24.0, 82.0),
              ),
            ),
          ),
        ),

        const SizedBox(height: 16),

        // Concentric inner study box
        Expanded(
          flex: 5,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 22),
            decoration: BoxDecoration(
              color: preset.surfaceColor,
              borderRadius: BorderRadius.circular(innerRadius),
              border: Border.all(
                color: preset.borderColor.withValues(
                  alpha: preset.isDark ? 0.16 : 0.14,
                ),
                width: 1.1,
              ),
            ),
            child: _buildStudyBody(
              preset: preset,
              textDir: textDir,
              fallbackHint: fallbackHint,
            ),
          ),
        ),

        const SizedBox(height: 18),

        // Bottom dual-hotspot action row matching Android XML overlay height
        Divider(
          height: 1,
          color: preset.surahColor.withValues(alpha: preset.isDark ? 0.2 : 0.14),
        ),
        SizedBox(
          height: 92,
          child: Row(
            children: [
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.autorenew_rounded,
                      size: 24,
                      color: preset.accentColor,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      UiL10n.zhEnabled ? "换一节" : "آية أخرى",
                      style: TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        color: preset.textColor.withValues(alpha: 0.9),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 1,
                height: 36,
                color: preset.surahColor.withValues(
                  alpha: preset.isDark ? 0.22 : 0.16,
                ),
              ),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.menu_book_rounded,
                      size: 24,
                      color: preset.accentColor,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      UiL10n.zhEnabled ? "打开诵读" : "افتح القراءة",
                      style: TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        color: preset.accentColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStudyBody({
    required WidgetThemePreset preset,
    required TextDirection textDir,
    required String fallbackHint,
  }) {
    if (studyMode == "both") {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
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
                    _hasTranslation ? translationText! : fallbackHint,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    textDirection: textDir,
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 23,
                      height: 1.48,
                      fontWeight: FontWeight.w600,
                      color: preset.textColor.withValues(alpha: 0.94),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Divider(
              height: 1,
              color: preset.surahColor.withValues(alpha: 0.22),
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
                    _hasTafsir ? tafsirText! : fallbackHint,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    textDirection: textDir,
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 21,
                      height: 1.48,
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
        ? (_hasTafsir
            ? tafsirText!
            : (_hasTranslation ? translationText! : fallbackHint))
        : (_hasTranslation
            ? translationText!
            : (_hasTafsir ? tafsirText! : fallbackHint));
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
              maxLines: 6,
              overflow: TextOverflow.ellipsis,
              textDirection: textDir,
              style: TextStyle(
                fontFamily: "NotoSans",
                fontSize: 25,
                height: 1.54,
                fontWeight: isTafsir ? FontWeight.w400 : FontWeight.w600,
                color: preset.textColor.withValues(alpha: 0.92),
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
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: preset.accentColor,
        ),
      ),
    );
  }
}
