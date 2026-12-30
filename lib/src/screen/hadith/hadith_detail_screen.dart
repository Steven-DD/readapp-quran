import "package:al_furkan/src/screen/hadith/models/hadith_models.dart";
import "package:al_furkan/src/theme/app_colors.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:gap/gap.dart";
import "package:hive_ce_flutter/hive_flutter.dart";
import "package:share_plus/share_plus.dart";

class HadithDetailScreen extends StatefulWidget {
  final String categoryTitle;
  final List<HadithEntry> hadiths;
  final int initialIndex;

  const HadithDetailScreen({
    super.key,
    required this.categoryTitle,
    required this.hadiths,
    this.initialIndex = 0,
  });

  @override
  State<HadithDetailScreen> createState() => _HadithDetailScreenState();
}

class _HadithDetailScreenState extends State<HadithDetailScreen> {
  late int _currentIndex;
  late PageController _pageController;
  double _fontSize = 21.0;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.hadiths.isEmpty
        ? 0
        : widget.initialIndex.clamp(0, widget.hadiths.length - 1);
    _pageController = PageController(initialPage: _currentIndex);
    if (Hive.isBoxOpen("user")) {
      _fontSize = (Hive.box("user").get(
        "hadith_detail_font_size",
        defaultValue: 21.0,
      ) as num)
          .toDouble();
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _shareCurrent() {
    if (widget.hadiths.isEmpty) return;
    final h = widget.hadiths[_currentIndex];
    final buf = StringBuffer();
    if (h.hadeethAr.isNotEmpty) {
      buf.writeln(h.hadeethAr);
      buf.writeln();
    }
    buf.writeln(h.hadeeth);
    buf.writeln();
    if (h.attribution.isNotEmpty) {
      buf.write("出处：${h.attribution}");
      if (h.grade.isNotEmpty) buf.write(" · 等级：${h.grade}");
      buf.writeln();
    }
    buf.write("— 圣训百科 HadeethEnc.com");
    SharePlus.instance.share(ShareParams(text: buf.toString()));
  }

  void _copyCurrent() {
    if (widget.hadiths.isEmpty) return;
    final h = widget.hadiths[_currentIndex];
    final text = "${h.hadeethAr}\n\n${h.hadeeth}\n\n${h.attribution}（${h.grade}）";
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          "已复制圣训原文与译文",
          style: TextStyle(fontFamily: "NotoSans", fontWeight: FontWeight.w600),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showFontSizeSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final sheetBg = isDark ? AppColors.darkCard : AppColors.lightCard;
        final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
        final textColor =
            isDark ? AppColors.darkTextMain : AppColors.lightTextMain;

        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Container(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
              decoration: BoxDecoration(
                color: sheetBg,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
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
                    const Gap(18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "字号",
                          style: TextStyle(
                            fontFamily: "NotoSans",
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),
                        Text(
                          "${_fontSize.round()} pt",
                          style: TextStyle(
                            fontFamily: "NotoSans",
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: primary,
                          ),
                        ),
                      ],
                    ),
                    const Gap(10),
                    Slider(
                      value: _fontSize.clamp(16.0, 38.0),
                      min: 16,
                      max: 38,
                      activeColor: primary,
                      onChanged: (val) {
                        setState(() => _fontSize = val);
                        setSheetState(() {});
                      },
                      onChangeEnd: (val) {
                        if (Hive.isBoxOpen("user")) {
                          Hive.box("user").put("hadith_detail_font_size", val);
                        }
                      },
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final card = isDark ? AppColors.darkCard : AppColors.lightCard;
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final total = widget.hadiths.length;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text(
          widget.categoryTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: "NotoSans",
            color: textMain,
            fontWeight: FontWeight.w700,
            fontSize: 17,
          ),
        ),
        actions: [
          IconButton(
            tooltip: "字号",
            onPressed: _showFontSizeSheet,
            icon: Icon(Icons.text_fields_rounded, color: primary),
          ),
          IconButton(
            tooltip: "复制",
            onPressed: _copyCurrent,
            icon: Icon(Icons.copy_rounded, size: 20, color: primary),
          ),
          IconButton(
            tooltip: "分享",
            onPressed: _shareCurrent,
            icon: Icon(Icons.share_rounded, size: 20, color: primary),
          ),
        ],
      ),
      body: total == 0
          ? Center(
              child: Text(
                "暂无圣训内容",
                style: TextStyle(fontFamily: "NotoSans", color: textSub),
              ),
            )
          : Column(
              children: [
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    physics: const BouncingScrollPhysics(),
                    onPageChanged: (i) => setState(() => _currentIndex = i),
                    itemCount: total,
                    itemBuilder: (context, index) {
                      final h = widget.hadiths[index];
                      return _buildHadithPage(
                        h: h,
                        card: card,
                        border: border,
                        primary: primary,
                        textMain: textMain,
                        textSub: textSub,
                        isDark: isDark,
                      );
                    },
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: card,
                    border: Border(top: BorderSide(color: border)),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: "上一条",
                            onPressed: _currentIndex > 0
                                ? () => _pageController.previousPage(
                                      duration:
                                          const Duration(milliseconds: 280),
                                      curve: Curves.easeOutCubic,
                                    )
                                : null,
                            icon: const Icon(Icons.chevron_left_rounded),
                          ),
                          Expanded(
                            child: Text(
                              "${_currentIndex + 1} / $total",
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: "NotoSans",
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: textSub,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: "下一条",
                            onPressed: _currentIndex < total - 1
                                ? () => _pageController.nextPage(
                                      duration:
                                          const Duration(milliseconds: 280),
                                      curve: Curves.easeOutCubic,
                                    )
                                : null,
                            icon: const Icon(Icons.chevron_right_rounded),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildHadithPage({
    required HadithEntry h,
    required Color card,
    required Color border,
    required Color primary,
    required Color textMain,
    required Color textSub,
    required bool isDark,
  }) {
    final gradeColor = h.grade == "健全"
        ? const Color(0xFF16A34A)
        : (h.grade == "优良" ? const Color(0xFFD97706) : primary);

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Main Hadith Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (h.grade.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: gradeColor.withValues(
                            alpha: isDark ? 0.18 : 0.10,
                          ),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          h.gradeAr.isNotEmpty
                              ? "${h.grade} · ${h.gradeAr}"
                              : h.grade,
                          style: TextStyle(
                            fontFamily: "NotoSans",
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: gradeColor,
                          ),
                        ),
                      ),
                    if (h.attribution.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: primary.withValues(alpha: isDark ? 0.16 : 0.08),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          h.attribution,
                          style: TextStyle(
                            fontFamily: "NotoSans",
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: primary,
                          ),
                        ),
                      ),
                  ],
                ),
                if (h.hadeethAr.isNotEmpty) ...[
                  const Gap(18),
                  Text(
                    h.hadeethAr,
                    textDirection: TextDirection.rtl,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontFamily: "Amiri-Regular",
                      fontFamilyFallback: const ["AlQuranNeov5x1"],
                      fontSize: _fontSize,
                      height: 1.95,
                      color: textMain,
                    ),
                  ),
                ],
                const Gap(18),
                Divider(height: 1, color: border),
                const Gap(18),
                Text(
                  h.hadeeth,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: (_fontSize * 0.76).clamp(15.0, 22.0),
                    height: 1.82,
                    fontWeight: FontWeight.w500,
                    color: textMain,
                  ),
                ),
                const Gap(14),
                Text(
                  "权威来源：圣训百科 HadeethEnc.com",
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: 11.5,
                    color: textSub,
                  ),
                ),
              ],
            ),
          ),

          if (h.explanation.isNotEmpty) ...[
            const Gap(14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.menu_book_outlined, size: 17, color: primary),
                      const Gap(6),
                      Text(
                        "经学释义",
                        style: TextStyle(
                          fontFamily: "NotoSans",
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: primary,
                        ),
                      ),
                    ],
                  ),
                  const Gap(10),
                  Text(
                    h.explanation,
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 14.5,
                      height: 1.78,
                      color: textMain.withValues(alpha: isDark ? 0.88 : 0.86),
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (h.hints.isNotEmpty) ...[
            const Gap(14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.lightbulb_outline_rounded,
                          size: 17, color: primary),
                      const Gap(6),
                      Text(
                        "圣训教益",
                        style: TextStyle(
                          fontFamily: "NotoSans",
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: primary,
                        ),
                      ),
                    ],
                  ),
                  const Gap(10),
                  for (final hint in h.hints)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 7, right: 8),
                            child: Container(
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                color: primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              hint,
                              style: TextStyle(
                                fontFamily: "NotoSans",
                                fontSize: 14,
                                height: 1.7,
                                color: textMain.withValues(
                                  alpha: isDark ? 0.85 : 0.84,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
