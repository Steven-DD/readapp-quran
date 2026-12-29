import "package:al_furkan/src/screen/settings/widgets/widget_design_tokens.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";

/// Full Daily Prayer Times schedule home-screen widget (4x2).
class PrayerWidgetDesign extends StatelessWidget {
  static const Size canvasSize = Size(960, 420);

  final String themeId;
  final String styleId;
  final String prayerDisplayMode;
  final Map<String, String>? prayerTimes;
  final String? nextPrayerName;
  final String? nextPrayerTime;
  final String? nextPrayerKey;
  final int? remainingMinutes;
  final String? hijriDate;
  final String? locationLabel;
  final Set<String>? passedPrayerKeys;
  final bool? isDark;

  const PrayerWidgetDesign({
    super.key,
    required this.themeId,
    this.styleId = "ios_editorial",
    this.prayerDisplayMode = "all",
    this.prayerTimes,
    this.nextPrayerName,
    this.nextPrayerTime,
    this.nextPrayerKey,
    this.remainingMinutes,
    this.hijriDate,
    this.locationLabel,
    this.passedPrayerKeys,
    this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final preset = WidgetDesignTokens.themeById(themeId);
    final style = WidgetVisualStyle.fromId(styleId);

    return WidgetCardShell(
      width: canvasSize.width,
      height: canvasSize.height,
      preset: preset,
      style: style,
      borderRadius: 42,
      padding: const EdgeInsets.symmetric(horizontal: 38, vertical: 30),
      child: _buildBody(preset),
    );
  }

  Widget _buildBody(WidgetThemePreset preset) {
    if (prayerDisplayMode == "none") {
      return const SizedBox.shrink();
    }

    if (prayerTimes == null || prayerTimes!.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.location_on_outlined,
              size: 48,
              color: preset.accentColor,
            ),
            const SizedBox(height: 14),
            Text(
              UiL10n.zhEnabled ? "请先在应用内设置礼拜定位" : "يرجى تحديد الموقع لمواقيت الصلاة",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: "NotoSans",
                fontSize: 28,
                fontWeight: FontWeight.w600,
                color: preset.textColor.withValues(alpha: 0.9),
              ),
            ),
          ],
        ),
      );
    }

    final resolvedNextTime = nextPrayerTime ??
        (nextPrayerName != null ? (prayerTimes![nextPrayerName] ?? "") : "");
    final remainingText = formatWidgetRemainingTime(remainingMinutes);

    // Legacy "next" mode kept for backward compatibility
    if (prayerDisplayMode == "next" && nextPrayerName != null) {
      return Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          textDirection: UiL10n.rtlStatic(),
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: preset.accentSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(
                widgetPrayerPhaseIcon(nextPrayerKey ?? ""),
                color: preset.accentColor,
                size: 44,
              ),
            ),
            const SizedBox(width: 28),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  UiL10n.fmtStatic(
                    "الصلاة القادمة: {name}",
                    {"name": nextPrayerName},
                  ),
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: 28,
                    fontWeight: FontWeight.w600,
                    color: preset.surahColor,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      resolvedNextTime,
                      style: TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 64,
                        fontWeight: FontWeight.w800,
                        color: preset.accentColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (remainingText.isNotEmpty) ...[
                      const SizedBox(width: 18),
                      Text(
                        remainingText,
                        style: TextStyle(
                          fontFamily: "NotoSans",
                          fontSize: 24,
                          fontWeight: FontWeight.w600,
                          color: preset.textColor.withValues(alpha: 0.78),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ],
        ),
      );
    }

    final slotDefs = <(String, String)>[
      ("fajr", UiL10n.tStatic("الفجر")),
      ("sunrise", UiL10n.tStatic("الشروق")),
      ("dhuhr", UiL10n.tStatic("الظهر")),
      ("asr", UiL10n.tStatic("العصر")),
      ("maghrib", UiL10n.tStatic("المغرب")),
      ("isha", UiL10n.tStatic("العشاء")),
    ];

    final headerTitle = locationLabel != null && locationLabel!.trim().isNotEmpty
        ? "${UiL10n.tStatic("مواقيت اليوم")} · $locationLabel"
        : UiL10n.tStatic("مواقيت اليوم");

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top Header Row
        Row(
          textDirection: UiL10n.rtlStatic(),
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: preset.accentSoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                Icons.access_time_filled_rounded,
                size: 26,
                color: preset.accentColor,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    headerTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: preset.textColor,
                    ),
                  ),
                  if (hijriDate != null && hijriDate!.trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      hijriDate!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                        color: preset.surahColor,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (nextPrayerName != null && resolvedNextTime.isNotEmpty) ...[
              const SizedBox(width: 14),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: preset.accentSoft,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: preset.accentColor.withValues(alpha: 0.45),
                    width: 1.4,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      "${UiL10n.tStatic("الصلاة التالية")} · $nextPrayerName $resolvedNextTime",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                        color: preset.accentColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (remainingText.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        remainingText,
                        style: TextStyle(
                          fontFamily: "NotoSans",
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: preset.textColor.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),

        const SizedBox(height: 26),

        // Bottom 6-slot Schedule Row
        Expanded(
          child: Row(
            textDirection: UiL10n.rtlStatic(),
            children: slotDefs.map((slot) {
              final (key, label) = slot;
              final time = prayerTimes![label] ?? "-";
              final isNext =
                  (nextPrayerKey != null && nextPrayerKey == key) ||
                  (nextPrayerKey == null && nextPrayerName == label);
              final isPassed =
                  !isNext && (passedPrayerKeys?.contains(key) ?? false);

              return Expanded(
                child: Opacity(
                  opacity: isPassed ? 0.50 : 1.0,
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 5),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: isNext ? preset.accentSoft : preset.surfaceColor,
                      borderRadius: BorderRadius.circular(24),
                      border: isNext
                          ? Border.all(color: preset.accentColor, width: 2.0)
                          : Border.all(
                              color: preset.borderColor.withValues(
                                alpha: preset.isDark ? 0.12 : 0.10,
                              ),
                              width: 1.0,
                            ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Icon(
                          widgetPrayerPhaseIcon(key),
                          size: 28,
                          color: isNext ? preset.accentColor : preset.surahColor,
                        ),
                        Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: "NotoSans",
                            fontSize: 22,
                            fontWeight:
                                isNext ? FontWeight.w800 : FontWeight.w600,
                            color: isNext
                                ? preset.accentColor
                                : preset.surahColor,
                          ),
                        ),
                        Text(
                          time,
                          maxLines: 1,
                          style: TextStyle(
                            fontFamily: "NotoSans",
                            fontSize: isNext ? 29 : 25,
                            fontWeight:
                                isNext ? FontWeight.w800 : FontWeight.w600,
                            color: preset.textColor,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        Container(
                          width: isNext ? 24 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            color: isNext
                                ? preset.accentColor
                                : preset.surahColor.withValues(alpha: 0.0),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}
