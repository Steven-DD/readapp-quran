import "package:al_furkan/src/screen/settings/widgets/widget_design_tokens.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";

/// Compact Square Next-Prayer home-screen widget (iOS Small / M3 2x2).
class NextPrayerWidgetDesign extends StatelessWidget {
  static const Size canvasSize = Size(480, 480);

  final String themeId;
  final String styleId;
  final String? nextPrayerName;
  final String? nextPrayerTime;
  final String? nextPrayerKey;
  final String? currentPrayerName;
  final String? currentPrayerTime;
  final double progress;
  final int? remainingMinutes;
  final String? hijriDate;

  const NextPrayerWidgetDesign({
    super.key,
    required this.themeId,
    this.styleId = "ios_editorial",
    this.nextPrayerName,
    this.nextPrayerTime,
    this.nextPrayerKey,
    this.currentPrayerName,
    this.currentPrayerTime,
    this.progress = 0.0,
    this.remainingMinutes,
    this.hijriDate,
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
      borderRadius: 48,
      padding: const EdgeInsets.all(34),
      child: _buildBody(preset),
    );
  }

  Widget _buildBody(WidgetThemePreset preset) {
    if (nextPrayerName == null ||
        nextPrayerName!.trim().isEmpty ||
        nextPrayerTime == null ||
        nextPrayerTime!.trim().isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 78,
              height: 78,
              decoration: BoxDecoration(
                color: preset.accentSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.location_on_outlined,
                size: 40,
                color: preset.accentColor,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              UiL10n.tStatic("بانتظار تحديد الموقع"),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: "NotoSans",
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: preset.textColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              UiL10n.tStatic("اضغط لتحديد الموقع"),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: "NotoSans",
                fontSize: 21,
                fontWeight: FontWeight.w500,
                color: preset.surahColor,
              ),
            ),
          ],
        ),
      );
    }

    final remainingText = formatWidgetRemainingTime(remainingMinutes);
    final clampedProgress = progress.clamp(0.06, 1.0);
    final startLabel =
        currentPrayerName != null && currentPrayerTime != null
            ? "$currentPrayerName $currentPrayerTime"
            : (hijriDate ?? "");
    final endLabel = "$nextPrayerName $nextPrayerTime";

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Top Row: Badge + Phase Icon
        Row(
          textDirection: UiL10n.rtlStatic(),
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: preset.accentSoft,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                UiL10n.tStatic("الصلاة التالية"),
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  color: preset.accentColor,
                ),
              ),
            ),
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: preset.accentSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(
                widgetPrayerPhaseIcon(nextPrayerKey ?? ""),
                size: 30,
                color: preset.accentColor,
              ),
            ),
          ],
        ),

        // Center Hero
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              nextPrayerName!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: "NotoSans",
                fontSize: 44,
                fontWeight: FontWeight.w800,
                height: 1.1,
                color: preset.textColor,
              ),
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                nextPrayerTime!,
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 76,
                  fontWeight: FontWeight.w800,
                  height: 1.05,
                  color: preset.accentColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (remainingText.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: preset.surfaceColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  remainingText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    color: preset.textColor.withValues(alpha: 0.90),
                  ),
                ),
              ),
            ],
          ],
        ),

        // Bottom Progress Block
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 12,
              decoration: BoxDecoration(
                color: preset.surfaceColor,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: FractionallySizedBox(
                  widthFactor: clampedProgress,
                  child: Container(
                    decoration: BoxDecoration(
                      color: preset.accentColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              textDirection: UiL10n.rtlStatic(),
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    startLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: preset.surahColor,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    endLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: preset.textColor.withValues(alpha: 0.82),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
