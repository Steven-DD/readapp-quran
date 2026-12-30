import 'dart:async';

import 'package:al_furkan/src/screen/azkar/azkar_share_screen.dart';
import 'package:al_furkan/src/screen/azkar/services/azkar_audio_service.dart';
import 'package:al_furkan/src/theme/app_colors.dart';
import 'package:al_furkan/src/theme/app_motion.dart';
import 'package:al_furkan/src/utils/ui_l10n.dart';
import 'package:al_furkan/src/widget/components/rolling_number_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gap/gap.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:share_plus/share_plus.dart';

class AzkarDetailScreen extends StatefulWidget {
  final String categoryName;
  final List<Map<String, dynamic>> azkarList;
  final Color primary;
  final int initialIndex;

  const AzkarDetailScreen({
    super.key,
    required this.categoryName,
    required this.azkarList,
    required this.primary,
    this.initialIndex = 0,
  });

  @override
  State<AzkarDetailScreen> createState() => _AzkarDetailScreenState();
}

class _AzkarDetailScreenState extends State<AzkarDetailScreen> {
  static const Color _doneGreen = Color(0xFF16A34A);

  late List<int> _counts;
  late PageController _pageController;
  late final AzkarAudioService _audioService;
  int _currentIndex = 0;
  double _fontSize = 26.0;
  bool _showTranslation = true;
  bool _isPressingCounter = false;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.azkarList.isEmpty
        ? 0
        : widget.initialIndex.clamp(0, widget.azkarList.length - 1);
    _pageController = PageController(initialPage: _currentIndex);
    _audioService = AzkarAudioService();
    final userBox = Hive.box("user");
    _fontSize = (userBox.get(
      "azkar_detail_font_size",
      defaultValue: 26.0,
    ) as num)
        .toDouble();
    _showTranslation = userBox.get(
      "azkar_show_translation",
      defaultValue: true,
    ) as bool;
    _counts = widget.azkarList.map((e) {
      final rawCount = e['count']?.toString() ?? '1';
      return int.tryParse(rawCount) ?? 1;
    }).toList();
  }

  void _toggleTranslation() {
    HapticFeedback.selectionClick();
    setState(() => _showTranslation = !_showTranslation);
    Hive.box("user").put("azkar_show_translation", _showTranslation);
  }

  @override
  void dispose() {
    unawaited(_audioService.dispose());
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _toggleAudio(String audioPath) async {
    try {
      await _audioService.playOrToggle(
        audioPath,
        title: UiL10n.t(context, widget.categoryName),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            UiL10n.zhEnabled ? "音频加载失败，请检查网络后重试" : "تعذر تشغيل الصوت، تحقق من الاتصال",
            style: const TextStyle(
              fontFamily: "NotoSans",
              fontWeight: FontWeight.w600,
            ),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  int _originalCountAt(int index) {
    final raw = widget.azkarList[index]['count']?.toString() ?? '1';
    final parsed = int.tryParse(raw) ?? 1;
    return parsed <= 0 ? 1 : parsed;
  }

  int get _completedItemsCount => _counts.where((c) => c == 0).length;

  void _onCountTap() {
    if (widget.azkarList.isEmpty) return;
    final tappedIndex = _currentIndex;
    if (_counts[tappedIndex] <= 0) return;

    HapticFeedback.lightImpact();
    setState(() => _counts[tappedIndex]--);

    if (_counts[tappedIndex] == 0) {
      HapticFeedback.heavyImpact();
      if (widget.azkarList.length == 1) return;
      Future.delayed(const Duration(milliseconds: 450), () {
        if (!mounted || _currentIndex != tappedIndex) return;
        if (_counts[tappedIndex] != 0) return;

        if (tappedIndex < widget.azkarList.length - 1) {
          _pageController.nextPage(
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutCubic,
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                UiL10n.fmt(
                  context,
                  "تم الانتهاء من {name}",
                  {"name": UiL10n.t(context, widget.categoryName)},
                ),
                style: const TextStyle(
                  fontFamily: "NotoSans",
                  fontWeight: FontWeight.w700,
                ),
              ),
              backgroundColor: _doneGreen,
              behavior: SnackBarBehavior.floating,
            ),
          );
          Navigator.pop(context);
        }
      });
    }
  }

  void _onResetTap() {
    if (widget.azkarList.isEmpty) return;
    final original = _originalCountAt(_currentIndex);
    if (_counts[_currentIndex] == original) return;

    HapticFeedback.selectionClick();
    setState(() => _counts[_currentIndex] = original);
  }

  void _onNextTap() {
    if (_currentIndex >= widget.azkarList.length - 1) return;
    HapticFeedback.selectionClick();
    _pageController.nextPage(
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  void _shareCurrentZekr(int index) {
    final zekr = widget.azkarList[index];
    final text = zekr['zekr']?.toString().trim() ?? '';
    final String shareText;
    if (UiL10n.zhEnabled) {
      final translationZh = zekr['translation_zh']?.toString().trim() ?? '';
      final descZh = zekr['description_zh']?.toString().trim() ?? '';
      final refZh = zekr['reference_zh']?.toString().trim() ?? '';
      final parts = <String>[
        if (text.isNotEmpty) text,
        if (translationZh.isNotEmpty) translationZh,
        if (descZh.isNotEmpty) descZh,
        if (refZh.isNotEmpty) "出处：$refZh",
        "— 穆斯林赞词集",
      ];
      shareText = parts.join("\n\n");
    } else {
      final ref = zekr['reference']?.toString().trim() ?? '';
      shareText = ref.isNotEmpty
          ? "$text\n\n$ref\n— أذكار المسلم"
          : "$text\n\n— أذكار المسلم";
    }
    SharePlus.instance.share(ShareParams(text: shareText));
  }

  void _openImageShare(int index) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AzkarShareScreen(
          zekr: widget.azkarList[index],
          categoryName: widget.categoryName,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final cardColor = isDark ? AppColors.darkCard : AppColors.lightCard;
    final textColor = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final mutedColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final hairline = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final total = widget.azkarList.length;
    final isSingleItem = total == 1;
    final progressValue = total == 0 ? 0.0 : (_currentIndex + 1) / total;

    return Directionality(
      textDirection: UiL10n.rtl(context),
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: bg,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_ios_rounded, color: textColor),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(
            UiL10n.t(context, widget.categoryName),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: "NotoSans",
              color: textColor,
              fontWeight: FontWeight.w800,
              fontSize: 18,
            ),
          ),
          actions: [
            IconButton(
              tooltip: UiL10n.t(context, "حجم الخط"),
              icon: Icon(Icons.text_fields_rounded, color: widget.primary),
              onPressed: _showFontSizeSheet,
            ),
          ],
          bottom: isSingleItem
              ? null
              : PreferredSize(
                  preferredSize: const Size.fromHeight(3),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.0, end: progressValue),
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, _) {
                      return LinearProgressIndicator(
                        minHeight: 3,
                        value: value,
                        backgroundColor: widget.primary.withValues(alpha: 0.14),
                        valueColor:
                            AlwaysStoppedAnimation<Color>(widget.primary),
                      );
                    },
                  ),
                ),
        ),
        body: total == 0
            ? Center(
                child: Text(
                  UiL10n.t(context, "لا توجد نتائج."),
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    color: mutedColor,
                    fontSize: 15,
                  ),
                ),
              )
            : Column(
                children: [
                  if (!isSingleItem)
                    // Compact progress status strip
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              UiL10n.fmt(
                                context,
                                "الذكر {cur} من {total}",
                                {"cur": _currentIndex + 1, "total": total},
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: "NotoSans",
                                color: mutedColor,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          const Gap(8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: _completedItemsCount > 0
                                  ? _doneGreen.withValues(
                                      alpha: isDark ? 0.18 : 0.10,
                                    )
                                  : widget.primary.withValues(
                                      alpha: isDark ? 0.14 : 0.08,
                                    ),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              UiL10n.zhEnabled
                                  ? "已完成 $_completedItemsCount 条"
                                  : "${UiL10n.t(context, "مكتمل")} $_completedItemsCount",
                              style: TextStyle(
                                fontFamily: "NotoSans",
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _completedItemsCount > 0
                                    ? _doneGreen
                                    : widget.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    const Gap(8),

                  // Editorial Azkar Card (pure single card when length == 1)
                  Expanded(
                    child: isSingleItem
                        ? _buildZekrCard(
                            index: 0,
                            cardColor: cardColor,
                            textColor: textColor,
                            mutedColor: mutedColor,
                            hairline: hairline,
                            isDark: isDark,
                          )
                        : PageView.builder(
                            controller: _pageController,
                            physics: const BouncingScrollPhysics(),
                            onPageChanged: (index) {
                              unawaited(_audioService.stop());
                              setState(() => _currentIndex = index);
                            },
                            itemCount: total,
                            itemBuilder: (context, index) {
                              return _buildZekrCard(
                                index: index,
                                cardColor: cardColor,
                                textColor: textColor,
                                mutedColor: mutedColor,
                                hairline: hairline,
                                isDark: isDark,
                              );
                            },
                          ),
                  ),

                  // Ergonomic Bottom Tasbih Counter Dock
                  _buildCounterDock(
                    cardColor: cardColor,
                    textColor: textColor,
                    mutedColor: mutedColor,
                    hairline: hairline,
                    isDark: isDark,
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildAudioButton(String audioPath) {
    return ValueListenableBuilder<AzkarAudioSnapshot>(
      valueListenable: _audioService.state,
      builder: (context, snap, _) {
        final isThisTrack = snap.activeAudioPath == audioPath;
        final isLoading =
            isThisTrack && snap.status == AzkarAudioStatus.loading;
        final isPlaying =
            isThisTrack && snap.status == AzkarAudioStatus.playing;
        final isPaused = isThisTrack && snap.status == AzkarAudioStatus.paused;

        if (isLoading) {
          return IconButton(
            tooltip: UiL10n.zhEnabled ? "正在加载音频..." : "جاري التحميل...",
            visualDensity: VisualDensity.compact,
            onPressed: null,
            icon: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: widget.primary,
              ),
            ),
          );
        }

        final IconData iconData;
        final String tooltip;
        final double iconSize;
        if (isPlaying) {
          iconData = Icons.pause_circle_filled_rounded;
          tooltip = UiL10n.zhEnabled ? "暂停朗诵" : "إيقاف مؤقت";
          iconSize = 22;
        } else if (isPaused) {
          iconData = Icons.play_circle_filled_rounded;
          tooltip = UiL10n.zhEnabled ? "继续朗诵" : "استئناف";
          iconSize = 22;
        } else {
          iconData = Icons.volume_up_rounded;
          tooltip = UiL10n.zhEnabled ? "朗诵赞词" : "استماع";
          iconSize = 20;
        }

        return IconButton(
          tooltip: tooltip,
          visualDensity: VisualDensity.compact,
          onPressed: () => unawaited(_toggleAudio(audioPath)),
          icon: Icon(
            iconData,
            size: iconSize,
            color: widget.primary,
          ),
        );
      },
    );
  }

  static final RegExp _quranSegmentPattern = RegExp(r"﴿[^﴾]+﴾");

  /// Renders Arabic Azkar cleanly:
  /// - Quranic verses inside `﴿...﴾` use `KFGQPC-Uthmanic-HAFS-Regular`.
  /// - Prose text (which may contain Arabic comma `،`, unsupported by KFGQPC)
  ///   uses `Amiri-Regular` so commas never turn into ornament circles `●`.
  Widget _buildArabicZekrText(String text, {required Color textColor}) {
    final trimmed = text.trim();
    final matches = _quranSegmentPattern.allMatches(trimmed).toList();
    final quranStyle = TextStyle(
      fontSize: _fontSize,
      height: 1.95,
      color: textColor,
      fontWeight: FontWeight.w500,
      fontFamily: "KFGQPC-Uthmanic-HAFS-Regular",
      fontFamilyFallback: const ["AlQuranNeov5x1"],
    );
    final proseStyle = TextStyle(
      fontSize: _fontSize,
      height: 1.95,
      color: textColor,
      fontWeight: FontWeight.w500,
      fontFamily: "Amiri-Regular",
      fontFamilyFallback: const ["AlQuranNeov5x1", "KFGQPC-Uthmanic-HAFS-Regular"],
    );

    if (matches.isEmpty) {
      return Text(
        text,
        textAlign: TextAlign.center,
        textDirection: TextDirection.rtl,
        style: proseStyle,
      );
    }

    // Single pure Quranic verse (with optional trailing period) keeps plain Text
    // for maximum shaping fidelity and consistent semantics.
    if (matches.length == 1 &&
        matches.first.start == 0 &&
        trimmed.substring(matches.first.end).replaceAll(".", "").trim().isEmpty) {
      return Text(
        text,
        textAlign: TextAlign.center,
        textDirection: TextDirection.rtl,
        style: quranStyle,
      );
    }

    final spans = <InlineSpan>[];
    int cursor = 0;
    for (final m in matches) {
      if (m.start > cursor) {
        spans.add(TextSpan(
          text: trimmed.substring(cursor, m.start),
          style: proseStyle,
        ));
      }
      spans.add(TextSpan(
        text: trimmed.substring(m.start, m.end),
        style: quranStyle,
      ));
      cursor = m.end;
    }
    if (cursor < trimmed.length) {
      spans.add(TextSpan(
        text: trimmed.substring(cursor),
        style: proseStyle,
      ));
    }

    return Text.rich(
      TextSpan(children: spans),
      textAlign: TextAlign.center,
      textDirection: TextDirection.rtl,
    );
  }

  Widget _buildZekrCard({
    required int index,
    required Color cardColor,
    required Color textColor,
    required Color mutedColor,
    required Color hairline,
    required bool isDark,
  }) {
    final zekr = widget.azkarList[index];
    final originalCount = _originalCountAt(index);
    final isDone = _counts[index] == 0;
    final badgeColor = isDone ? _doneGreen : widget.primary;
    final badgeText = isDone
        ? UiL10n.t(context, "مكتمل")
        : (UiL10n.zhEnabled
            ? "念诵 $originalCount 遍"
            : (originalCount == 1 ? "مرة واحدة" : "$originalCount مرات"));
    final translationZh = zekr['translation_zh']?.toString().trim() ?? '';
    final rawDesc = zekr['description']?.toString().trim() ?? '';
    final descZh = zekr['description_zh']?.toString().trim() ?? '';
    final showDescZh = UiL10n.zhEnabled && descZh.isNotEmpty;
    final displayDesc = showDescZh ? descZh : rawDesc;
    final rawRef = zekr['reference']?.toString().trim() ?? '';
    final refZh = zekr['reference_zh']?.toString().trim() ?? '';
    final showRefZh = UiL10n.zhEnabled && refZh.isNotEmpty;
    final displayRef = showRefZh ? refZh : rawRef;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      child: Container(
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isDone
                ? _doneGreen.withValues(alpha: isDark ? 0.35 : 0.28)
                : hairline,
            width: isDone ? 1.4 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.24 : 0.04),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Card top utility bar
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(
                            alpha: isDark ? 0.16 : 0.10,
                          ),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isDone
                                  ? Icons.check_circle_rounded
                                  : Icons.repeat_rounded,
                              size: 14,
                              color: badgeColor,
                            ),
                            const Gap(5),
                            Flexible(
                              child: Text(
                                badgeText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: "NotoSans",
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: badgeColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const Gap(8),
                  if ((zekr['audio']?.toString().trim() ?? '').isNotEmpty)
                    _buildAudioButton(zekr['audio']!.toString().trim()),
                  if (UiL10n.zhEnabled && translationZh.isNotEmpty)
                    IconButton(
                      tooltip: _showTranslation ? "隐藏中文译文" : "显示中文译文",
                      visualDensity: VisualDensity.compact,
                      onPressed: _toggleTranslation,
                      icon: Icon(
                        Icons.translate_rounded,
                        size: 20,
                        color: _showTranslation ? widget.primary : mutedColor,
                      ),
                    ),
                  IconButton(
                    tooltip: UiL10n.t(context, "صورة"),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _openImageShare(index),
                    icon: Icon(
                      Icons.image_outlined,
                      size: 20,
                      color: widget.primary,
                    ),
                  ),
                  IconButton(
                    tooltip: UiL10n.t(context, "مشاركة"),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _shareCurrentZekr(index),
                    icon: Icon(
                      Icons.share_rounded,
                      size: 20,
                      color: widget.primary,
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: hairline),

            // Spacious scrollable reading body
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 180),
                        style: TextStyle(
                          fontSize: _fontSize,
                          height: 1.95,
                          color: textColor,
                          fontWeight: FontWeight.w500,
                          fontFamily: "KFGQPC-Uthmanic-HAFS-Regular",
                          fontFamilyFallback: const ["AlQuranNeov5x1"],
                        ),
                        child: _buildArabicZekrText(
                          zekr['zekr']?.toString() ?? '',
                          textColor: textColor,
                        ),
                      ),
                      if (UiL10n.zhEnabled &&
                          _showTranslation &&
                          translationZh.isNotEmpty) ...[
                        const Gap(18),
                        Container(
                          width: 44,
                          height: 2.5,
                          decoration: BoxDecoration(
                            color: widget.primary.withValues(alpha: 0.28),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        const Gap(16),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: SizedBox(
                            width: double.infinity,
                            child: Text(
                              translationZh,
                              textAlign: translationZh.length <= 36
                                  ? TextAlign.center
                                  : TextAlign.start,
                              style: TextStyle(
                                fontFamily: "NotoSans",
                                fontSize: (_fontSize * 0.62).clamp(14.5, 22.0),
                                height: 1.78,
                                fontWeight: FontWeight.w500,
                                color: textColor.withValues(
                                  alpha: isDark ? 0.88 : 0.84,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                      if (displayDesc.isNotEmpty) ...[
                        const Gap(22),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: widget.primary.withValues(
                              alpha: isDark ? 0.10 : 0.06,
                            ),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: widget.primary.withValues(alpha: 0.18),
                            ),
                          ),
                          child: showDescZh
                              ? Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.info_outline_rounded,
                                            size: 14,
                                            color: isDark
                                                ? Colors.white.withValues(
                                                    alpha: 0.85,
                                                  )
                                                : widget.primary,
                                          ),
                                          const Gap(6),
                                          Text(
                                            "说明",
                                            style: TextStyle(
                                              fontFamily: "NotoSans",
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: isDark
                                                  ? Colors.white.withValues(
                                                      alpha: 0.85,
                                                    )
                                                  : widget.primary,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const Gap(6),
                                      Text(
                                        displayDesc,
                                        textAlign: TextAlign.start,
                                        style: TextStyle(
                                          fontFamily: "NotoSans",
                                          fontSize: 13.5,
                                          height: 1.65,
                                          fontWeight: FontWeight.w500,
                                          color: isDark
                                              ? Colors.white.withValues(
                                                  alpha: 0.84,
                                                )
                                              : textColor.withValues(
                                                  alpha: 0.82,
                                                ),
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : Text(
                                  displayDesc,
                                  textAlign: TextAlign.center,
                                  textDirection: TextDirection.rtl,
                                  style: TextStyle(
                                    fontSize: 14,
                                    height: 1.7,
                                    fontWeight: FontWeight.w600,
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.85)
                                        : widget.primary,
                                  ),
                                ),
                        ),
                      ],
                      if (displayRef.isNotEmpty) ...[
                        const Gap(14),
                        showRefZh
                            ? Directionality(
                                textDirection: TextDirection.ltr,
                                child: SizedBox(
                                  width: double.infinity,
                                  child: Text(
                                    "出处：$displayRef",
                                    textAlign: displayRef.length <= 36
                                        ? TextAlign.center
                                        : TextAlign.start,
                                    style: TextStyle(
                                      fontFamily: "NotoSans",
                                      fontSize: 12,
                                      height: 1.55,
                                      color: mutedColor,
                                    ),
                                  ),
                                ),
                              )
                            : Text(
                                displayRef,
                                textAlign: TextAlign.center,
                                textDirection: TextDirection.rtl,
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.5,
                                  color: mutedColor,
                                ),
                              ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCounterDock({
    required Color cardColor,
    required Color textColor,
    required Color mutedColor,
    required Color hairline,
    required bool isDark,
  }) {
    final originalCount = _originalCountAt(_currentIndex);
    final currentCount = _counts[_currentIndex];
    final doneCount = (originalCount - currentCount).clamp(0, originalCount);
    final isDone = currentCount == 0;
    final canReset = currentCount < originalCount;
    final isSingleItem = widget.azkarList.length == 1;
    final canNext = _currentIndex < widget.azkarList.length - 1;
    final pillColor = isDone ? _doneGreen : widget.primary;
    final ringProgress = originalCount == 0 ? 0.0 : doneCount / originalCount;

    final counterLabel = isDone
        ? UiL10n.t(context, "مكتمل")
        : (originalCount > 1
            ? (UiL10n.zhEnabled
                ? "点击计数 · 剩余 $currentCount / $originalCount"
                : "متبقي $currentCount من $originalCount")
            : (UiL10n.zhEnabled ? "点击完成（1 遍）" : "اضغط للإتمام"));

    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        border: Border(top: BorderSide(color: hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Row(
            children: [
              // Reset button
              _dockIconButton(
                icon: Icons.refresh_rounded,
                tooltip: UiL10n.t(context, "إعادة تعيين"),
                enabled: canReset,
                color: widget.primary,
                isDark: isDark,
                onTap: _onResetTap,
              ),
              const Gap(12),

              // Main tactile Tasbih pill with radial progress ring
              Expanded(
                child: AnimatedScale(
                  scale: _isPressingCounter ? 0.96 : 1.0,
                  duration: AppMotion.duration(context, AppMotion.stateChange),
                  curve: AppMotion.curve(context, AppMotion.spatialCurve),
                  child: GestureDetector(
                    onTapDown: isDone
                        ? null
                        : (_) => setState(() => _isPressingCounter = true),
                    onTapUp: isDone
                        ? null
                        : (_) {
                            setState(() => _isPressingCounter = false);
                            _onCountTap();
                          },
                    onTapCancel: () {
                      if (_isPressingCounter) {
                        setState(() => _isPressingCounter = false);
                      }
                    },
                    child: AnimatedContainer(
                      duration: AppMotion.duration(context, AppMotion.effectsDefault),
                      height: 54,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: pillColor,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: [
                          BoxShadow(
                            color: pillColor.withValues(alpha: 0.22),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 34,
                            height: 34,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                TweenAnimationBuilder<double>(
                                  tween: Tween(begin: 0.0, end: ringProgress),
                                  duration: AppMotion.duration(
                                    context,
                                    AppMotion.effectsDefault,
                                  ),
                                  curve: AppMotion.curve(
                                    context,
                                    AppMotion.spatialCurve,
                                  ),
                                  builder: (context, value, _) {
                                    return SizedBox(
                                      width: 34,
                                      height: 34,
                                      child: CircularProgressIndicator(
                                        value: value,
                                        strokeWidth: 3.2,
                                        backgroundColor:
                                            Colors.white.withValues(alpha: 0.26),
                                        valueColor:
                                            const AlwaysStoppedAnimation<Color>(
                                          Colors.white,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                                AnimatedSwitcher(
                                  duration: AppMotion.duration(
                                    context,
                                    AppMotion.effectsFast,
                                  ),
                                  child: isDone
                                      ? const Icon(
                                          Icons.check_rounded,
                                          key: ValueKey("ring_done"),
                                          color: Colors.white,
                                          size: 19,
                                        )
                                      : FittedBox(
                                          key: const ValueKey("ring_num"),
                                          fit: BoxFit.scaleDown,
                                          child: RollingNumberText(
                                            text: currentCount.toString(),
                                            rollUp: false,
                                            style: const TextStyle(
                                              fontFamily: "NotoSans",
                                              color: Colors.white,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                ),
                              ],
                            ),
                          ),
                          const Gap(12),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                counterLabel,
                                maxLines: 1,
                                style: const TextStyle(
                                  fontFamily: "NotoSans",
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (!isSingleItem) ...[
                const Gap(12),

                // Next button
                _dockIconButton(
                  icon: Icons.arrow_forward_rounded,
                  tooltip: UiL10n.t(context, "التالي"),
                  enabled: canNext,
                  color: widget.primary,
                  isDark: isDark,
                  onTap: _onNextTap,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _dockIconButton({
    required IconData icon,
    required String tooltip,
    required bool enabled,
    required Color color,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    final bgColor = enabled
        ? color.withValues(alpha: isDark ? 0.16 : 0.10)
        : (isDark
            ? Colors.white.withValues(alpha: 0.05)
            : Colors.black.withValues(alpha: 0.04));
    final fgColor = enabled
        ? color
        : (isDark ? Colors.white24 : Colors.black26);

    return Tooltip(
      message: tooltip,
      child: Material(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: enabled ? onTap : null,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(icon, size: 22, color: fgColor),
          ),
        ),
      ),
    );
  }

  void _showFontSizeSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final sheetBg = isDark ? const Color(0xFF1C1C1C) : Colors.white;
        final textColor = isDark ? Colors.white : const Color(0xFF1A1F26);

        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Container(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
              decoration: BoxDecoration(
                color: sheetBg,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    const Gap(20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          UiL10n.t(context, "حجم الخط"),
                          style: TextStyle(
                            fontFamily: "NotoSans",
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: textColor,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: widget.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            "${_fontSize.round()} pt",
                            style: TextStyle(
                              fontFamily: "NotoSans",
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: widget.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Gap(18),
                    Row(
                      children: [
                        const Text(
                          "A-",
                          style: TextStyle(
                            fontFamily: "NotoSans",
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Colors.grey,
                          ),
                        ),
                        Expanded(
                          child: Slider(
                            value: _fontSize.clamp(20.0, 60.0),
                            min: 20,
                            max: 60,
                            activeColor: widget.primary,
                            onChanged: (val) {
                              setState(() => _fontSize = val);
                              setSheetState(() {});
                            },
                            onChangeEnd: (val) {
                              Hive.box("user")
                                  .put("azkar_detail_font_size", val);
                            },
                          ),
                        ),
                        const Text(
                          "A+",
                          style: TextStyle(
                            fontFamily: "NotoSans",
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                    const Gap(10),
                    Text(
                      UiL10n.t(
                        context,
                        "اسحب الشريط لتكبير أو تصغير الخط. سيتم حفظ الإعداد تلقائياً.",
                      ),
                      style: const TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 12,
                        color: Colors.grey,
                        fontWeight: FontWeight.w500,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
