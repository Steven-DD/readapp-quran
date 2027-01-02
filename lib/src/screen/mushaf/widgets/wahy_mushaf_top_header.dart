import "dart:ui" as ui;

import "package:flutter/material.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";

class WahyMushafTopHeader extends StatelessWidget {
  final bool showHeader;
  final double headerHeight;
  final double topInset;
  final Color topBarColor;
  final Color topBarBorderColor;
  final bool isMushafMode;
  final Color iconPrimaryColor;
  final Color menuPrimaryColor;
  final bool isDark;
  final bool showDrawerButton;
  final VoidCallback onOpenDrawer;
  final VoidCallback onOpenIndex;
  final VoidCallback onOpenSearch;
  final VoidCallback onToggleViewMode;
  final VoidCallback onOpenKhatma;

  const WahyMushafTopHeader({
    super.key,
    required this.showHeader,
    required this.headerHeight,
    required this.topInset,
    required this.topBarColor,
    required this.topBarBorderColor,
    required this.isMushafMode,
    required this.iconPrimaryColor,
    required this.menuPrimaryColor,
    required this.isDark,
    this.showDrawerButton = true,
    required this.onOpenDrawer,
    required this.onOpenIndex,
    required this.onOpenSearch,
    required this.onToggleViewMode,
    required this.onOpenKhatma,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSlide(
      duration: Duration(milliseconds: showHeader ? 320 : 520),
      curve: Curves.easeInOutCubic,
      offset: showHeader ? Offset.zero : const Offset(0, -1.15),
      child: AnimatedOpacity(
        duration: Duration(milliseconds: showHeader ? 240 : 420),
        opacity: showHeader ? 1 : 0,
        child: AnimatedScale(
          duration: Duration(milliseconds: showHeader ? 320 : 520),
          curve: Curves.easeInOutCubic,
          scale: showHeader ? 1.0 : 0.985,
          child: SizedBox(
            height: headerHeight + topInset,
            child: ClipRRect(
              borderRadius: BorderRadius.zero,
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                child: Container(
                  padding: EdgeInsets.only(top: topInset, left: 10, right: 10),
                  decoration: BoxDecoration(
                    color: topBarColor,
                    border: Border(
                      bottom: BorderSide(color: topBarBorderColor, width: 1.0),
                    ),
                  ),
                  child: Directionality(
                    textDirection: UiL10n.rtl(context),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (showDrawerButton)
                          _HeaderIconPill(
                            tooltip: UiL10n.t(context, "القائمة"),
                            icon: Icons.menu_rounded,
                            primary: menuPrimaryColor,
                            onTap: onOpenDrawer,
                          ),
                        _HeaderIconPill(
                          tooltip: UiL10n.t(context, "الفهرس"),
                          icon: Icons.format_list_bulleted_rounded,
                          primary: iconPrimaryColor,
                          onTap: onOpenIndex,
                        ),
                        _HeaderIconPill(
                          tooltip: UiL10n.t(context, "البحث"),
                          icon: Icons.search_rounded,
                          primary: iconPrimaryColor,
                          onTap: onOpenSearch,
                        ),
                        _HeaderIconPill(
                          tooltip: UiL10n.t(context, "طريقة العرض"),
                          icon: isMushafMode
                              ? Icons.chrome_reader_mode_outlined
                              : Icons.menu_book_rounded,
                          primary: iconPrimaryColor,
                          onTap: onToggleViewMode,
                        ),
                        _HeaderIconPill(
                          tooltip: UiL10n.t(context, "الختمة"),
                          icon: Icons.event_repeat_rounded,
                          primary: iconPrimaryColor,
                          onTap: onOpenKhatma,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderIconPill extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final Color primary;
  final VoidCallback onTap;

  const _HeaderIconPill({
    required this.tooltip,
    required this.icon,
    required this.primary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          splashColor: primary.withValues(alpha: 0.1),
          highlightColor: primary.withValues(alpha: 0.05),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Icon(icon, color: primary, size: 26),
          ),
        ),
      ),
    );
  }
}
