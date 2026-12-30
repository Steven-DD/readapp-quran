import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';
import 'package:qcf_quran/src/helpers/dynamic_font_loader.dart';

/// A horizontally swipeable Quran mushaf using internal QCF fonts.
///
/// - Uses `pageData` to determine surah/verse ranges for each page.
/// - Renders each verse with `QcfPage`, which applies the correct per-page font.
/// - Supports RTL page order via `Directionality.rtl`.
/// - Supports **Virtual Pagination** ([QcfPageOverflow.virtualPage]) when font
///   size exceeds the viewport height, slicing along full line boundaries.
/// - Supports **Auto-Scroll** mode for hands-free reading.
class PageviewQuran extends StatefulWidget {
  /// 1-based initial page number (1..604)
  final int initialPageNumber;

  /// Optional external controller. If not provided, an internal one is created.
  /// Note: in [QcfPageOverflow.virtualPage] mode, an internal virtual controller
  /// is always used; use [PageviewQuranState.jumpToMushafPage] to navigate.
  final PageController? controller;

  //sp (adding 1.sp to get the ratio of screen size for responsive font design)
  final double sp;

  //h (adding 1.h to get the ratio of screen size for responsive font design)
  final double h;

  /// Optional callback when page changes. Provides 1-based physical page number.
  final ValueChanged<int>? onPageChanged;

  /// Optional override font size passed to each `QcfPage`.
  final double? fontSize;

  /// 内容超出页面高度时的处理策略，透传给 [QcfPage]。
  final QcfPageOverflow overflowMode;

  /// Optional theme configuration for customizing all visual aspects.
  final QcfThemeData? theme;

  /// Verse text color.
  /// DEPRECATED: Use theme.verseTextColor instead.
  final Color textColor;

  /// Background color for the whole page container.
  /// DEPRECATED: Use theme.pageBackgroundColor instead.
  final Color pageBackgroundColor;

  /// Optional callback to get background color for individual verses.
  /// DEPRECATED: Use theme.verseBackgroundColor instead.
  final Color? Function(int surahNumber, int verseNumber)? verseBackgroundColor;

  /// Long-press callbacks that include the pressed verse info.
  final void Function(int surahNumber, int verseNumber)? onLongPress;
  final void Function(int surahNumber, int verseNumber)? onLongPressUp;
  final void Function(int surahNumber, int verseNumber)? onLongPressCancel;
  final void Function(
    int surahNumber,
    int verseNumber,
    LongPressStartDetails details,
  )?
  onLongPressDown;

  /// Whether to render the page using Tajweed colored text.
  final bool showTajweed;

  /// Callback to get Tajweed words list for a specific verse.
  final List<String> Function(int surahNumber, int verseNumber)?
  tajweedWordsBuilder;

  /// Callback to get highlights for a specific verse.
  final List<HighlightRange> Function(int surahNumber, int verseNumber)?
  highlightsBuilder;

  /// Callback when a verse is tapped.
  final void Function(int surahNumber, int verseNumber)? onTap;

  /// Callback when a verse is double-tapped.
  final void Function(int surahNumber, int verseNumber)? onDoubleTap;

  /// Callback when a verse is touched down (finger placed).
  final void Function(int surahNumber, int verseNumber, TapDownDetails details)?
  onTapDown;

  /// Custom scroll physics for the PageView (e.g., BouncingScrollPhysics, ClampingScrollPhysics).
  final ScrollPhysics? physics;

  /// Whether auto-scroll is initially enabled.
  final bool autoScrollEnabled;

  /// Duration between each automatic page turn. Defaults to 30 seconds.
  final Duration autoScrollInterval;

  /// Called when auto-scroll state changes (started / stopped).
  final ValueChanged<bool>? onAutoScrollChanged;

  const PageviewQuran({
    super.key,
    this.initialPageNumber = 1,
    this.controller,
    this.onPageChanged,
    this.fontSize,
    this.overflowMode = QcfPageOverflow.shrink,
    this.sp = 1,
    this.h = 1,
    this.theme,
    this.textColor = const Color(0xFF000000),
    this.pageBackgroundColor = const Color(0xFFFFFFFF),
    this.verseBackgroundColor,
    this.onLongPress,
    this.onLongPressUp,
    this.onLongPressCancel,
    this.onLongPressDown,
    this.onTap,
    this.onDoubleTap,
    this.onTapDown,
    this.physics,
    this.autoScrollEnabled = false,
    this.autoScrollInterval = const Duration(seconds: 30),
    this.onAutoScrollChanged,
    this.showTajweed = false,
    this.tajweedWordsBuilder,
    this.highlightsBuilder,
  }) : assert(initialPageNumber >= 1 && initialPageNumber <= totalPagesCount);

  @override
  State<PageviewQuran> createState() => PageviewQuranState();
}

class PageviewQuranState extends State<PageviewQuran> {
  PageController? _internalController;
  PageController? _virtualController;

  bool get _isVirtual => widget.overflowMode == QcfPageOverflow.virtualPage;

  PageController get _controller => _isVirtual
      ? _virtualController!
      : (widget.controller ?? _internalController!);

  bool get _ownsController => widget.controller == null;

  // ── Virtual pagination state ──
  final List<int> _subPageCounts = List<int>.filled(totalPagesCount, 1);
  final Map<int, QcfPageVirtualLayout> _layoutCache = {};
  final Set<int> _exactLayoutPages = {};
  ({int page, int surah, int verse, int? wordIndex, bool animate})?
  _pendingTarget;
  late int _currentPhysicalPage;
  int _currentSubPage = 0;
  double? _lastPageW;
  double? _lastPageH;
  double? _lastShortestSide;
  double? _lastFontSize;
  int _layoutEpoch = 0;

  /// Tracks an active programmatic `animateToPage` target so rapid word
  /// highlight updates do not repeatedly restart or fight the animation.
  int? _inFlightTargetIndex;

  // ── Auto-Scroll ──
  Timer? _autoScrollTimer;
  bool _autoScrollActive = false;

  /// Current 1-based physical Mushaf page number.
  int get currentPhysicalPage => _currentPhysicalPage;

  /// Programmatic API to toggle auto-scroll from outside.
  void toggleAutoScroll() {
    _autoScrollActive ? _stopAutoScroll() : _startAutoScroll();
  }

  /// Whether auto-scroll is currently running.
  bool get isAutoScrollActive => _autoScrollActive;

  int get _totalVirtualPages {
    int sum = 0;
    for (final c in _subPageCounts) {
      sum += c;
    }
    return sum;
  }

  int _virtualStartOf(int physicalPage) {
    final target = physicalPage.clamp(1, totalPagesCount);
    int offset = 0;
    for (int i = 0; i < target - 1; i++) {
      offset += _subPageCounts[i];
    }
    return offset;
  }

  ({int physicalPage, int subPage, int subCount}) _resolveVirtualIndex(
    int virtualIndex,
  ) {
    int remaining = virtualIndex.clamp(0, _totalVirtualPages - 1);
    for (int i = 0; i < totalPagesCount; i++) {
      final count = _subPageCounts[i];
      if (remaining < count) {
        return (physicalPage: i + 1, subPage: remaining, subCount: count);
      }
      remaining -= count;
    }
    final last = _subPageCounts.last;
    return (
      physicalPage: totalPagesCount,
      subPage: last - 1,
      subCount: last,
    );
  }

  /// Jump or animate directly to a 1-based physical Mushaf page (sub-page 0).
  void jumpToMushafPage(int pageNumber, {bool animate = false}) {
    final clamped = pageNumber.clamp(1, totalPagesCount);
    _pendingTarget = null;
    if (!_isVirtual) {
      if (!_controller.hasClients) return;
      final targetIndex = clamped - 1;
      if (animate) {
        _controller.animateToPage(
          targetIndex,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
      } else {
        _controller.jumpToPage(targetIndex);
      }
      return;
    }

    unawaited(_preloadFontsAround(clamped));
    if (!_controller.hasClients) {
      _currentPhysicalPage = clamped;
      _currentSubPage = 0;
      return;
    }
    final targetIndex = _virtualStartOf(clamped);
    final currentIndex =
        _controller.page?.round() ??
        (_virtualStartOf(_currentPhysicalPage) + _currentSubPage);
    if (currentIndex == targetIndex || _inFlightTargetIndex == targetIndex) {
      return;
    }
    if (animate && (targetIndex - currentIndex).abs() <= 4) {
      _inFlightTargetIndex = targetIndex;
      _controller
          .animateToPage(
            targetIndex,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
          )
          .whenComplete(() {
            if (_inFlightTargetIndex == targetIndex) {
              _inFlightTargetIndex = null;
            }
          });
    } else {
      _inFlightTargetIndex = null;
      _controller.jumpToPage(targetIndex);
    }
  }

  /// Jump or animate directly to a specific verse (and optional 0-based word)
  /// inside virtual pagination, landing on the exact virtual sub-page.
  void jumpToAyah(
    int surah,
    int verse, {
    int? wordIndex,
    bool animate = true,
  }) {
    final page = getPageNumber(surah, verse).clamp(1, totalPagesCount);
    if (!_isVirtual) {
      jumpToMushafPage(page, animate: animate);
      return;
    }

    unawaited(_preloadFontsAround(page));
    final layout = _layoutCache[page];
    final targetSub =
        layout?.subPageFor(surah, verse, wordIndex: wordIndex) ?? 0;

    if (!_exactLayoutPages.contains(page)) {
      _pendingTarget = (
        page: page,
        surah: surah,
        verse: verse,
        wordIndex: wordIndex,
        animate: animate,
      );
    } else {
      _pendingTarget = null;
    }

    if (!_controller.hasClients) {
      _currentPhysicalPage = page;
      _currentSubPage = targetSub;
      return;
    }

    final targetIndex = (_virtualStartOf(page) + targetSub).clamp(
      0,
      _totalVirtualPages - 1,
    );
    final currentIndex =
        _controller.page?.round() ??
        (_virtualStartOf(_currentPhysicalPage) + _currentSubPage);
    if (currentIndex == targetIndex || _inFlightTargetIndex == targetIndex) {
      return;
    }

    if (animate && (targetIndex - currentIndex).abs() <= 4) {
      _inFlightTargetIndex = targetIndex;
      _controller
          .animateToPage(
            targetIndex,
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
          )
          .whenComplete(() {
            if (_inFlightTargetIndex == targetIndex) {
              _inFlightTargetIndex = null;
            }
          });
    } else {
      _inFlightTargetIndex = null;
      _controller.jumpToPage(targetIndex);
    }
  }

  void _startAutoScroll() {
    if (_autoScrollActive) return;
    setState(() => _autoScrollActive = true);
    widget.onAutoScrollChanged?.call(true);
    _autoScrollTimer = Timer.periodic(widget.autoScrollInterval, (_) {
      if (!_controller.hasClients) return;
      final currentPage = _controller.page?.round() ?? 0;
      final maxIndex = (_isVirtual ? _totalVirtualPages : totalPagesCount) - 1;
      if (currentPage >= maxIndex) {
        _stopAutoScroll();
        return;
      }
      _controller.animateToPage(
        currentPage + 1,
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  void _stopAutoScroll() {
    _autoScrollTimer?.cancel();
    _autoScrollTimer = null;
    if (_autoScrollActive) {
      setState(() => _autoScrollActive = false);
      widget.onAutoScrollChanged?.call(false);
    }
  }

  @override
  void initState() {
    super.initState();
    _currentPhysicalPage = widget.initialPageNumber.clamp(1, totalPagesCount);
    _lastFontSize = widget.fontSize;
    _virtualController = PageController(
      initialPage: _currentPhysicalPage - 1,
    );
    if (_ownsController) {
      _internalController = PageController(
        initialPage: _currentPhysicalPage - 1,
      );
    }
    unawaited(_preloadFontsAround(_currentPhysicalPage));
    if (widget.autoScrollEnabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _startAutoScroll());
    }
  }

  Future<void> _preloadFontsAround(int pageNumber) async {
    final epoch = _layoutEpoch;
    final pages = <int>{
      1,
      pageNumber - 1,
      pageNumber,
      pageNumber + 1,
    }.where((page) => page >= 1 && page <= totalPagesCount);

    for (final page in pages) {
      await DynamicFontLoader.loadFont(page);
      if (!mounted || epoch != _layoutEpoch) return;
      if (_isVirtual &&
          _lastPageW != null &&
          _lastPageH != null &&
          _lastShortestSide != null) {
        _measureAndUpdatePage(
          page,
          _lastPageW!,
          _lastPageH!,
          _lastShortestSide!,
        );
      }
    }
  }

  void _measureAndUpdatePage(
    int pageNumber,
    double pageW,
    double pageH,
    double shortestSide,
  ) {
    if (!mounted || !_isVirtual) return;
    if (_exactLayoutPages.contains(pageNumber)) return;
    final effectiveTheme = widget.theme ?? const QcfThemeData();
    final fontSize = widget.fontSize ?? getFontSize(pageNumber, shortestSide >= 600 ? 640 : 470);
    final layout = computeQcfPageLayout(
      pageNumber: pageNumber,
      fontSize: fontSize,
      pageWidth: pageW,
      pageHeight: pageH,
      shortestSide: shortestSide,
      theme: effectiveTheme,
      sp: widget.sp,
      h: widget.h,
    );
    _layoutCache[pageNumber] = layout;
    _updateSubPageCount(pageNumber, layout.slices.length);
  }

  void _handleExactVirtualLayout(
    int pageNumber,
    QcfPageVirtualLayout layout,
  ) {
    if (!mounted || !_isVirtual) return;
    _layoutCache[pageNumber] = layout;
    _exactLayoutPages.add(pageNumber);
    _updateSubPageCount(pageNumber, layout.slices.length);

    final pending = _pendingTarget;
    if (pending != null && pending.page == pageNumber) {
      _pendingTarget = null;
      final targetSub = layout.subPageFor(
        pending.surah,
        pending.verse,
        wordIndex: pending.wordIndex,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_controller.hasClients) return;
        final targetIndex = (_virtualStartOf(pageNumber) + targetSub).clamp(
          0,
          _totalVirtualPages - 1,
        );
        final currentIndex =
            _controller.page?.round() ??
            (_virtualStartOf(_currentPhysicalPage) + _currentSubPage);
        if (currentIndex == targetIndex) return;
        if (pending.animate && (targetIndex - currentIndex).abs() <= 4) {
          _controller.animateToPage(
            targetIndex,
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
          );
        } else {
          _controller.jumpToPage(targetIndex);
        }
      });
    }
  }

  void _updateSubPageCount(int pageNumber, int newCount) {
    if (!mounted || !_isVirtual) return;
    final idx = pageNumber - 1;
    if (idx < 0 || idx >= totalPagesCount) return;
    final safeCount = newCount < 1 ? 1 : newCount;
    final oldCount = _subPageCounts[idx];
    if (oldCount == safeCount) return;

    final delta = safeCount - oldCount;
    final shouldShiftAnchor =
        pageNumber < _currentPhysicalPage && _controller.hasClients;
    final currentVirtual = shouldShiftAnchor
        ? (_controller.page?.round() ?? 0)
        : 0;

    setState(() {
      _subPageCounts[idx] = safeCount;
      if (pageNumber == _currentPhysicalPage && _currentSubPage >= safeCount) {
        _currentSubPage = safeCount - 1;
      }
    });

    if (shouldShiftAnchor) {
      final shifted = (currentVirtual + delta).clamp(0, _totalVirtualPages - 1);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_controller.hasClients) return;
        _controller.jumpToPage(shifted);
      });
    }
  }

  void _handleLayoutOrFontChange(
    double pageW,
    double pageH,
    double shortestSide,
  ) {
    final sizeChanged =
        _lastPageW == null ||
        _lastPageH == null ||
        (pageW - _lastPageW!).abs() > 0.5 ||
        (pageH - _lastPageH!).abs() > 0.5;
    final fontChanged =
        (_lastFontSize ?? -1.0) != (widget.fontSize ?? -1.0) &&
        ((_lastFontSize ?? 0.0) - (widget.fontSize ?? 0.0)).abs() > 0.05;

    if (!sizeChanged && !fontChanged) return;

    _lastPageW = pageW;
    _lastPageH = pageH;
    _lastShortestSide = shortestSide;
    _lastFontSize = widget.fontSize;

    if (!_isVirtual) return;

    _layoutEpoch++;
    final anchorPage = _currentPhysicalPage;
    _layoutCache.clear();
    _exactLayoutPages.clear();
    for (int i = 0; i < totalPagesCount; i++) {
      _subPageCounts[i] = 1;
    }
    _currentSubPage = 0;

    // Synchronously compute the current page and immediate neighbors once fonts are ready.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_isVirtual) return;
      _measureAndUpdatePage(anchorPage, pageW, pageH, shortestSide);
      if (anchorPage > 1) {
        unawaited(_preloadFontsAround(anchorPage));
      }
      if (_controller.hasClients) {
        final target = _virtualStartOf(anchorPage);
        if ((_controller.page?.round() ?? -1) != target) {
          _controller.jumpToPage(target);
        }
      }
    });
  }

  @override
  void didUpdateWidget(covariant PageviewQuran oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.autoScrollEnabled != oldWidget.autoScrollEnabled) {
      widget.autoScrollEnabled ? _startAutoScroll() : _stopAutoScroll();
    }
    if (_isVirtual &&
        (widget.fontSize != oldWidget.fontSize ||
            widget.theme?.verseHeight != oldWidget.theme?.verseHeight ||
            widget.theme?.showBasmala != oldWidget.theme?.showBasmala ||
            widget.theme?.showHeader != oldWidget.theme?.showHeader)) {
      if (_lastPageW != null && _lastPageH != null && _lastShortestSide != null) {
        _handleLayoutOrFontChange(
          _lastPageW!,
          _lastPageH!,
          _lastShortestSide!,
        );
      }
    }
  }

  @override
  void dispose() {
    _stopAutoScroll();
    _virtualController?.dispose();
    if (_ownsController) {
      _internalController?.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveTheme = widget.theme ?? const QcfThemeData();
    final shortestSide = MediaQuery.sizeOf(context).shortestSide;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        color: widget.theme?.pageBackgroundColor ?? widget.pageBackgroundColor,
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth.isFinite &&
                constraints.maxHeight.isFinite &&
                constraints.maxWidth > 0 &&
                constraints.maxHeight > 0) {
              _handleLayoutOrFontChange(
                constraints.maxWidth,
                constraints.maxHeight,
                shortestSide,
              );
            }

            final itemCount = _isVirtual ? _totalVirtualPages : totalPagesCount;

            return PageView.builder(
              physics: widget.physics,
              controller: _controller,
              reverse: false, // right-to-left paging order
              itemCount: itemCount,
              onPageChanged: (index) {
                if (_inFlightTargetIndex == index) {
                  _inFlightTargetIndex = null;
                }
                if (_isVirtual) {
                  final resolved = _resolveVirtualIndex(index);
                  final changedPhysical =
                      resolved.physicalPage != _currentPhysicalPage;
                  _currentPhysicalPage = resolved.physicalPage;
                  _currentSubPage = resolved.subPage;
                  unawaited(_preloadFontsAround(resolved.physicalPage));
                  if (changedPhysical) {
                    widget.onPageChanged?.call(resolved.physicalPage);
                  }
                } else {
                  final pageNumber = index + 1;
                  _currentPhysicalPage = pageNumber;
                  unawaited(_preloadFontsAround(pageNumber));
                  widget.onPageChanged?.call(pageNumber);
                }
              },
              itemBuilder: (context, index) {
                if (_isVirtual) {
                  final resolved = _resolveVirtualIndex(index);
                  final pageNumber = resolved.physicalPage;
                  return QcfPage(
                    key: ValueKey('qcf-v-$pageNumber-${resolved.subPage}-$_layoutEpoch'),
                    pageNumber: pageNumber,
                    fontSize: widget.fontSize,
                    overflowMode: QcfPageOverflow.virtualPage,
                    subPageIndex: resolved.subPage,
                    subPageCount: _subPageCounts[pageNumber - 1],
                    precomputedSlices: _layoutCache[pageNumber]?.slices,
                    reportVirtualLayout: !_exactLayoutPages.contains(pageNumber),
                    onVirtualLayoutComputed: _handleExactVirtualLayout,
                    onSubPageCountChanged: (p, count) {
                      _updateSubPageCount(p, count);
                    },
                    verseBackgroundColor: widget.verseBackgroundColor,
                    onLongPress: widget.onLongPress,
                    onLongPressUp: widget.onLongPressUp,
                    onLongPressCancel: widget.onLongPressCancel,
                    onLongPressDown: widget.onLongPressDown,
                    onTap: widget.onTap,
                    onDoubleTap: widget.onDoubleTap,
                    onTapDown: widget.onTapDown,
                    sp: widget.sp,
                    h: widget.h,
                    theme: effectiveTheme,
                    showTajweed: widget.showTajweed,
                    tajweedWordsBuilder: widget.tajweedWordsBuilder,
                    highlightsBuilder: widget.highlightsBuilder,
                  );
                }

                final pageNumber = index + 1; // 1-based page
                return QcfPage(
                  pageNumber: pageNumber,
                  fontSize: widget.fontSize,
                  overflowMode: widget.overflowMode,
                  verseBackgroundColor: widget.verseBackgroundColor,
                  onLongPress: widget.onLongPress,
                  onLongPressUp: widget.onLongPressUp,
                  onLongPressCancel: widget.onLongPressCancel,
                  onLongPressDown: widget.onLongPressDown,
                  onTap: widget.onTap,
                  onDoubleTap: widget.onDoubleTap,
                  onTapDown: widget.onTapDown,
                  sp: widget.sp,
                  h: widget.h,
                  theme: effectiveTheme,
                  showTajweed: widget.showTajweed,
                  tajweedWordsBuilder: widget.tajweedWordsBuilder,
                  highlightsBuilder: widget.highlightsBuilder,
                );
              },
            );
          },
        ),
      ),
    );
  }
}
