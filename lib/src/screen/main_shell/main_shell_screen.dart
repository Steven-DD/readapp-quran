import "dart:async";

import "package:al_furkan/src/core/update/app_update_dialog.dart";
import "package:al_furkan/src/core/update/app_update_models.dart";
import "package:al_furkan/src/core/update/app_update_service.dart";
import "package:al_furkan/src/screen/learning/learning_hub_screen.dart";
import "package:al_furkan/src/screen/mushaf/mushaf_screen.dart";
import "package:al_furkan/src/screen/prayer_time/prayer_time_page.dart";
import "package:al_furkan/src/screen/settings/settings_hub_screen.dart";
import "package:al_furkan/src/theme/app_colors.dart";
import "package:al_furkan/src/theme/app_motion.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:home_widget/home_widget.dart";

/// Unified 4-Tab root shell aligned with Stitch `DESIGN.md`:
/// - 0: 诵读 (`MushafScreen`, with Apple Books-style synchronized chrome auto-hide)
/// - 1: 礼拜 (`PrayerTimePage`)
/// - 2: 学习 (`LearningHubScreen`: 赞词 / 圣训 / 圣行)
/// - 3: 设置 (`SettingsHubScreen`, grouped cleanly into 3 categories)
class MainShellScreen extends StatefulWidget {
  final int initialIndex;

  const MainShellScreen({
    super.key,
    this.initialIndex = 0,
  });

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  static const double _navBarBaseHeight = 64.0;

  late int _currentIndex;
  bool _mushafChromeVisible = true;
  int _jumpNonce = 0;

  final ValueNotifier<MushafJumpTarget?> _jumpRequest = ValueNotifier(null);
  final ValueNotifier<int> _learningSubTabRequest = ValueNotifier(0);
  StreamSubscription<Uri?>? _widgetClickSub;
  Timer? _startupUpdateTimer;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, 3);
    _initWidgetDeepLinks();
    _scheduleStartupUpdateCheck();
  }

  void _scheduleStartupUpdateCheck() {
    if (!AppUpdateService.instance.isPlatformSupported) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _startupUpdateTimer = Timer(
        const Duration(milliseconds: 2500),
        _runStartupUpdateCheck,
      );
    });
  }

  Future<void> _runStartupUpdateCheck() async {
    final svc = AppUpdateService.instance;
    await svc.init();
    final outcome = await svc.checkForUpdate(manual: false);
    if (!mounted) return;
    if (outcome == UpdateCheckOutcome.available) {
      final info = svc.state.availableUpdate;
      if (info != null) {
        await showAppUpdateDialog(context, info, service: svc);
      }
    }
  }

  Future<void> _initWidgetDeepLinks() async {
    try {
      final initialUri = await HomeWidget.initiallyLaunchedFromHomeWidget();
      if (initialUri != null && mounted) {
        _handleWidgetUri(initialUri);
      }
      _widgetClickSub = HomeWidget.widgetClicked.listen((uri) {
        if (uri != null && mounted) {
          _handleWidgetUri(uri);
        }
      });
    } catch (_) {
      // Safe no-op in headless widget tests or unsupported desktop targets.
    }
  }

  void _handleWidgetUri(Uri uri) {
    final action = uri.queryParameters["action"];
    if (action == null) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    switch (action) {
      case "open_prayer":
        _selectTab(1);
        return;
      case "open_azkar":
        _learningSubTabRequest.value = 0;
        _selectTab(2);
        return;
      case "jump_to_ayah":
        final surah = int.tryParse(uri.queryParameters["surah"] ?? "");
        final verse = int.tryParse(uri.queryParameters["verse"] ?? "");
        _selectTab(0);
        if (surah != null && verse != null) {
          _jumpNonce++;
          _jumpRequest.value = MushafJumpTarget(
            surah: surah,
            verse: verse,
            nonce: _jumpNonce,
          );
        }
        return;
      default:
        return;
    }
  }

  void _selectTab(int index) {
    if (_currentIndex == index) return;
    HapticFeedback.selectionClick();
    setState(() {
      _currentIndex = index;
      if (index != 0) {
        _mushafChromeVisible = true;
      }
    });
  }

  @override
  void dispose() {
    _startupUpdateTimer?.cancel();
    _widgetClickSub?.cancel();
    _jumpRequest.dispose();
    _learningSubTabRequest.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomSafe = MediaQuery.of(context).padding.bottom;
    final bottomNavInset = _navBarBaseHeight + bottomSafe;
    final showBottomNav = _currentIndex != 0 || _mushafChromeVisible;

    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _currentIndex != 0) {
          _selectTab(0);
        }
      },
      child: Stack(
        children: [
          Positioned.fill(
            child: IndexedStack(
              index: _currentIndex,
              children: [
                MushafScreen(
                  embeddedInShell: true,
                  bottomNavInset: bottomNavInset,
                  jumpRequest: _jumpRequest,
                  onChromeVisibilityChanged: (visible) {
                    if (_mushafChromeVisible != visible) {
                      setState(() => _mushafChromeVisible = visible);
                    }
                  },
                ),
                PrayerTimePage(
                  embeddedInShell: true,
                  bottomNavInset: bottomNavInset,
                  isActiveTab: _currentIndex == 1,
                ),
                LearningHubScreen(
                  embeddedInShell: true,
                  bottomNavInset: bottomNavInset,
                  subTabRequest: _learningSubTabRequest,
                ),
                SettingsHubScreen(
                  embeddedInShell: true,
                  bottomNavInset: bottomNavInset,
                ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: MainShellBottomNav(
              currentIndex: _currentIndex,
              visible: showBottomNav,
              onTap: _selectTab,
            ),
          ),
        ],
      ),
    );
  }
}

/// Calm, editorial 4-Tab bottom navigation bar (`诵读 / 礼拜 / 学习 / 设置`).
class MainShellBottomNav extends StatelessWidget {
  final int currentIndex;
  final bool visible;
  final ValueChanged<int> onTap;

  const MainShellBottomNav({
    super.key,
    required this.currentIndex,
    required this.visible,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final barBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final activeColor = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final activePill = isDark
        ? AppColors.darkPrimary.withValues(alpha: 0.16)
        : AppColors.lightPrimary.withValues(alpha: 0.11);
    final inactiveColor = isDark
        ? AppColors.darkTextMuted
        : AppColors.lightTextMuted;
    final zh = UiL10n.zhEnabled;

    final tabs = <(IconData, IconData, String)>[
      (Icons.menu_book_outlined, Icons.menu_book_rounded, zh ? "诵读" : "المصحف"),
      (Icons.wb_twilight_outlined, Icons.wb_twilight_rounded, zh ? "礼拜" : "الصلاة"),
      (Icons.auto_stories_outlined, Icons.auto_stories_rounded, zh ? "学习" : "التعلّم"),
      (Icons.tune_outlined, Icons.tune_rounded, zh ? "设置" : "الإعدادات"),
    ];

    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedSlide(
        duration: AppMotion.duration(
          context,
          visible ? AppMotion.spatialDefault : AppMotion.spatialFast,
        ),
        curve: AppMotion.curve(
          context,
          visible ? AppMotion.spatialEnter : AppMotion.spatialExit,
        ),
        offset: visible ? Offset.zero : const Offset(0, 1.05),
        child: AnimatedOpacity(
          duration: AppMotion.duration(context, AppMotion.effectsFast),
          opacity: visible ? 1.0 : 0.0,
          child: Material(
            color: barBg,
            child: Container(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: border, width: 0.8)),
              ),
              child: SafeArea(
                top: false,
                child: SizedBox(
                  height: _MainShellScreenState._navBarBaseHeight,
                  child: Row(
                    children: [
                      for (int i = 0; i < tabs.length; i++)
                        Expanded(
                          child: _NavTabItem(
                            icon: tabs[i].$1,
                            activeIcon: tabs[i].$2,
                            label: tabs[i].$3,
                            selected: currentIndex == i,
                            activeColor: activeColor,
                            activePill: activePill,
                            inactiveColor: inactiveColor,
                            onTap: () => onTap(i),
                          ),
                        ),
                    ],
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

class _NavTabItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final Color activeColor;
  final Color activePill;
  final Color inactiveColor;
  final VoidCallback onTap;

  const _NavTabItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.activeColor,
    required this.activePill,
    required this.inactiveColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? activeColor : inactiveColor;
    return InkWell(
      onTap: onTap,
      splashColor: activeColor.withValues(alpha: 0.08),
      highlightColor: Colors.transparent,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedContainer(
            duration: AppMotion.duration(context, AppMotion.spatialFast),
            curve: AppMotion.curve(context, AppMotion.spatialCurve),
            padding: EdgeInsets.symmetric(
              horizontal: selected ? 18 : 10,
              vertical: 5,
            ),
            decoration: BoxDecoration(
              color: selected ? activePill : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Icon(
              selected ? activeIcon : icon,
              size: 22,
              color: color,
            ),
          ),
          const SizedBox(height: 3),
          AnimatedDefaultTextStyle(
            duration: AppMotion.duration(context, AppMotion.effectsFast),
            style: TextStyle(
              fontFamily: "NotoSans",
              fontSize: 11.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: color,
            ),
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }
}
