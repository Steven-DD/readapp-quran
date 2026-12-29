import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:qcf_quran/qcf_quran.dart';
import 'package:qcf_quran/src/helpers/qcf_font_ready.dart';
// ignore: implementation_imports

/// Vertical slice (in unscaled canvas coordinates) representing one virtual sub-page.
class QcfPageSlice {
  final double top;
  final double bottom;

  const QcfPageSlice({required this.top, required this.bottom});

  double get height => math.max(0.0, bottom - top);
}

/// Complete virtual pagination layout for a Mushaf page, including slice
/// geometry and the 0-based sub-page index for each word of each verse.
class QcfPageVirtualLayout {
  final List<QcfPageSlice> slices;

  /// Map from `"surah:verse"` to the 0-based sub-page index for each 0-based word.
  final Map<String, List<int>> wordSubPages;

  const QcfPageVirtualLayout({
    required this.slices,
    required this.wordSubPages,
  });

  int subPageFor(int surah, int verse, {int? wordIndex}) {
    if (slices.length <= 1) return 0;
    final list = wordSubPages["$surah:$verse"];
    if (list == null || list.isEmpty) return 0;
    if (wordIndex == null) return list.first.clamp(0, slices.length - 1);
    final safeWord = wordIndex.clamp(0, list.length - 1);
    return list[safeWord].clamp(0, slices.length - 1);
  }
}

bool _isNonWordQcfChar(String char, {required bool isSpacer}) =>
    isSpacer || char == '\n' || char == '\r' || char.trim().isEmpty;

final RegExp _qcfInlineMarkPattern = RegExp(r'[\u06D6-\u06DB\u06E9]');
final Map<String, List<int>> _spokenWordToGlyphCache = {};

/// Maps 0-based spoken word index (from audio segments) to 0-based QCF glyph
/// index (excluding newlines, spacers, and verse-end symbol).
List<int> mapSpokenWordsToQcfGlyphIndices(
  String verseContent,
  int totalGlyphs,
) {
  if (totalGlyphs <= 0) return const [];
  final tokens = verseContent
      .trim()
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty)
      .toList();
  if (tokens.isEmpty) {
    return List<int>.generate(totalGlyphs, (i) => i);
  }

  final exactMap = <int>[];
  int glyphCursor = 0;
  for (final token in tokens) {
    final bool isStandaloneMarker =
        token == '۞' ||
        token == '۩' ||
        (token.length == 1 && _qcfInlineMarkPattern.hasMatch(token));
    if (isStandaloneMarker) {
      glyphCursor += 1;
      continue;
    }
    exactMap.add(glyphCursor);
    glyphCursor += 1;
    glyphCursor += _qcfInlineMarkPattern.allMatches(token).length;
  }

  if (exactMap.isNotEmpty && glyphCursor == totalGlyphs) {
    return exactMap;
  }

  final spokenCount = exactMap.isNotEmpty ? exactMap.length : tokens.length;
  if (spokenCount <= 1) return const [0];
  return List<int>.generate(spokenCount, (i) {
    final mapped = ((i * (totalGlyphs - 1)) / (spokenCount - 1)).round();
    return mapped.clamp(0, totalGlyphs - 1);
  });
}

List<int> _spokenWordToGlyphMapForVerse(
  int surah,
  int verse,
  int totalGlyphs,
) {
  final cacheKey = "$surah:$verse:$totalGlyphs";
  return _spokenWordToGlyphCache.putIfAbsent(cacheKey, () {
    final content = getVerse(surah, verse, verseEndSymbol: false);
    return mapSpokenWordsToQcfGlyphIndices(content, totalGlyphs);
  });
}

List<int> _mapWordOffsetsToSpokenWords(
  int surah,
  int verse,
  List<int> glyphOffsets,
) {
  if (glyphOffsets.isEmpty) return const [];
  final map = _spokenWordToGlyphMapForVerse(surah, verse, glyphOffsets.length);
  return [
    for (final gIdx in map) glyphOffsets[gIdx.clamp(0, glyphOffsets.length - 1)],
  ];
}

int _sliceIndexForY(List<QcfPageSlice> slices, double y) {
  if (slices.isEmpty) return 0;
  for (int i = 0; i < slices.length; i++) {
    if (y < slices[i].bottom) return i;
  }
  return slices.length - 1;
}

int _inlineSpanUtf16Length(InlineSpan span) {
  if (span is WidgetSpan) return 1;
  if (span is TextSpan) {
    int len = span.text?.length ?? 0;
    final children = span.children;
    if (children != null) {
      for (final child in children) {
        len += _inlineSpanUtf16Length(child);
      }
    }
    return len;
  }
  return 0;
}

Map<String, List<int>> _computeWordSubPages(
  TextPainter tp,
  List<QcfPageSlice> slices,
  Map<String, List<int>> verseWordOffsets,
) {
  final result = <String, List<int>>{};
  if (slices.length <= 1) {
    for (final entry in verseWordOffsets.entries) {
      result[entry.key] = List<int>.filled(entry.value.length, 0);
    }
    return result;
  }
  for (final entry in verseWordOffsets.entries) {
    final offsets = entry.value;
    final subPages = <int>[];
    for (final charOffset in offsets) {
      final boxes = tp.getBoxesForSelection(
        TextSelection(baseOffset: charOffset, extentOffset: charOffset + 1),
      );
      final double y;
      if (boxes.isNotEmpty) {
        final box = boxes.first;
        y = (box.top + box.bottom) * 0.5;
      } else {
        y = tp
            .getOffsetForCaret(TextPosition(offset: charOffset), Rect.zero)
            .dy;
      }
      subPages.add(_sliceIndexForY(slices, y));
    }
    result[entry.key] = subPages;
  }
  return result;
}

const double qcfOverlayTopInset = 64.0;
const double qcfOverlayBottomInset = 28.0;

List<QcfPageSlice> _groupLineMetricsIntoSlices(
  List<ui.LineMetrics> metrics,
  double maxCanvasSliceHeight,
  double totalHeight,
) {
  if (metrics.isEmpty ||
      !maxCanvasSliceHeight.isFinite ||
      maxCanvasSliceHeight <= 0) {
    return [QcfPageSlice(top: 0.0, bottom: math.max(1.0, totalHeight))];
  }

  final slices = <QcfPageSlice>[];
  double sliceTop = 0.0;
  double lastBottom = 0.0;
  double y = 0.0;

  for (final m in metrics) {
    final double lineTop = y;
    final double lineBottom = y + m.height;
    y = lineBottom;
    // Cut strictly between full lines whenever adding this line exceeds the viewport.
    if (lastBottom > sliceTop && (lineBottom - sliceTop) > maxCanvasSliceHeight) {
      slices.add(QcfPageSlice(top: sliceTop, bottom: lastBottom));
      sliceTop = lineTop;
    }
    lastBottom = math.max(lastBottom, lineBottom);
  }

  final double finalBottom = math.max(lastBottom, totalHeight);
  if (finalBottom > sliceTop || slices.isEmpty) {
    slices.add(QcfPageSlice(top: sliceTop, bottom: math.max(sliceTop + 1.0, finalBottom)));
  }
  return slices;
}

/// Computes line-aligned virtual sub-page slices for a given Mushaf page.
List<QcfPageSlice> computeQcfPageSlices({
  required int pageNumber,
  required double fontSize,
  required double pageWidth,
  required double pageHeight,
  required double shortestSide,
  required QcfThemeData theme,
  double sp = 1.0,
  double h = 1.0,
}) {
  return computeQcfPageLayout(
    pageNumber: pageNumber,
    fontSize: fontSize,
    pageWidth: pageWidth,
    pageHeight: pageHeight,
    shortestSide: shortestSide,
    theme: theme,
    sp: sp,
    h: h,
  ).slices;
}

/// Computes line-aligned virtual sub-page slices and per-word sub-page mappings.
QcfPageVirtualLayout computeQcfPageLayout({
  required int pageNumber,
  required double fontSize,
  required double pageWidth,
  required double pageHeight,
  required double shortestSide,
  required QcfThemeData theme,
  double sp = 1.0,
  double h = 1.0,
}) {
  if (pageNumber < 1 || pageNumber > 604) {
    return const QcfPageVirtualLayout(
      slices: [QcfPageSlice(top: 0.0, bottom: 1.0)],
      wordSubPages: {},
    );
  }
  final ranges = getPageData(pageNumber);
  final pageFont = "QCF_P${pageNumber.toString().padLeft(3, '0')}";
  final bool isTablet = shortestSide >= 600;
  final double contentScale = theme.contentScale.clamp(0.92, 1.16);
  final double baselineWidth = isTablet ? 640 : 470;
  final double fontScale = isTablet ? 1.30 : 1.18;
  final double baseFontSize = fontSize * fontScale;
  final double minFontSize = (pageNumber == 1 || pageNumber == 2) ? 24.0 : 18.0;
  final double effectiveFontSize = baseFontSize.clamp(minFontSize, 84.0);
  final bool isFirstPages = pageNumber == 1 || pageNumber == 2;
  final double finalHeight =
      isFirstPages ? 2.15 : (theme.verseHeight * (isTablet ? 0.93 : 0.96));
  final double adjustedBaselineWidth = baselineWidth / contentScale;
  final double fitScale =
      pageWidth > 0 ? pageWidth / adjustedBaselineWidth : 1.0;
  final double viewportHeight =
      math.max(120.0, pageHeight - qcfOverlayTopInset - qcfOverlayBottomInset);
  final double maxCanvasSliceHeight = viewportHeight / fitScale;

  final spans = <InlineSpan>[];
  final placeholders = <PlaceholderDimensions>[];
  final verseWordOffsets = <String, List<int>>{};
  int utf16Offset = 0;
  final double headerHeight =
      ((isTablet ? theme.headerWidthLarge : theme.headerWidthSmall) *
              theme.headerScale *
              0.15)
          .clamp(46.0, 96.0);

  for (final r in ranges) {
    final surah = int.parse(r['surah'].toString());
    final start = int.parse(r['start'].toString());
    final end = int.parse(r['end'].toString());
    for (int v = start; v <= end; v++) {
      if (v == start && v == 1) {
        if (theme.showHeader) {
          spans.add(
            const WidgetSpan(child: SizedBox.shrink()),
          );
          utf16Offset += 1;
          placeholders.add(
            PlaceholderDimensions(
              size: Size(adjustedBaselineWidth - 8.0, headerHeight),
              alignment: PlaceholderAlignment.bottom,
            ),
          );
        }
        if (theme.showBasmala && pageNumber != 1 && pageNumber != 187) {
          const basmalaText = " ﱁ  ﱂﱃﱄ\n";
          spans.add(
            TextSpan(
              text: basmalaText,
              style: TextStyle(
                fontFamily: "QCF_P001",
                fontSize: (isTablet
                        ? theme.basmalaFontSizeLarge
                        : theme.basmalaFontSizeSmall) *
                    sp,
                color: theme.basmalaColor,
              ),
            ),
          );
          utf16Offset += basmalaText.length;
        }
      }
      final rawQcf = getVerseQCF(surah, v, verseEndSymbol: false);
      final isFirstVerseOnPage = (v == ranges[0]['start']);
      final bool hasFirstVerseSpacer = isFirstVerseOnPage && rawQcf.length > 1;
      final String qcfText = hasFirstVerseSpacer
          ? "${rawQcf.substring(0, 1)}\u200A${rawQcf.substring(1)}"
          : rawQcf;
      final glyphOffsets = <int>[];
      for (int i = 0; i < qcfText.length; i++) {
        final char = qcfText[i];
        final isSpacer = hasFirstVerseSpacer && i == 1;
        if (!_isNonWordQcfChar(char, isSpacer: isSpacer)) {
          glyphOffsets.add(utf16Offset + i);
        }
      }
      verseWordOffsets["$surah:$v"] = _mapWordOffsetsToSpokenWords(
        surah,
        v,
        glyphOffsets,
      );
      spans.add(
        TextSpan(
          text: qcfText,
          style: TextStyle(
            fontFamily: pageFont,
            fontSize: effectiveFontSize,
            color: theme.verseTextColor,
            height: finalHeight,
          ),
        ),
      );
      utf16Offset += qcfText.length;
      final verseNumText = getVerseNumberQCF(surah, v);
      spans.add(
        TextSpan(
          text: verseNumText,
          style: TextStyle(
            fontFamily: pageFont,
            fontSize: effectiveFontSize,
            color: theme.verseNumberColor,
            height: theme.verseNumberHeight * h,
          ),
        ),
      );
      utf16Offset += verseNumText.length;
    }
  }

  final tp = TextPainter(
    text: TextSpan(
      children: spans,
      style: TextStyle(
        fontSize: effectiveFontSize,
        height: finalHeight,
        letterSpacing: theme.letterSpacing,
        wordSpacing: theme.wordSpacing,
      ),
    ),
    textDirection: TextDirection.rtl,
    textAlign: TextAlign.center,
    locale: const Locale("ar"),
  )..setPlaceholderDimensions(placeholders);
  tp.layout(maxWidth: adjustedBaselineWidth - 8.0);
  final metrics = tp.computeLineMetrics();
  final totalHeight = tp.height;
  final slices = _groupLineMetricsIntoSlices(
    metrics,
    maxCanvasSliceHeight,
    totalHeight + 15.0,
  );
  final wordSubPages = _computeWordSubPages(tp, slices, verseWordOffsets);
  tp.dispose();

  return QcfPageVirtualLayout(slices: slices, wordSubPages: wordSubPages);
}

///
/// Use this if you want to build your own [PageView] or layout
/// and need granular control over each page's state and rendering.
///
/// 内容超出页面高度时的处理策略。
enum QcfPageOverflow {
  /// 收缩字号以适应页面（旧行为，安全兜底）。
  shrink,

  /// 保持用户字号，超出部分由页内纵向滚动承接。
  /// 适用于横向翻页布局（单页/双页），保证"调大字号"始终生效。
  scroll,

  /// 保持用户字号，按完整排版行切分为多个水平虚拟子页。
  virtualPage,
}

class QcfPage extends StatelessWidget {
  /// The 1-based page number (1..604).
  final int pageNumber;

  /// Theme configuration for styling the page.
  final QcfThemeData theme;

  /// Optional font size override.
  final double? fontSize;

  /// 内容超出页面高度时的处理策略，默认 [QcfPageOverflow.shrink]。
  final QcfPageOverflow overflowMode;

  /// 虚拟翻页模式下的 0-based 子页索引。
  final int subPageIndex;

  /// 虚拟翻页模式下父级已知的总子页数。
  final int subPageCount;

  /// 可选的预计算切片，避免重复排版测量。
  final List<QcfPageSlice>? precomputedSlices;

  /// 虚拟翻页模式下子页总数变化回调。
  final void Function(int pageNumber, int count)? onSubPageCountChanged;

  /// 是否在本次排版后计算并上报精确的 [QcfPageVirtualLayout]。
  final bool reportVirtualLayout;

  /// 虚拟翻页模式下精确切片及逐词子页映射回调。
  final void Function(int pageNumber, QcfPageVirtualLayout layout)?
  onVirtualLayoutComputed;

  /// 内容渲染高度（逻辑像素，含底部留白）回调。
  /// 用于外部布局（如连续滚动模式）按内容自适应每页高度。
  final ValueChanged<double>? onContentHeightChanged;

  /// Scaling factor for screen width/pixel density (default 1.0).
  /// Used for responsive sizing of fonts and layout.
  final double sp;

  /// Scaling factor for screen height (default 1.0).
  /// Used for responsive vertical spacing.
  final double h;

  /// Callback when a verse is long-pressed.
  final void Function(int surahNumber, int verseNumber)? onLongPress;

  /// Callback when long-press ends.
  final void Function(int surahNumber, int verseNumber)? onLongPressUp;

  /// Callback when long-press is cancelled.
  final void Function(int surahNumber, int verseNumber)? onLongPressCancel;

  /// Callback when long-press starts (includes details).
  final void Function(
    int surahNumber,
    int verseNumber,
    LongPressStartDetails details,
  )?
  onLongPressDown;

  /// Callback when a verse is tapped.
  final void Function(int surahNumber, int verseNumber)? onTap;

  /// Callback when a verse is double-tapped.
  final void Function(int surahNumber, int verseNumber)? onDoubleTap;

  /// Callback when a verse is touched down (finger placed).
  /// Useful for immediate highlighting.
  final void Function(int surahNumber, int verseNumber, TapDownDetails details)?
  onTapDown;

  /// Optional callback to customize verse background color dynamically.
  /// This takes precedence over [theme.verseBackgroundColor] if provided.
  final Color? Function(int surahNumber, int verseNumber)? verseBackgroundColor;

  /// Whether to render the page using Tajweed colored text.
  final bool showTajweed;

  /// Callback to get Tajweed words list for a specific verse.
  final List<String> Function(int surahNumber, int verseNumber)?
  tajweedWordsBuilder;

  /// Callback to get highlights for a specific verse.
  final List<HighlightRange> Function(int surahNumber, int verseNumber)?
  highlightsBuilder;

  const QcfPage({
    super.key,
    required this.pageNumber,
    this.theme = const QcfThemeData(),
    this.fontSize,
    this.overflowMode = QcfPageOverflow.shrink,
    this.subPageIndex = 0,
    this.subPageCount = 1,
    this.precomputedSlices,
    this.onSubPageCountChanged,
    this.reportVirtualLayout = false,
    this.onVirtualLayoutComputed,
    this.onContentHeightChanged,
    this.sp = 1.0,
    this.h = 1.0,
    this.onLongPress,
    this.onLongPressUp,
    this.onLongPressCancel,
    this.onLongPressDown,
    this.onTap,
    this.onDoubleTap,
    this.onTapDown,
    this.verseBackgroundColor,
    this.showTajweed = false,
    this.tajweedWordsBuilder,
    this.highlightsBuilder,
  });

  @override
  Widget build(BuildContext context) {
    // Validate page number
    if (pageNumber < 1 || pageNumber > 604) {
      return Center(child: Text('Invalid page number: $pageNumber'));
    }

    return QcfFontReady(
      pages: <int>{1, pageNumber},
      placeholder: ColoredBox(color: theme.pageBackgroundColor),
      builder: (context) {
        final ranges = getPageData(pageNumber);
        final pageFont = "QCF_P${pageNumber.toString().padLeft(3, '0')}";

        // —— 整页纯文本（用于实测内容高度，见下方"字号自适应上限"）——
        final StringBuffer measureBuffer = StringBuffer();
        bool pageHasBasmala = false;
        for (final r in ranges) {
          final int mSurah = int.parse(r['surah'].toString());
          final int mStart = int.parse(r['start'].toString());
          final int mEnd = int.parse(r['end'].toString());
          for (int v = mStart; v <= mEnd; v++) {
            if (v == mStart && v == 1) {
              if (theme.showBasmala &&
                  pageNumber != 1 &&
                  pageNumber != 187 &&
                  mSurah != 95 &&
                  mSurah != 97) {
                pageHasBasmala = true;
              }
            }
            measureBuffer.write(getVerseQCF(mSurah, v, verseEndSymbol: false));
            measureBuffer.write(getVerseNumberQCF(mSurah, v));
          }
        }
        final String measureText = measureBuffer.toString();

        // 字号自适应上限需要页面实际尺寸，LayoutBuilder 提前到内容构建之前。
        return LayoutBuilder(
          builder: (context, constraints) {
        final size = MediaQuery.sizeOf(context);
        final isTablet = size.shortestSide >= 600;
        final contentScale = theme.contentScale.clamp(0.92, 1.16);

        final double baselineWidth = isTablet ? 640 : 470;
        final double fontScale = isTablet ? 1.30 : 1.18;
        final double baseFontSize =
            (fontSize ?? getFontSize(pageNumber, baselineWidth)) * fontScale;

        // 注意：不要用屏幕宽度派生字号下限（如 size.width * 0.045）。
        // 画布宽度是固定的（baselineWidth，再由 FittedBox fitWidth 归一化），
        // 随屏宽增长的下限会在横屏手机/平板/桌面上超过 baseFontSize，
        // 把用户滑块的大半区间钳死成同一个值（表现为"调大字号无效"）。
        // 改用绝对保护范围：只防退化极小值，并给放大留足空间。
        final double minFontSize = (pageNumber == 1 || pageNumber == 2)
            ? 24.0
            : 18.0;
        final double finalFontSize = baseFontSize.clamp(minFontSize, 84.0);
        final bool isFirstPages = pageNumber == 1 || pageNumber == 2;
        final double finalHeight =
            isFirstPages
                ? 2.15
                : (theme.verseHeight * (isTablet ? 0.93 : 0.96));
        final adjustedBaselineWidth = baselineWidth / contentScale;

        // —— 画布缩放系数：只按宽度比缩放（fitWidth 语义），高度约束不参与 ——
        final double pageW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : adjustedBaselineWidth;
        final double pageH = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : 800.0;
        final double fitScale = pageW > 0
            ? pageW / adjustedBaselineWidth
            : 1.0;

        // —— 每页字号自适应上限 ——
        // 画布宽固定时，字号变大 ⇒ 行数变多 ⇒ 内容高度近似按平方增长。
        // 用 TextPainter 实测当前字号下的内容高度，若渲染后超出页面高度，
        // 按 sqrt(可用高度/实测高度) 收缩字号，保证整页经文可见、不被裁切。
        double measureCanvasHeight(double fontSize) {
          final TextPainter tp = TextPainter(
            text: TextSpan(
              text: measureText,
              style: TextStyle(
                fontFamily: pageFont,
                fontSize: fontSize,
                height: finalHeight,
                color: theme.verseTextColor,
                letterSpacing: theme.letterSpacing,
                wordSpacing: theme.wordSpacing,
              ),
            ),
            textDirection: TextDirection.rtl,
            locale: const Locale("ar"),
          )..layout(maxWidth: adjustedBaselineWidth - 8.0);
          final double height = tp.height;
          tp.dispose();
          return height;
        }

        double effectiveFontSize = finalFontSize;
        final double firstPagesSpacerFactor =
            (pageNumber == 1 || pageNumber == 2)
            ? theme.firstPagesTopSpacerFactor
            : 0.0;
        double extraFixedHeight =
            (pageHasBasmala ? effectiveFontSize * finalHeight : 0) +
            firstPagesSpacerFactor * MediaQuery.sizeOf(context).height;
        double measuredCanvasHeight =
            measureCanvasHeight(effectiveFontSize) + extraFixedHeight;
        // shrink 模式：超页时收缩字号适应页面；
        // scroll 模式：不收缩，保持用户字号，超出部分由页内滚动承接。
        if (overflowMode == QcfPageOverflow.shrink &&
            constraints.maxHeight.isFinite &&
            measuredCanvasHeight > 0) {
          // 与旧 FittedBox 行为对齐：可用高度 = 页面高度 − 画布底部 padding。
          final double usableHeight = pageH - 15.0 * fitScale;
          for (var i = 0; i < 3; i++) {
            final double rendered = measuredCanvasHeight * fitScale;
            if (rendered <= usableHeight) break;
            effectiveFontSize *= math.sqrt(usableHeight / rendered);
            extraFixedHeight =
                (pageHasBasmala ? effectiveFontSize * finalHeight : 0) +
                firstPagesSpacerFactor * MediaQuery.sizeOf(context).height;
            measuredCanvasHeight =
                measureCanvasHeight(effectiveFontSize) + extraFixedHeight;
          }
        }

        final double estHeaderH =
            ((isTablet ? theme.headerWidthLarge : theme.headerWidthSmall) *
                    theme.headerScale *
                    0.15)
                .clamp(46.0, 96.0);
        final verseSpans = <InlineSpan>[];
        final bool shouldTrackWordOffsets =
            overflowMode == QcfPageOverflow.virtualPage &&
            reportVirtualLayout &&
            onVirtualLayoutComputed != null;
        final verseWordOffsets = <String, List<int>>{};
        int utf16Offset = 0;

        void addVerseSpan(InlineSpan span) {
          verseSpans.add(span);
          if (shouldTrackWordOffsets) {
            utf16Offset += _inlineSpanUtf16Length(span);
          }
        }

        final firstPagesSpacer =
            (pageNumber == 1 || pageNumber == 2)
                ? theme.firstPagesTopSpacerFactor
                : 0.0;
        if (firstPagesSpacer > 0) {
          addVerseSpan(
            WidgetSpan(
              child: SizedBox(
                height: MediaQuery.of(context).size.height * firstPagesSpacer,
              ),
            ),
          );
        }
        for (final r in ranges) {
          final surah = int.parse(r['surah'].toString());
          final start = int.parse(r['start'].toString());
          final end = int.parse(r['end'].toString());

          for (int v = start; v <= end; v++) {
            if (v == start && v == 1) {
              if (theme.showHeader) {
                addVerseSpan(
                  WidgetSpan(
                    child: overflowMode == QcfPageOverflow.virtualPage
                        ? SizedBox(
                            width: adjustedBaselineWidth - 8.0,
                            height: estHeaderH,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: SizedBox(
                                width: adjustedBaselineWidth - 8.0,
                                child: HeaderWidget(
                                  suraNumber: surah,
                                  theme: theme,
                                ),
                              ),
                            ),
                          )
                        : HeaderWidget(suraNumber: surah, theme: theme),
                  ),
                );
              }
              if (theme.showBasmala && pageNumber != 1 && pageNumber != 187) {
                // Check for custom Basmala builder
                if (theme.basmalaBuilder != null) {
                  addVerseSpan(
                    WidgetSpan(
                      child: theme.basmalaBuilder!(surah),
                      alignment: PlaceholderAlignment.middle,
                    ),
                  );
                  // Add a newline after custom builder to maintain layout flow if needed
                  // or let the builder handle it. Usually basmala is a block.
                  // We'll add a newline ensuring separation.
                  addVerseSpan(const TextSpan(text: "\n"));
                } else {
                  if (surah != 97 && surah != 95) {
                    addVerseSpan(
                      TextSpan(
                        text: " ﱁ  ﱂﱃﱄ\n",
                        style: TextStyle(
                          fontFamily: "QCF_P001",
                          fontSize:
                              getScreenType(context) == ScreenType.large
                                  ? (theme.basmalaFontSizeLarge * sp).sp
                                  : (theme.basmalaFontSizeSmall * sp).sp,
                          color: theme.basmalaColor,
                        ),
                      ),
                    );
                  } else {
                    addVerseSpan(
                      TextSpan(
                        text: "齃𧻓𥳐龎\n",
                        style: TextStyle(
                          fontFamily: "QCF_BSML",
                          package: 'qcf_quran',
                          fontSize:
                              getScreenType(context) == ScreenType.large
                                  ? (theme.basmalaSpecialFontSizeLarge * sp).sp
                                  : (theme.basmalaSpecialFontSizeSmall * sp).sp,
                          color: theme.basmalaColor,
                        ),
                      ),
                    );
                  }
                }
              }
            }

            // Gesture Handling
            GestureRecognizer? recognizer;
            final bool hasAnyGesture =
                onTap != null ||
                onTapDown != null ||
                onDoubleTap != null ||
                onLongPress != null ||
                onLongPressDown != null ||
                onLongPressUp != null ||
                onLongPressCancel != null;
            if (hasAnyGesture) {
              recognizer = _VerseGestureRecognizer(
                onTap: onTap != null ? () => onTap!.call(surah, v) : null,
                onDoubleTap:
                    onDoubleTap != null
                        ? () => onDoubleTap!.call(surah, v)
                        : null,
                onTapDown:
                    onTapDown != null
                        ? (d) => onTapDown!.call(surah, v, d)
                        : null,
                onLongPress:
                    onLongPress != null
                        ? () => onLongPress!.call(surah, v)
                        : null,
                onLongPressDown:
                    onLongPressDown != null
                        ? (d) => onLongPressDown!.call(surah, v, d)
                        : null,
                onLongPressUp:
                    onLongPressUp != null
                        ? () => onLongPressUp!.call(surah, v)
                        : null,
                onLongPressCancel:
                    onLongPressCancel != null
                        ? () => onLongPressCancel!.call(surah, v)
                        : null,
              );
            }

            final verseBgColor =
                theme.verseBackgroundColor?.call(surah, v) ??
                verseBackgroundColor?.call(surah, v);

            // Verse Number Logic
            InlineSpan verseNumberSpan;
            if (theme.verseNumberBuilder != null) {
              verseNumberSpan = theme.verseNumberBuilder!(
                surah,
                v,
                getVerseNumberQCF(surah, v),
              );
            } else {
              verseNumberSpan = TextSpan(
                text: getVerseNumberQCF(surah, v),
                style: TextStyle(
                  fontFamily: pageFont,
                  color: theme.verseNumberColor,
                  height: (theme.verseNumberHeight * h).h,
                  backgroundColor:
                      theme.verseNumberBackgroundColor ?? verseBgColor,
                ),
              );
            }

            if (showTajweed && tajweedWordsBuilder != null) {
              final words = tajweedWordsBuilder!(surah, v);

              // Important: if tajweed words aren't available (empty), fallback to
              // standard QCF rendering. Otherwise only the verse number glyph will
              // be rendered which makes the mushaf look like "numbers only".
              if (words.isNotEmpty) {
                final isLightMode =
                    Theme.of(context).brightness == Brightness.light;
                final defaultStyle = TextStyle(
                  fontFamily: "QPC_Hafs",
                  fontSize: effectiveFontSize,
                  height: finalHeight.h,
                  color: theme.verseTextColor,
                );

                final highlights = highlightsBuilder?.call(surah, v);
                final wordOffsets = shouldTrackWordOffsets ? <int>[] : null;
                final spans = List<InlineSpan>.generate(words.length, (index) {
                  final hl =
                      highlights
                          ?.where((h) => h.wordIndex == index)
                          .firstOrNull;

                  final tajweedSpan = parseTajweedWord(
                    wordWithTajweed: words[index],
                    wordIndex: index,
                    baseStyle: defaultStyle.copyWith(
                      backgroundColor: hl?.color,
                    ),
                    isLight: isLightMode,
                    enableTajweed: true, // It is already checked by showTajweed
                  );

                  final wrapped = TextSpan(
                    children: [tajweedSpan, const TextSpan(text: " ")],
                    recognizer: recognizer,
                    style:
                        verseBgColor != null
                            ? TextStyle(backgroundColor: verseBgColor)
                            : null,
                  );
                  if (wordOffsets != null) {
                    wordOffsets.add(utf16Offset);
                    utf16Offset += _inlineSpanUtf16Length(wrapped);
                  }
                  return wrapped;
                });
                if (wordOffsets != null) {
                  verseWordOffsets["$surah:$v"] = wordOffsets;
                }

                verseSpans.addAll(spans);
              } else {
                final highlights = highlightsBuilder?.call(surah, v);
                final rawQcf = getVerseQCF(surah, v, verseEndSymbol: false);
                final isFirstVerseOnPage = (v == ranges[0]["start"]);
                final bool hasFirstVerseSpacer =
                    isFirstVerseOnPage && rawQcf.length > 1;
                final String qcfText =
                    hasFirstVerseSpacer
                        ? "${rawQcf.substring(0, 1)}\u200A${rawQcf.substring(1)}"
                        : rawQcf;
                if (shouldTrackWordOffsets) {
                  final glyphOffsets = <int>[];
                  for (int i = 0; i < qcfText.length; i++) {
                    final isSpacer = hasFirstVerseSpacer && i == 1;
                    if (!_isNonWordQcfChar(qcfText[i], isSpacer: isSpacer)) {
                      glyphOffsets.add(utf16Offset + i);
                    }
                  }
                  verseWordOffsets["$surah:$v"] = _mapWordOffsetsToSpokenWords(
                    surah,
                    v,
                    glyphOffsets,
                  );
                }

                if (highlights != null && highlights.isNotEmpty) {
                  int totalGlyphs = 0;
                  for (int i = 0; i < qcfText.length; i++) {
                    final isSpacer = hasFirstVerseSpacer && i == 1;
                    if (!_isNonWordQcfChar(qcfText[i], isSpacer: isSpacer)) {
                      totalGlyphs++;
                    }
                  }
                  final spokenToGlyph = _spokenWordToGlyphMapForVerse(
                    surah,
                    v,
                    totalGlyphs,
                  );
                  final glyphHighlightColors = <int, Color>{};
                  for (final h in highlights) {
                    if (h.color == null || spokenToGlyph.isEmpty) continue;
                    final safeWord = h.wordIndex.clamp(
                      0,
                      spokenToGlyph.length - 1,
                    );
                    glyphHighlightColors[spokenToGlyph[safeWord]] = h.color!;
                  }
                  int charIndex = 0;
                  for (int i = 0; i < qcfText.length; i++) {
                    final char = qcfText[i];
                    final isSpacer = hasFirstVerseSpacer && i == 1;
                    final isNonWord = _isNonWordQcfChar(
                      char,
                      isSpacer: isSpacer,
                    );
                    final hlColor =
                        isNonWord ? null : glyphHighlightColors[charIndex];

                    addVerseSpan(
                      TextSpan(
                        text: char,
                        recognizer: recognizer,
                        style: TextStyle(
                          fontFamily: pageFont,
                          fontSize: effectiveFontSize,
                          color: theme.verseTextColor,
                          height: finalHeight,
                          backgroundColor: hlColor ?? verseBgColor,
                        ),
                      ),
                    );

                    if (!isNonWord) {
                      charIndex++;
                    }
                  }
                } else {
                  addVerseSpan(
                    TextSpan(
                      text: qcfText,
                      recognizer: recognizer,
                      style: TextStyle(
                        fontFamily: pageFont,
                        fontSize: effectiveFontSize,
                        color: theme.verseTextColor,
                        height: finalHeight,
                        backgroundColor: verseBgColor,
                      ),
                    ),
                  );
                }
              }
            } else {
              final highlights = highlightsBuilder?.call(surah, v);
              final rawQcf = getVerseQCF(surah, v, verseEndSymbol: false);
              final isFirstVerseOnPage = (v == ranges[0]['start']);
              final bool hasFirstVerseSpacer =
                  isFirstVerseOnPage && rawQcf.length > 1;
              final String qcfText =
                  hasFirstVerseSpacer
                      ? "${rawQcf.substring(0, 1)}\u200A${rawQcf.substring(1)}"
                      : rawQcf;
              if (shouldTrackWordOffsets) {
                final glyphOffsets = <int>[];
                for (int i = 0; i < qcfText.length; i++) {
                  final isSpacer = hasFirstVerseSpacer && i == 1;
                  if (!_isNonWordQcfChar(qcfText[i], isSpacer: isSpacer)) {
                    glyphOffsets.add(utf16Offset + i);
                  }
                }
                verseWordOffsets["$surah:$v"] = _mapWordOffsetsToSpokenWords(
                  surah,
                  v,
                  glyphOffsets,
                );
              }

              if (highlights != null && highlights.isNotEmpty) {
                // Map spoken word indices onto QCF glyph indices so inline waqf/sajda
                // marks and standalone Rub-el-Hizb markers do not shift highlighting.
                int totalGlyphs = 0;
                for (int i = 0; i < qcfText.length; i++) {
                  final isSpacer = hasFirstVerseSpacer && i == 1;
                  if (!_isNonWordQcfChar(qcfText[i], isSpacer: isSpacer)) {
                    totalGlyphs++;
                  }
                }
                final spokenToGlyph = _spokenWordToGlyphMapForVerse(
                  surah,
                  v,
                  totalGlyphs,
                );
                final glyphHighlightColors = <int, Color>{};
                for (final h in highlights) {
                  if (h.color == null || spokenToGlyph.isEmpty) continue;
                  final safeWord = h.wordIndex.clamp(
                    0,
                    spokenToGlyph.length - 1,
                  );
                  glyphHighlightColors[spokenToGlyph[safeWord]] = h.color!;
                }
                int charIndex = 0;
                for (int i = 0; i < qcfText.length; i++) {
                  final char = qcfText[i];
                  // Skip zero-width spacer, newlines, and whitespace so highlight indices match word numbers.
                  final isSpacer = hasFirstVerseSpacer && i == 1;
                  final isNonWord = _isNonWordQcfChar(
                    char,
                    isSpacer: isSpacer,
                  );
                  final hlColor =
                      isNonWord ? null : glyphHighlightColors[charIndex];

                  addVerseSpan(
                    TextSpan(
                      text: char,
                      recognizer: recognizer,
                      style: TextStyle(
                        fontFamily: pageFont,
                        fontSize: effectiveFontSize,
                        color: theme.verseTextColor,
                        height: finalHeight,
                        backgroundColor: hlColor ?? verseBgColor,
                      ),
                    ),
                  );

                  if (!isNonWord) {
                    charIndex++;
                  }
                }
              } else {
                addVerseSpan(
                  TextSpan(
                    text: qcfText,
                    recognizer: recognizer,
                    style: TextStyle(
                      fontFamily: pageFont,
                      fontSize: effectiveFontSize,
                      color: theme.verseTextColor,
                      height: finalHeight,
                      backgroundColor: verseBgColor,
                    ),
                  ),
                );
              }
            }

            addVerseSpan(verseNumberSpan);
          }
        }

        final pageOverlayTop = theme.pageTopOverlayBuilder?.call(
          pageNumber,
          int.parse(ranges.first['surah'].toString()),
          int.parse(ranges.first['start'].toString()),
        );

        final pageOverlayBottom = theme.pageBottomOverlayBuilder?.call(
          pageNumber,
          int.parse(ranges.first['surah'].toString()),
          int.parse(ranges.first['start'].toString()),
        );

        // —— 核心修复 ——
        // 旧实现：FittedBox 的目标尺寸受页面高度约束（constrainSizeAndAttempt-
        // ToPreserveAspectRatio），内容一旦高于页面，整个画布被等比缩小，字号
        // 增大的效果被完全抵消——表现为"调大字号无效、每行只剩几个字"。
        // 现在画布只按宽度比（fitScale）缩放：
        //   · shrink 模式：字号自适应收缩以适应页面（安全兜底）；
        //   · scroll 模式：保持用户字号，超出部分由页内纵向滚动承接。
        final double renderedContentHeight =
            (measuredCanvasHeight + 15.0) * fitScale;
        // scroll 模式下视口避开页头/页尾悬浮层（pageOverlayTop/Bottom），
        // 滚动内容不会与页头页尾重叠。
        const double overlayTopInset = qcfOverlayTopInset;
        const double overlayBottomInset = qcfOverlayBottomInset;
        final double viewportHeight =
            (overflowMode == QcfPageOverflow.scroll ||
                    overflowMode == QcfPageOverflow.virtualPage)
            ? math.max(120.0, pageH - overlayTopInset - overlayBottomInset)
            : pageH;

        List<QcfPageSlice> slices = const [];
        double effectiveCanvasHeight = measuredCanvasHeight + 15.0;
        if (overflowMode == QcfPageOverflow.virtualPage) {
          final maxCanvasSliceHeight = viewportHeight / fitScale;
          // Always measure QcfPage's own rootSpan so slice coordinates match
          // the painted Text.rich paragraph 1:1 (avoiding precomputed drift).
          final placeholderDims = <PlaceholderDimensions>[];
          void collectPlaceholders(InlineSpan span) {
            if (span is WidgetSpan) {
              final child = span.child;
              if (child is HeaderWidget) {
                placeholderDims.add(
                  PlaceholderDimensions(
                    size: Size(adjustedBaselineWidth - 8.0, estHeaderH),
                    alignment: span.alignment,
                  ),
                );
              } else if (child is SizedBox && child.height != null) {
                placeholderDims.add(
                  PlaceholderDimensions(
                    size: Size(
                      child.width ?? adjustedBaselineWidth - 8.0,
                      child.height!,
                    ),
                    alignment: span.alignment,
                  ),
                );
              } else {
                placeholderDims.add(
                  PlaceholderDimensions(
                    size: const Size(8.0, 8.0),
                    alignment: span.alignment,
                  ),
                );
              }
            } else if (span is TextSpan && span.children != null) {
              for (final c in span.children!) {
                collectPlaceholders(c);
              }
            }
          }

          final rootSpan = TextSpan(
            children: verseSpans,
            style: TextStyle(
              fontSize: effectiveFontSize,
              height: finalHeight,
              letterSpacing: theme.letterSpacing,
              wordSpacing: theme.wordSpacing,
            ),
          );
          collectPlaceholders(rootSpan);
          final sliceTp = TextPainter(
            text: rootSpan,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.center,
            textScaler: MediaQuery.textScalerOf(context),
            locale: const Locale("ar"),
          )..setPlaceholderDimensions(placeholderDims);
          sliceTp.layout(maxWidth: adjustedBaselineWidth - 8.0);
          effectiveCanvasHeight = math.max(
            effectiveCanvasHeight,
            sliceTp.height + 15.0,
          );
          slices = _groupLineMetricsIntoSlices(
            sliceTp.computeLineMetrics(),
            maxCanvasSliceHeight,
            effectiveCanvasHeight,
          );
          if (shouldTrackWordOffsets) {
            final wordSubPages = _computeWordSubPages(
              sliceTp,
              slices,
              verseWordOffsets,
            );
            final layoutCb = onVirtualLayoutComputed!;
            final reportedLayout = QcfPageVirtualLayout(
              slices: slices,
              wordSubPages: wordSubPages,
            );
            WidgetsBinding.instance.addPostFrameCallback((_) {
              layoutCb(pageNumber, reportedLayout);
            });
          }
          sliceTp.dispose();
          if (slices.isNotEmpty) {
            effectiveCanvasHeight = math.max(
              effectiveCanvasHeight,
              slices.last.bottom + 15.0,
            );
          }
          final cb = onSubPageCountChanged;
          if (cb != null && slices.length != subPageCount) {
            final int reported = slices.length;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              cb(pageNumber, reported);
            });
          }
        }

        final double effectiveRenderedContentHeight =
            effectiveCanvasHeight * fitScale;
        final bool contentFitsVertically =
            overflowMode == QcfPageOverflow.virtualPage
                ? slices.length <= 1
                : renderedContentHeight <= viewportHeight;
        final bool useInnerScroll =
            !contentFitsVertically && overflowMode == QcfPageOverflow.scroll;
        final bool useVirtualSlice =
            !contentFitsVertically &&
            overflowMode == QcfPageOverflow.virtualPage &&
            slices.isNotEmpty;

        // 向外部布局（连续滚动模式）上报内容渲染高度，供其自适应每页高度。
        final ValueChanged<double>? heightCallback = onContentHeightChanged;
        if (heightCallback != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            heightCallback(renderedContentHeight);
          });
        }

        final Widget canvas = ColoredBox(
          color: theme.pageBackgroundColor,
          child: Padding(
            padding: const EdgeInsets.only(
              left: 4.0,
              right: 4.0,
              bottom: 15.0,
            ),
            child: ExcludeSemantics(
              child: Text.rich(
                TextSpan(children: verseSpans),
                locale: const Locale("ar"),
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontSize: effectiveFontSize,
                  color: theme.verseTextColor,
                  height: finalHeight,
                  letterSpacing: theme.letterSpacing,
                  wordSpacing: theme.wordSpacing,
                ),
              ),
            ),
          ),
        );

        final Widget pageContent = useVirtualSlice
            ? Builder(
                builder: (context) {
                  final safeIdx = subPageIndex.clamp(0, slices.length - 1);
                  final slice = slices[safeIdx];
                  final double sliceRenderedH = (slice.height * fitScale).clamp(
                    1.0,
                    viewportHeight,
                  );
                  return Align(
                    alignment: Alignment.topCenter,
                    child: ClipRect(
                      child: SizedBox(
                        width: pageW,
                        height: sliceRenderedH,
                        child: OverflowBox(
                          alignment: Alignment.topCenter,
                          minWidth: pageW,
                          maxWidth: pageW,
                          minHeight: 0,
                          maxHeight: double.infinity,
                          child: Transform.translate(
                            offset: Offset(0, -slice.top * fitScale),
                            child: SizedBox(
                              width: pageW,
                              height: effectiveRenderedContentHeight,
                              child: FittedBox(
                                fit: BoxFit.fitWidth,
                                alignment: Alignment.topCenter,
                                child: SizedBox(
                                  width: adjustedBaselineWidth,
                                  child: canvas,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              )
            : useInnerScroll
            ? // 页内纵向滚动：字号完整保留用户设定，上下滑动阅读整页。
                SingleChildScrollView(
                  child: ColoredBox(
                    color: theme.pageBackgroundColor,
                    child: SizedBox(
                      width: pageW,
                      height: renderedContentHeight,
                      child: FittedBox(
                        fit: BoxFit.fitWidth,
                        alignment: Alignment.topCenter,
                        child: SizedBox(
                          width: adjustedBaselineWidth,
                          child: canvas,
                        ),
                      ),
                    ),
                  ),
                )
            : ClipRect(
                child: SizedBox(
                  width: pageW,
                  height: viewportHeight,
                  child: OverflowBox(
                    // 完整容纳时保持旧版"垂直居中略偏下"的观感；
                    // 万一仍溢出则从顶部开始，保证页首经文可见。
                    alignment: contentFitsVertically
                        ? const Alignment(0.0, 0.1)
                        : Alignment.topCenter,
                    minWidth: 0,
                    maxWidth: pageW,
                    minHeight: 0,
                    maxHeight: double.infinity,
                    child: FittedBox(
                      fit: BoxFit.fitWidth,
                      alignment: Alignment.topCenter,
                      child: SizedBox(
                        width: adjustedBaselineWidth,
                        child: canvas,
                      ),
                    ),
                  ),
                ),
              );

        // scroll / virtualPage 模式：整个内容视口从页头下方开始、页尾上方结束。
        final Widget insetPageContent =
            (overflowMode == QcfPageOverflow.scroll ||
                    overflowMode == QcfPageOverflow.virtualPage)
            ? Padding(
                padding: const EdgeInsets.only(
                  top: overlayTopInset,
                  bottom: overlayBottomInset,
                ),
                child: pageContent,
              )
            : pageContent;

        return ColoredBox(
          color: theme.pageBackgroundColor,
          child: SizedBox.expand(
            child: Stack(
              alignment: Alignment.center,
              children: [
                insetPageContent,
                if (pageOverlayTop != null)
                  Positioned(
                    top:
                        45.0, // Push Surah/Juz down permanently below notch
                    left: 0,
                    right: 0,
                    child: pageOverlayTop,
                  ),
                if (pageOverlayBottom != null)
                  Positioned(
                    bottom: 8.0, // Push Page Number down explicitly
                    left: 0,
                    right: 0,
                    child: pageOverlayBottom,
                  ),
                if (useVirtualSlice)
                  PositionedDirectional(
                    bottom: 8.0,
                    end: 16.0,
                    child: IgnorePointer(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8.0,
                          vertical: 2.0,
                        ),
                        decoration: BoxDecoration(
                          color: theme.verseTextColor.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          "${subPageIndex.clamp(0, slices.length - 1) + 1}/${slices.length}",
                          style: TextStyle(
                            fontSize: 11.0,
                            fontWeight: FontWeight.w700,
                            color: theme.verseTextColor.withValues(alpha: 0.72),
                          ),
                        ),
                      ),
                    ),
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

class _VerseGestureRecognizer extends GestureRecognizer {
  final VoidCallback? onTap;
  final VoidCallback? onDoubleTap;
  final GestureTapDownCallback? onTapDown;
  final VoidCallback? onLongPress;
  final GestureLongPressStartCallback? onLongPressDown;
  final VoidCallback? onLongPressUp;
  final VoidCallback? onLongPressCancel;

  late final TapGestureRecognizer _tap;
  late final DoubleTapGestureRecognizer _doubleTap;
  late final LongPressGestureRecognizer _longPress;
  late final GestureArenaTeam _team;

  _VerseGestureRecognizer({
    this.onTap,
    this.onDoubleTap,
    this.onTapDown,
    this.onLongPress,
    this.onLongPressDown,
    this.onLongPressUp,
    this.onLongPressCancel,
  }) {
    _team = GestureArenaTeam();

    _tap =
        TapGestureRecognizer()
          ..team = _team
          ..onTap = onTap
          ..onTapDown = onTapDown;

    _doubleTap = DoubleTapGestureRecognizer()..onDoubleTap = onDoubleTap;

    _longPress =
        LongPressGestureRecognizer(duration: const Duration(milliseconds: 160))
          ..team = _team
          ..onLongPress = onLongPress
          ..onLongPressStart = onLongPressDown
          ..onLongPressUp = onLongPressUp
          ..onLongPressCancel = onLongPressCancel;
  }

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _tap.addPointer(event);
    _doubleTap.addPointer(event);
    _longPress.addPointer(event);
  }

  @override
  void acceptGesture(int pointer) {
    // No-op: inner recognizers participate in the arena.
  }

  @override
  void rejectGesture(int pointer) {
    // No-op: inner recognizers participate in the arena.
  }

  void handleEvent(PointerEvent event) {
    // no-op: inner recognizers handle events
  }

  void didStopTrackingLastPointer(int pointer) {
    // no-op
  }

  @override
  void dispose() {
    _tap.dispose();
    _doubleTap.dispose();
    _longPress.dispose();
    super.dispose();
  }

  @override
  String get debugDescription => '_VerseGestureRecognizer';
}
