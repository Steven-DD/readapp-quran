import "package:al_furkan/src/screen/settings/widgets/widget_design_tokens.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:al_furkan/src/widget/components/solar_arc_painter.dart";
import "package:flutter/material.dart";

/// Responsive multi-size Prayer Times home-screen widget.
/// Reflows content density cleanly across `1×1`, `2×2`, `4×2`, and `4×4`.
class ResponsivePrayerWidgetDesign extends StatelessWidget {
  final WidgetSizeBucket bucket;
  final String themeId;
  final String styleId;
  final bool? systemDark;
  final bool fullBleed;
  final bool translucent;
  final bool phaseGlow;
  final bool animateArc;

  final Map<String, String>? prayerTimes;
  final String? nextPrayerName;
  final String? nextPrayerTime;
  final String? nextPrayerKey;
  final String? currentPrayerName;
  final String? currentPrayerTime;
  final String? currentPrayerKey;
  final double progress;
  final int? remainingMinutes;
  final String? hijriDate;
  final String? locationLabel;
  final double? qiblaDegrees;
  final String? iftarTime;
  final Set<String>? passedPrayerKeys;

  const ResponsivePrayerWidgetDesign({
    super.key,
    required this.bucket,
    required this.themeId,
    this.styleId = "ios_editorial",
    this.systemDark,
    this.fullBleed = false,
    this.translucent = false,
    this.phaseGlow = true,
    this.animateArc = false,
    this.prayerTimes,
    this.nextPrayerName,
    this.nextPrayerTime,
    this.nextPrayerKey,
    this.currentPrayerName,
    this.currentPrayerTime,
    this.currentPrayerKey,
    this.progress = 0.0,
    this.remainingMinutes,
    this.hijriDate,
    this.locationLabel,
    this.qiblaDegrees,
    this.iftarTime,
    this.passedPrayerKeys,
  });

  List<(String, String)> get _slotDefs => <(String, String)>[
        ("fajr", UiL10n.tStatic("الفجر")),
        ("sunrise", UiL10n.tStatic("الشروق")),
        ("dhuhr", UiL10n.tStatic("الظهر")),
        ("asr", UiL10n.tStatic("العصر")),
        ("maghrib", UiL10n.tStatic("المغرب")),
        ("isha", UiL10n.tStatic("العشاء")),
      ];

  String get _resolvedNextTime {
    if (nextPrayerTime != null && nextPrayerTime!.trim().isNotEmpty) {
      return nextPrayerTime!;
    }
    if (nextPrayerName != null && prayerTimes != null) {
      return prayerTimes![nextPrayerName] ?? "";
    }
    return "";
  }

  bool get _hasSchedule => prayerTimes != null && prayerTimes!.isNotEmpty;
  bool get _hasNext =>
      nextPrayerName != null &&
      nextPrayerName!.trim().isNotEmpty &&
      _resolvedNextTime.isNotEmpty;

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
        outerRadius = 40;
        padding = const EdgeInsets.all(22);
      case WidgetSizeBucket.s2x1:
        outerRadius = 32;
        padding = const EdgeInsets.symmetric(horizontal: 22, vertical: 16);
      case WidgetSizeBucket.s2x2:
        outerRadius = 44;
        padding = const EdgeInsets.all(30);
      case WidgetSizeBucket.s4x2:
        outerRadius = 40;
        padding = const EdgeInsets.symmetric(horizontal: 34, vertical: 26);
      case WidgetSizeBucket.s4x4:
        outerRadius = 46;
        padding = const EdgeInsets.fromLTRB(38, 32, 38, 30);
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
      currentPrayerKey: currentPrayerKey ?? nextPrayerKey,
      child: _buildForBucket(preset, outerRadius),
    );
  }

  Widget _buildForBucket(WidgetThemePreset preset, double outerRadius) {
    switch (bucket) {
      case WidgetSizeBucket.s1x1:
        return _build1x1(preset);
      case WidgetSizeBucket.s2x1:
        return _build2x2(preset);
      case WidgetSizeBucket.s2x2:
        return _build2x2(preset);
      case WidgetSizeBucket.s4x2:
        return _build4x2(preset, outerRadius);
      case WidgetSizeBucket.s4x4:
        return _build4x4(preset, outerRadius);
    }
  }

  Widget _buildEmptyState(WidgetThemePreset preset, {required bool compact}) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.location_on_outlined,
            size: compact ? 38 : 48,
            color: preset.accentColor,
          ),
          SizedBox(height: compact ? 10 : 14),
          Text(
            UiL10n.zhEnabled ? "待设置定位" : "بانتظار تحديد الموقع",
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: "NotoSans",
              fontSize: compact ? 22 : 28,
              fontWeight: FontWeight.w700,
              color: preset.textColor,
            ),
          ),
          if (!compact) ...[
            const SizedBox(height: 8),
            Text(
              UiL10n.zhEnabled ? "请先在应用内设置礼拜定位" : "اضغط لتحديد الموقع",
              textAlign: TextAlign.center,
              maxLines: 2,
              style: TextStyle(
                fontFamily: "NotoSans",
                fontSize: 20,
                fontWeight: FontWeight.w500,
                color: preset.surahColor,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── 1×1: Circular Solar Gauge + Next Prayer Name + Tabular Time ──
  Widget _build1x1(WidgetThemePreset preset) {
    if (!_hasNext) {
      return _buildEmptyState(preset, compact: true);
    }
    return SolarArcWidget(
      progress: progress.clamp(0.04, 1.0),
      trackColor: preset.surahColor.withValues(alpha: preset.isDark ? 0.24 : 0.18),
      activeColor: preset.accentColor,
      glowColor: preset.accentColor,
      strokeWidth: 11,
      style: SolarArcStyle.ring270,
      animate: animateArc,
      centerChild: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              nextPrayerName!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: "NotoSans",
                fontSize: 30,
                fontWeight: FontWeight.w700,
                color: preset.surahColor,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _resolvedNextTime,
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 58,
                  fontWeight: FontWeight.w800,
                  color: preset.textColor,
                  height: 1.05,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── 2×2: Hero Countdown Card + Compact Arc Gauge + Fine Progress Bar ──
  Widget _build2x2(WidgetThemePreset preset) {
    if (!_hasNext) {
      return _buildEmptyState(preset, compact: false);
    }
    final remainingText = formatWidgetRemainingTime(remainingMinutes);
    final clampedProgress = progress.clamp(0.05, 1.0);
    final startLabel =
        currentPrayerName != null && currentPrayerTime != null
            ? "$currentPrayerName $currentPrayerTime"
            : (hijriDate ?? "");
    final endLabel = "$nextPrayerName $_resolvedNextTime";

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Quiet editorial top row
        Row(
          textDirection: UiL10n.rtlStatic(),
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              UiL10n.tStatic("الصلاة التالية"),
              style: TextStyle(
                fontFamily: "NotoSans",
                fontSize: 22,
                fontWeight: FontWeight.w600,
                color: preset.surahColor,
              ),
            ),
            SizedBox(
              width: 58,
              height: 58,
              child: SolarArcWidget(
                progress: clampedProgress,
                trackColor:
                    preset.surahColor.withValues(alpha: preset.isDark ? 0.25 : 0.18),
                activeColor: preset.accentColor,
                glowColor: preset.accentColor,
                strokeWidth: 5.0,
                style: SolarArcStyle.ring270,
                animate: animateArc,
                centerChild: Icon(
                  widgetPrayerPhaseIcon(nextPrayerKey ?? ""),
                  size: 24,
                  color: preset.accentColor,
                ),
              ),
            ),
          ],
        ),

        // Center hero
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
                fontWeight: FontWeight.w700,
                height: 1.12,
                color: preset.textColor,
              ),
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                _resolvedNextTime,
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 82,
                  fontWeight: FontWeight.w800,
                  height: 1.02,
                  color: preset.accentColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (remainingText.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                remainingText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 23,
                  fontWeight: FontWeight.w600,
                  color: preset.textColor.withValues(alpha: 0.82),
                ),
              ),
            ],
          ],
        ),

        // Bottom fine progress line
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 8,
              decoration: BoxDecoration(
                color: preset.surahColor.withValues(alpha: preset.isDark ? 0.22 : 0.14),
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
                      fontWeight: FontWeight.w500,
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

  // ── 4×2: Upper-Half Horizon Solar Arc (matches 4×4 top seamlessly) ──
  Widget _build4x2(WidgetThemePreset preset, double outerRadius) {
    if (!_hasSchedule && !_hasNext) {
      return _buildEmptyState(preset, compact: false);
    }
    final remainingText = formatWidgetRemainingTime(remainingMinutes);
    final hasLoc = locationLabel != null && locationLabel!.trim().isNotEmpty;
    final hasHijri = hijriDate != null && hijriDate!.trim().isNotEmpty;
    final metaParts = <String>[
      if (hasHijri) hijriDate!.trim(),
      if (hasLoc) locationLabel!.trim(),
    ];
    final rightMetaParts = <String>[
      if (qiblaDegrees != null)
        "${UiL10n.zhEnabled ? "朝向" : "القبلة"} ${qiblaDegrees!.round()}°",
      if (iftarTime != null && iftarTime!.trim().isNotEmpty)
        "${UiL10n.zhEnabled ? "开斋" : "الإفطار"} ${iftarTime!.trim()}",
    ];
    final startLabel =
        currentPrayerName != null && currentPrayerTime != null
            ? "$currentPrayerName $currentPrayerTime"
            : "";
    final endLabel = _hasNext ? "$nextPrayerName $_resolvedNextTime" : "";

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Compact editorial header matching 4×4 top row
        Row(
          textDirection: UiL10n.rtlStatic(),
          children: [
            Icon(
              Icons.location_on_outlined,
              size: 18,
              color: preset.accentColor,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                metaParts.isNotEmpty
                    ? metaParts.join(" · ")
                    : UiL10n.tStatic("مواقيت اليوم"),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                  color: preset.surahColor,
                ),
              ),
            ),
            if (rightMetaParts.isNotEmpty) ...[
              const SizedBox(width: 10),
              Text(
                rightMetaParts.join(" · "),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: preset.surahColor.withValues(alpha: 0.9),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ],
        ),

        const SizedBox(height: 6),

        // 180° Horizon Solar Arc framing next prayer & countdown
        Expanded(
          child: SolarArcWidget(
            progress: progress.clamp(0.03, 0.99),
            trackColor:
                preset.surahColor.withValues(alpha: preset.isDark ? 0.24 : 0.17),
            activeColor: preset.accentColor,
            glowColor: preset.accentColor,
            strokeWidth: 9,
            style: SolarArcStyle.horizon180,
            nodeCount: 5,
            showNodes: true,
            animate: animateArc,
            centerAlignment: Alignment.bottomCenter,
            centerChild: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          widgetPrayerPhaseIcon(nextPrayerKey ?? ""),
                          size: 20,
                          color: preset.accentColor,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          UiL10n.tStatic("الصلاة التالية"),
                          style: TextStyle(
                            fontFamily: "NotoSans",
                            fontSize: 19,
                            fontWeight: FontWeight.w600,
                            color: preset.surahColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _hasNext
                          ? "$nextPrayerName · $_resolvedNextTime"
                          : "",
                      style: TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 54,
                        fontWeight: FontWeight.w800,
                        color: preset.textColor,
                        height: 1.05,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (remainingText.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        remainingText,
                        style: TextStyle(
                          fontFamily: "NotoSans",
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: preset.accentColor,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),

        if (startLabel.isNotEmpty || endLabel.isNotEmpty) ...[
          const SizedBox(height: 6),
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
                    fontWeight: FontWeight.w500,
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
                    color: preset.textColor.withValues(alpha: 0.86),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  // ── 4×4: Full Solar Arc Dashboard + 6-Slot Grid + Qibla/Iftar Footer ──
  Widget _build4x4(WidgetThemePreset preset, double outerRadius) {
    if (!_hasSchedule) {
      return _buildEmptyState(preset, compact: false);
    }
    final remainingText = formatWidgetRemainingTime(remainingMinutes);
    final innerRadius = WidgetDesignTokens.concentricRadius(outerRadius, 32);
    final hasLoc = locationLabel != null && locationLabel!.trim().isNotEmpty;
    final hasHijri = hijriDate != null && hijriDate!.trim().isNotEmpty;
    final headerMeta = <String>[
      if (hasHijri) hijriDate!.trim(),
      if (hasLoc) locationLabel!.trim(),
    ].join(" · ");

    final footerParts = <String>[
      if (qiblaDegrees != null)
        "${UiL10n.zhEnabled ? "朝向" : "القبلة"} ${qiblaDegrees!.round()}°",
      if (iftarTime != null && iftarTime!.trim().isNotEmpty)
        "${UiL10n.zhEnabled ? "开斋" : "الإفطار"} ${iftarTime!.trim()}",
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top metadata line
        Row(
          textDirection: UiL10n.rtlStatic(),
          children: [
            Icon(
              Icons.location_on_outlined,
              size: 20,
              color: preset.accentColor,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                headerMeta.isNotEmpty ? headerMeta : UiL10n.tStatic("مواقيت اليوم"),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 21,
                  fontWeight: FontWeight.w600,
                  color: preset.surahColor,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        // 180° Horizon Solar Arc + Hero Countdown
        SizedBox(
          height: 310,
          child: SolarArcWidget(
            progress: progress.clamp(0.03, 0.99),
            trackColor:
                preset.surahColor.withValues(alpha: preset.isDark ? 0.24 : 0.17),
            activeColor: preset.accentColor,
            glowColor: preset.accentColor,
            strokeWidth: 10,
            style: SolarArcStyle.horizon180,
            nodeCount: 5,
            showNodes: true,
            animate: animateArc,
            centerAlignment: Alignment.bottomCenter,
            centerChild: Padding(
              padding: const EdgeInsets.only(bottom: 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    UiL10n.tStatic("الصلاة التالية"),
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: preset.surahColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    nextPrayerName ?? "",
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 44,
                      fontWeight: FontWeight.w800,
                      color: preset.textColor,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _resolvedNextTime,
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 82,
                      fontWeight: FontWeight.w800,
                      color: preset.accentColor,
                      height: 1.0,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (remainingText.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      remainingText,
                      style: TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        color: preset.textColor.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),

        const SizedBox(height: 18),

        // 3×2 Schedule Grid
        Expanded(
          child: Column(
            children: [
              for (int row = 0; row < 2; row++) ...[
                if (row > 0) const SizedBox(height: 12),
                Expanded(
                  child: Row(
                    textDirection: UiL10n.rtlStatic(),
                    children: [
                      for (int col = 0; col < 3; col++) ...[
                        if (col > 0) const SizedBox(width: 12),
                        Expanded(
                          child: _buildGridSlot(
                            preset: preset,
                            slot: _slotDefs[row * 3 + col],
                            innerRadius: innerRadius,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),

        if (footerParts.isNotEmpty) ...[
          const SizedBox(height: 16),
          Divider(
            height: 1,
            color: preset.surahColor.withValues(alpha: preset.isDark ? 0.18 : 0.14),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.explore_outlined,
                size: 20,
                color: preset.accentColor,
              ),
              const SizedBox(width: 8),
              Text(
                footerParts.join(" · "),
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: preset.surahColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildGridSlot({
    required WidgetThemePreset preset,
    required (String, String) slot,
    required double innerRadius,
  }) {
    final (key, label) = slot;
    final time = prayerTimes![label] ?? "-";
    final isNext =
        (nextPrayerKey != null && nextPrayerKey == key) ||
        (nextPrayerKey == null && nextPrayerName == label);
    final isPassed = !isNext && (passedPrayerKeys?.contains(key) ?? false);

    return Opacity(
      opacity: isPassed ? 0.48 : 1.0,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          color: isNext ? preset.accentSoft : preset.surfaceColor,
          borderRadius: BorderRadius.circular(innerRadius),
          border: isNext
              ? Border.all(
                  color: preset.accentColor.withValues(alpha: 0.72),
                  width: 1.6,
                )
              : Border.all(
                  color: preset.borderColor.withValues(
                    alpha: preset.isDark ? 0.14 : 0.12,
                  ),
                  width: 1.0,
                ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  widgetPrayerPhaseIcon(key),
                  size: 22,
                  color: isNext ? preset.accentColor : preset.surahColor,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 22,
                      fontWeight: isNext ? FontWeight.w800 : FontWeight.w600,
                      color: isNext ? preset.accentColor : preset.surahColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              time,
              style: TextStyle(
                fontFamily: "NotoSans",
                fontSize: 32,
                fontWeight: isNext ? FontWeight.w800 : FontWeight.w700,
                color: preset.textColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
