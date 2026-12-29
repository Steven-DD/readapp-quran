import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:qcf_quran/qcf_quran.dart';

/// Double-page (side-by-side) Mushaf layout.
///
/// Displays two Quran pages next to each other in a horizontal [PageView],
/// similar to reading a physical Mushaf. Each "spread" shows pages
/// (right = odd, left = even) in RTL order.
class DoublePageMushaf extends StatefulWidget {
  final PageController controller;
  final int initialPageNumber;
  final double sp;
  final double h;
  final double? fontSize;

  /// 内容超出页面高度时由页内纵向滚动承接（保证调大字号始终生效）。
  final QcfPageOverflow overflowMode;
  final QcfThemeData theme;
  final Color? Function(int surah, int verse)? verseBackgroundColor;
  final List<HighlightRange> Function(int surah, int verse)? highlightsBuilder;
  final void Function(int surah, int verse, TapDownDetails details)? onTapDown;
  final void Function(int surah, int verse)? onTap;
  final void Function(int surah, int verse, LongPressStartDetails details)?
  onLongPressDown;
  final void Function(int surah, int verse)? onLongPress;
  final void Function(int surah, int verse)? onLongPressUp;
  final void Function(int surah, int verse)? onLongPressCancel;
  final void Function(int surah, int verse)? onDoubleTap;
  final ValueChanged<int>? onPageChanged;
  final bool pageBgIsDark;

  const DoublePageMushaf({
    super.key,
    required this.controller,
    required this.initialPageNumber,
    required this.sp,
    required this.h,
    this.fontSize,
    this.overflowMode = QcfPageOverflow.shrink,
    required this.theme,
    this.verseBackgroundColor,
    this.highlightsBuilder,
    this.onTapDown,
    this.onTap,
    this.onLongPressDown,
    this.onLongPress,
    this.onLongPressUp,
    this.onLongPressCancel,
    this.onDoubleTap,
    this.onPageChanged,
    required this.pageBgIsDark,
  });

  @override
  State<DoublePageMushaf> createState() => DoublePageMushafState();
}

class DoublePageMushafState extends State<DoublePageMushaf> {
  /// Number of spreads: page 1 alone, then pairs (2-3, 4-5, ...).
  /// Total spreads = 1 + ceil((604 - 1) / 2) = 1 + 302 = 303
  static const int _totalSpreads = 303;
  late final PageController _spreadController;

  /// Convert a 1-based page number to a 0-based spread index.
  static int pageToSpread(int pageNumber) {
    if (pageNumber <= 1) return 0;
    return 1 + ((pageNumber - 2) ~/ 2);
  }

  /// Get the two page numbers for a given spread index.
  /// Spread 0 → [1, null] (only page 1, right side).
  /// Spread 1 → [2, 3], Spread 2 → [4, 5], etc.
  static (int, int?) spreadToPages(int spreadIndex) {
    if (spreadIndex == 0) return (1, null);
    final rightPage = 2 + (spreadIndex - 1) * 2; // odd page (right in RTL)
    final leftPage = rightPage + 1; // even page (left in RTL)
    return (rightPage, leftPage > 604 ? null : leftPage);
  }

  void jumpToMushafPage(int pageNumber, {bool animate = true}) {
    if (!_spreadController.hasClients) return;
    final targetSpread = pageToSpread(pageNumber.clamp(1, 604));
    final currentSpread = _spreadController.page?.round() ?? targetSpread;
    if (currentSpread == targetSpread) return;
    if (animate && (targetSpread - currentSpread).abs() <= 4) {
      _spreadController.animateToPage(
        targetSpread,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    } else {
      _spreadController.jumpToPage(targetSpread);
    }
  }

  @override
  void initState() {
    super.initState();
    _spreadController = PageController(
      initialPage: pageToSpread(widget.initialPageNumber),
    );
  }

  @override
  void dispose() {
    _spreadController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: PageView.builder(
        controller: _spreadController,
        physics: const ClampingScrollPhysics(),
        itemCount: _totalSpreads,
        onPageChanged: (spreadIndex) {
          // Report the right (odd) page number as the current page
          final (rightPage, _) = spreadToPages(spreadIndex);
          widget.onPageChanged?.call(rightPage);
        },
        itemBuilder: (context, spreadIndex) {
          final (rightPage, leftPage) = spreadToPages(spreadIndex);

          return Row(
            children: [
              // Right page (odd) — shown first in RTL
              Expanded(
                child: RepaintBoundary(
                  child: QcfPage(
                    pageNumber: rightPage,
                    sp: widget.sp,
                    h: widget.h,
                    fontSize: widget.fontSize,
                    overflowMode: widget.overflowMode,
                    theme: widget.theme,
                    verseBackgroundColor: widget.verseBackgroundColor,
                    highlightsBuilder: widget.highlightsBuilder,
                    onTapDown: widget.onTapDown,
                    onTap: widget.onTap,
                    onLongPressDown: widget.onLongPressDown,
                    onLongPress: widget.onLongPress,
                    onLongPressUp: widget.onLongPressUp,
                    onLongPressCancel: widget.onLongPressCancel,
                    onDoubleTap: widget.onDoubleTap,
                  ),
                ),
              ),
              // Thin divider between pages
              Container(
                width: 1,
                color: widget.theme.verseTextColor.withValues(alpha: 0.08),
              ),
              // Left page (even) — shown second in RTL
              Expanded(
                child: leftPage != null
                    ? RepaintBoundary(
                        child: QcfPage(
                          pageNumber: leftPage,
                          sp: widget.sp,
                          h: widget.h,
                          fontSize: widget.fontSize,
                          overflowMode: widget.overflowMode,
                          theme: widget.theme,
                          verseBackgroundColor: widget.verseBackgroundColor,
                          highlightsBuilder: widget.highlightsBuilder,
                          onTapDown: widget.onTapDown,
                          onTap: widget.onTap,
                          onLongPressDown: widget.onLongPressDown,
                          onLongPress: widget.onLongPress,
                          onLongPressUp: widget.onLongPressUp,
                          onLongPressCancel: widget.onLongPressCancel,
                          onDoubleTap: widget.onDoubleTap,
                        ),
                      )
                    : const SizedBox.expand(),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Continuous vertical scroll Mushaf layout.
///
/// Renders all 604 Quran pages in a single scrollable [ListView] with
/// a thin page separator between each page. The user can scroll freely
/// without flipping pages.
class ContinuousScrollMushaf extends StatefulWidget {
  final PageController controller;
  final int initialPageNumber;
  final double sp;
  final double h;
  final double? fontSize;

  /// 内容超出页面高度时由页内纵向滚动承接。
  /// 连续滚动模式下同时通过 [QcfPage.onContentHeightChanged] 自适应页高，
  /// 页高收敛后内容恰好占满、无需嵌套滚动。
  final QcfPageOverflow overflowMode;
  final QcfThemeData theme;
  final Color? Function(int surah, int verse)? verseBackgroundColor;
  final List<HighlightRange> Function(int surah, int verse)? highlightsBuilder;
  final void Function(int surah, int verse, TapDownDetails details)? onTapDown;
  final void Function(int surah, int verse)? onTap;
  final void Function(int surah, int verse, LongPressStartDetails details)?
  onLongPressDown;
  final void Function(int surah, int verse)? onLongPress;
  final void Function(int surah, int verse)? onLongPressUp;
  final void Function(int surah, int verse)? onLongPressCancel;
  final void Function(int surah, int verse)? onDoubleTap;
  final ValueChanged<int>? onPageChanged;
  final bool pageBgIsDark;

  const ContinuousScrollMushaf({
    super.key,
    required this.controller,
    required this.initialPageNumber,
    required this.sp,
    required this.h,
    this.fontSize,
    this.overflowMode = QcfPageOverflow.shrink,
    required this.theme,
    this.verseBackgroundColor,
    this.highlightsBuilder,
    this.onTapDown,
    this.onTap,
    this.onLongPressDown,
    this.onLongPress,
    this.onLongPressUp,
    this.onLongPressCancel,
    this.onDoubleTap,
    this.onPageChanged,
    required this.pageBgIsDark,
  });

  @override
  State<ContinuousScrollMushaf> createState() => ContinuousScrollMushafState();
}

class ContinuousScrollMushafState extends State<ContinuousScrollMushaf> {
  late final ScrollController _scrollController;
  int _lastReportedPage = 1;

  static const double _estimatedPageHeight = 680.0;
  static const double _separatorHeight = 24.0;

  /// 每页实测内容高度（页码 → 渲染高度）。
  /// QcfPage 构建后回调上报，页高随之收敛到内容实际高度，
  /// 使"放大字号"在连续滚动模式下表现为页面自然变长。
  final Map<int, double> _measuredHeights = <int, double>{};

  double _offsetForPage(int pageNumber) {
    final target = pageNumber.clamp(1, 604);
    double offset = 0.0;
    for (int p = 1; p < target; p++) {
      offset += (_measuredHeights[p] ?? _estimatedPageHeight) + _separatorHeight;
    }
    return offset;
  }

  int _pageForOffset(double offset) {
    if (offset <= 0) return 1;
    double cursor = 0.0;
    for (int p = 1; p <= 604; p++) {
      final step = (_measuredHeights[p] ?? _estimatedPageHeight) + _separatorHeight;
      if (offset < cursor + step) return p;
      cursor += step;
    }
    return 604;
  }

  void jumpToMushafPage(int pageNumber, {bool animate = true}) {
    final target = pageNumber.clamp(1, 604);
    if (!_scrollController.hasClients) return;
    if (target == _lastReportedPage) return;
    final rawOffset = _offsetForPage(target);
    final maxExtent = _scrollController.position.maxScrollExtent;
    final targetOffset = rawOffset.clamp(0.0, maxExtent);
    if (animate && (target - _lastReportedPage).abs() <= 3) {
      _scrollController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    } else {
      _scrollController.jumpTo(targetOffset);
    }
  }

  void _updatePageHeight(int pageNumber, double height) {
    final double current = _measuredHeights[pageNumber] ?? -1;
    if ((height - current).abs() > 0.5) {
      setState(() => _measuredHeights[pageNumber] = height);
    }
  }

  @override
  void initState() {
    super.initState();
    _lastReportedPage = widget.initialPageNumber;
    // Use a reasonable default for initial offset; will be corrected on first build.
    _scrollController = ScrollController(
      initialScrollOffset: _offsetForPage(widget.initialPageNumber),
    );
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final currentPage = _pageForOffset(_scrollController.offset);
    if (currentPage != _lastReportedPage) {
      _lastReportedPage = currentPage;
      widget.onPageChanged?.call(currentPage);
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const pageH = _estimatedPageHeight;
    const separatorHeight = _separatorHeight;

    return ListView.builder(
      scrollCacheExtent: ScrollCacheExtent.pixels(pageH * 2),
      controller: _scrollController,
      physics:
          const ClampingScrollPhysics(), // Pre-render 2 pages ahead for smoother scrolling
      itemCount: 604,
      itemBuilder: (context, index) {
        final pageNumber = index + 1;

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: _measuredHeights[pageNumber] ?? pageH,
              child: RepaintBoundary(
                child: QcfPage(
                  pageNumber: pageNumber,
                  sp: widget.sp,
                  h: widget.h,
                  fontSize: widget.fontSize,
                  overflowMode: widget.overflowMode,
                  onContentHeightChanged: (height) =>
                      _updatePageHeight(pageNumber, height),
                  theme: widget.theme,
                  verseBackgroundColor: widget.verseBackgroundColor,
                  highlightsBuilder: widget.highlightsBuilder,
                  onTapDown: widget.onTapDown,
                  onTap: widget.onTap,
                  onLongPressDown: widget.onLongPressDown,
                  onLongPress: widget.onLongPress,
                  onLongPressUp: widget.onLongPressUp,
                  onLongPressCancel: widget.onLongPressCancel,
                  onDoubleTap: widget.onDoubleTap,
                ),
              ),
            ),
            // Page separator
            if (pageNumber < 604)
              Container(
                height: separatorHeight,
                color: widget.theme.pageBackgroundColor,
                alignment: Alignment.center,
                child: Container(
                  width: 40,
                  height: 1,
                  color: widget.theme.verseTextColor.withValues(alpha: 0.12),
                ),
              ),
          ],
        );
      },
    );
  }
}
