import "package:al_furkan/src/screen/azkar/azkar_categories_screen.dart";
import "package:al_furkan/src/screen/hadith/hadith_hub_screen.dart";
import "package:al_furkan/src/screen/learning/sunnah_hub_screen.dart";
import "package:al_furkan/src/theme/app_colors.dart";
import "package:al_furkan/src/theme/app_motion.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";

/// Unified「学习」module aggregating 3 core daily learning pillars:
/// - 0: 赞词 (`AzkarCategoriesScreen`)
/// - 1: 圣训 (`HadithHubScreen`)
/// - 2: 圣行 (`SunnahHubScreen`)
class LearningHubScreen extends StatefulWidget {
  final bool embeddedInShell;
  final double bottomNavInset;
  final int initialSubTab;
  final ValueNotifier<int>? subTabRequest;

  const LearningHubScreen({
    super.key,
    this.embeddedInShell = true,
    this.bottomNavInset = 0,
    this.initialSubTab = 0,
    this.subTabRequest,
  });

  @override
  State<LearningHubScreen> createState() => _LearningHubScreenState();
}

class _LearningHubScreenState extends State<LearningHubScreen> {
  late int _selectedIndex;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialSubTab.clamp(0, 2);
    widget.subTabRequest?.addListener(_onSubTabRequest);
  }

  @override
  void didUpdateWidget(covariant LearningHubScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.subTabRequest != widget.subTabRequest) {
      oldWidget.subTabRequest?.removeListener(_onSubTabRequest);
      widget.subTabRequest?.addListener(_onSubTabRequest);
    }
  }

  void _onSubTabRequest() {
    final target = widget.subTabRequest?.value;
    if (target == null || !mounted) return;
    final clamped = target.clamp(0, 2);
    if (_selectedIndex != clamped) {
      setState(() => _selectedIndex = clamped);
    }
  }

  @override
  void dispose() {
    widget.subTabRequest?.removeListener(_onSubTabRequest);
    super.dispose();
  }

  void _selectSubTab(int index) {
    if (_selectedIndex == index) return;
    HapticFeedback.selectionClick();
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final surface = isDark ? AppColors.darkCard : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final zh = UiL10n.zhEnabled;

    final tabs = <(IconData, String)>[
      (Icons.spa_outlined, zh ? "赞词" : "الأذكار"),
      (Icons.menu_book_outlined, zh ? "圣训" : "الحديث"),
      (Icons.volunteer_activism_outlined, zh ? "圣行" : "السنن"),
    ];

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
              child: Text(
                zh ? "学习" : "التعلّم",
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: textMain,
                  letterSpacing: -0.3,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Container(
                height: 46,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: border),
                ),
                child: Row(
                  children: [
                    for (int i = 0; i < tabs.length; i++)
                      Expanded(
                        child: _SegmentPill(
                          icon: tabs[i].$1,
                          label: tabs[i].$2,
                          selected: _selectedIndex == i,
                          primary: primary,
                          inactiveColor: textSub,
                          onTap: () => _selectSubTab(i),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: IndexedStack(
                index: _selectedIndex,
                children: [
                  AzkarCategoriesScreen(
                    embeddedInShell: true,
                    showAppBar: false,
                    bottomNavInset: widget.bottomNavInset,
                  ),
                  HadithHubScreen(
                    embeddedInShell: true,
                    bottomNavInset: widget.bottomNavInset,
                  ),
                  SunnahHubScreen(
                    embeddedInShell: true,
                    bottomNavInset: widget.bottomNavInset,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SegmentPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final Color primary;
  final Color inactiveColor;
  final VoidCallback onTap;

  const _SegmentPill({
    required this.icon,
    required this.label,
    required this.selected,
    required this.primary,
    required this.inactiveColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : inactiveColor;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.duration(context, AppMotion.spatialFast),
          curve: AppMotion.curve(context, AppMotion.spatialCurve),
          decoration: BoxDecoration(
            color: selected ? primary : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 13.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
