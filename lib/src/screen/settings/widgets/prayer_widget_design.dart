import "package:flutter/material.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";

class PrayerWidgetDesign extends StatelessWidget {
  static const Size canvasSize = Size(960, 300);

  final String themeId;
  final String prayerDisplayMode; 
  final Map<String, String>? prayerTimes; 
  final String? nextPrayerName;
  final bool isDark;

  const PrayerWidgetDesign({
    super.key,
    required this.themeId,
    required this.prayerDisplayMode,
    this.prayerTimes,
    this.nextPrayerName,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    // Basic dynamic theme handling
    final Color bgColor = isDark ? const Color(0xFF1E1E1E) : const Color(0xFFFAFAFA);
    final Color textColor = isDark ? const Color(0xFFE3D5CA) : const Color(0xFF2C2A29);
    final Color borderColor = isDark ? const Color(0xFF333333) : const Color(0xFFE8E4DF);
    final Color accentColor = isDark ? const Color(0xFF33B18E) : const Color(0xFF5A7063);
    final Color surahColor = isDark ? const Color(0xFF9E9E9E) : const Color(0xFF8B8178);

    return Container(
      width: canvasSize.width,
      height: canvasSize.height,
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(42),
        border: Border.all(color: borderColor, width: 2),
      ),
      child: Center(
        child: _buildPrayerSection(textColor, surahColor, accentColor, borderColor),
      ),
    );
  }

  Widget _buildPrayerSection(Color textColor, Color surahColor, Color accentColor, Color borderColor) {
    if (prayerDisplayMode == "next" && nextPrayerName != null && prayerTimes != null) {
      final time = prayerTimes![nextPrayerName] ?? "";
      if (time.isEmpty) return const SizedBox.shrink();

      return Row(
        mainAxisSize: MainAxisSize.min,
        textDirection: UiL10n.rtlStatic(),
        children: [
          Icon(Icons.access_time_rounded, color: accentColor, size: 60),
          const SizedBox(width: 24),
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
                  fontSize: 32,
                  color: textColor.withValues(alpha: 0.9),
                ),
              ),
              Text(
                time,
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 48,
                  color: accentColor,
                ),
              ),
            ],
          ),
        ],
      );
    } else if (prayerDisplayMode == "all" && prayerTimes != null) {
      final orderedPrayers = [UiL10n.tStatic("الفجر"), UiL10n.tStatic("الشروق"), UiL10n.tStatic("الظهر"), UiL10n.tStatic("العصر"), UiL10n.tStatic("المغرب"), UiL10n.tStatic("العشاء")];
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        textDirection: UiL10n.rtlStatic(),
        children: orderedPrayers.map((prayer) {
          final isNext = nextPrayerName == prayer;
          final time = prayerTimes![prayer] ?? "-";
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                prayer,
                style: TextStyle(
                  fontFamily: "NotoSans",
                            fontWeight: isNext ? FontWeight.w700 : FontWeight.w500,
                  fontSize: isNext ? 28 : 22,
                  color: isNext ? accentColor : surahColor,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: isNext ? const EdgeInsets.symmetric(horizontal: 24, vertical: 8) : null,
                decoration: isNext ? BoxDecoration(
                  color: accentColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ) : null,
                child: Text(
                  time,
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: isNext ? 32 : 24,
                    color: isNext ? textColor : surahColor.withValues(alpha: 0.8),
                  ),
                ),
              ),
            ],
          );
        }).toList(),
      );
    }
    if (prayerDisplayMode == "none") {
      return const SizedBox.shrink();
    }
    return Text(
      UiL10n.zhEnabled ? "请先在应用内设置礼拜定位" : "يرجى تحديد الموقع لمواقيت الصلاة",
      textAlign: TextAlign.center,
      style: TextStyle(
        fontFamily: "NotoSans",
        fontSize: 28,
        fontWeight: FontWeight.w500,
        color: surahColor,
      ),
    );
  }
}