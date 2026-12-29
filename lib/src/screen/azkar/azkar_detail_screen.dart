import 'package:al_furkan/src/screen/azkar/azkar_share_screen.dart';
import 'package:al_furkan/src/utils/ui_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gap/gap.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:share_plus/share_plus.dart';

class AzkarDetailScreen extends StatefulWidget {
  final String categoryName;
  final List<Map<String, dynamic>> azkarList;
  final Color primary;

  const AzkarDetailScreen({
    super.key,
    required this.categoryName,
    required this.azkarList,
    required this.primary,
  });

  @override
  State<AzkarDetailScreen> createState() => _AzkarDetailScreenState();
}

class _AzkarDetailScreenState extends State<AzkarDetailScreen> {
  static const Color _doneGreen = Color(0xFF16A34A);

  late List<int> _counts;
  late PageController _pageController;
  int _currentIndex = 0;
  double _fontSize = 26.0;
  bool _showTranslation = true;
  bool _isPressingCounter = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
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
    _pageController.dispose();
    super.dispose();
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
    final bg = isDark ? const Color(0xFF0F0F0F) : const Color(0xFFF6F7F6);
    final cardColor = isDark ? const Color(0xFF1C1C1C) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1A1F26);
    final mutedColor = isDark ? Colors.white54 : Colors.black54;
    final hairline = isDark
        ? Colors.white12
        : Colors.black.withValues(alpha: 0.06);
    final total = widget.azkarList.length;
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
          bottom: PreferredSize(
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
                  valueColor: AlwaysStoppedAnimation<Color>(widget.primary),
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
                  ),

                  // Editorial Azkar Card PageView
                  Expanded(
                    child: PageView.builder(
                      controller: _pageController,
                      physics: const BouncingScrollPhysics(),
                      onPageChanged: (index) {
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
                  Flexible(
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
                  const Gap(8),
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
                        ),
                        child: Text(
                          zekr['zekr']?.toString() ?? '',
                          textAlign: TextAlign.center,
                          textDirection: TextDirection.rtl,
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
                                            Icons.auto_awesome_rounded,
                                            size: 14,
                                            color: isDark
                                                ? Colors.white.withValues(
                                                    alpha: 0.85,
                                                  )
                                                : widget.primary,
                                          ),
                                          const Gap(6),
                                          Text(
                                            "功德与说明",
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
                  duration: const Duration(milliseconds: 110),
                  curve: Curves.easeOutCubic,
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
                      duration: const Duration(milliseconds: 240),
                      height: 58,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: pillColor,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: [
                          BoxShadow(
                            color: pillColor.withValues(alpha: 0.28),
                            blurRadius: 14,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 36,
                            height: 36,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                TweenAnimationBuilder<double>(
                                  tween: Tween(begin: 0.0, end: ringProgress),
                                  duration: const Duration(milliseconds: 240),
                                  curve: Curves.easeOutCubic,
                                  builder: (context, value, _) {
                                    return SizedBox(
                                      width: 36,
                                      height: 36,
                                      child: CircularProgressIndicator(
                                        value: value,
                                        strokeWidth: 3.5,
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
                                  duration: const Duration(milliseconds: 180),
                                  child: isDone
                                      ? const Icon(
                                          Icons.check_rounded,
                                          key: ValueKey("ring_done"),
                                          color: Colors.white,
                                          size: 20,
                                        )
                                      : FittedBox(
                                          key: ValueKey("ring_$currentCount"),
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            currentCount.toString(),
                                            style: const TextStyle(
                                              fontFamily: "NotoSans",
                                              color: Colors.white,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                              fontFeatures: [
                                                FontFeature.tabularFigures(),
                                              ],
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
