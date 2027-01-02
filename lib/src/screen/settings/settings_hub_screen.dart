import "package:al_furkan/src/core/update/app_update_service.dart";
import "package:al_furkan/src/screen/about/about_the_app.dart";
import "package:al_furkan/src/screen/offline_player/offline_player_screen.dart";
import "package:al_furkan/src/screen/qibla/qibla_direction.dart";
import "package:al_furkan/src/screen/quran_resources/quran_resources_view.dart";
import "package:al_furkan/src/screen/reading_stats/reading_stats_screen.dart";
import "package:al_furkan/src/screen/settings/app_language_settings.dart";
import "package:al_furkan/src/screen/settings/settings_page.dart";
import "package:al_furkan/src/screen/settings/widgets/home_widget_studio_screen.dart";
import "package:al_furkan/src/theme/app_colors.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";

/// Grouped, streamlined Settings hub (Tab 4).
/// Organizes 8 essential entries into 3 balanced editorial card sections:
/// `阅读与外观` (3) / `工具与资源` (3) / `通用` (2).
class SettingsHubScreen extends StatelessWidget {
  final bool embeddedInShell;
  final double bottomNavInset;

  const SettingsHubScreen({
    super.key,
    this.embeddedInShell = true,
    this.bottomNavInset = 0,
  });

  void _push(BuildContext context, Widget page) {
    HapticFeedback.selectionClick();
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final card = isDark ? AppColors.darkCard : AppColors.lightCard;
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final textMuted =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final accent = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final hairline = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final chevron = isDark
        ? Colors.white.withValues(alpha: 0.28)
        : Colors.black.withValues(alpha: 0.24);
    final zh = UiL10n.zhEnabled;

    return ListenableBuilder(
      listenable: AppUpdateService.instance,
      builder: (context, _) {
        final hasUpdateBadge = AppUpdateService.instance.state.hasBadge;
        final groups = <_HubGroup>[
      _HubGroup(
        title: zh ? "阅读与外观" : "القراءة والمظهر",
        entries: [
          _HubEntry(
            icon: Icons.auto_stories_outlined,
            title: zh ? "经书与外观设置" : "المظهر والمصحف",
            subtitle: zh ? "主题、纸色、字号、字体、排版与护眼" : "الخط والخلفية وأوضاع القراءة",
            onTap: () => _push(context, const SettingsPage()),
          ),
          _HubEntry(
            icon: Icons.widgets_outlined,
            title: zh ? "桌面小组件工坊" : UiL10n.t(context, "ويدجت آية اليوم"),
            subtitle: zh ? "三类组件独立配色与排版" : "تخصيص الشكل والتحديث",
            onTap: () => _push(context, const HomeWidgetStudioScreen()),
          ),
          _HubEntry(
            icon: Icons.bar_chart_rounded,
            title: zh ? "阅读统计" : UiL10n.t(context, "إحصائيات القراءة"),
            subtitle: zh ? "累计阅读与连续天数" : "صفحات وآيات وسلسلة",
            onTap: () => _push(context, const ReadingStatsScreen()),
          ),
        ],
      ),
      _HubGroup(
        title: zh ? "工具与资源" : "الأدوات والموارد",
        entries: [
          _HubEntry(
            icon: Icons.explore_outlined,
            title: zh ? "朝向指南针" : UiL10n.t(context, "اتجاه القبلة"),
            subtitle: zh ? "麦加天房方位校准与算法说明" : "البوصلة الذكية",
            onTap: () => _push(context, const QiblaDirection()),
          ),
          _HubEntry(
            icon: Icons.library_books_outlined,
            title: zh ? "古兰经资源库" : UiL10n.t(context, "المكتبة"),
            subtitle: zh ? "译本、经注、词法与相似经文" : "ترجمات وتفاسير ومصادر",
            onTap: () => _push(context, QuranResourcesView()),
          ),
          _HubEntry(
            icon: Icons.download_outlined,
            title: zh ? "离线诵读下载" : UiL10n.t(context, "المشغّل الأوفلاين"),
            subtitle: zh ? "诵读者音频缓存" : "تحميل التلاوات",
            onTap: () => _push(context, const OfflinePlayerScreen()),
          ),
        ],
      ),
      _HubGroup(
        title: zh ? "通用" : "عام",
        entries: [
          _HubEntry(
            icon: Icons.language_rounded,
            title: zh ? "语言" : UiL10n.t(context, "اللغة"),
            subtitle: zh ? "简体中文" : "العربية",
            onTap: () => _push(context, const AppLanguageSettings()),
          ),
          _HubEntry(
            icon: Icons.info_outline_rounded,
            title: zh ? "关于古兰经诵读" : UiL10n.t(context, "حول التطبيق"),
            subtitle: zh ? "免费无广告 · 开源阅读" : "مجاني بدون إعلانات",
            badgeText: hasUpdateBadge ? (zh ? "新版本" : "جديد") : null,
            onTap: () => _push(context, const AboutAppPage()),
          ),
        ],
      ),
    ];

        return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        bottom: false,
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            16,
            12,
            16,
            embeddedInShell ? (bottomNavInset + 28) : 32,
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 16),
              child: Text(
                zh ? "设置" : UiL10n.t(context, "الإعدادات"),
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: textMain,
                  letterSpacing: -0.3,
                ),
              ),
            ),
            for (final group in groups) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
                child: Text(
                  group.title,
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: textMuted,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              Container(
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: hairline, width: 0.8),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (int i = 0; i < group.entries.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 1,
                          thickness: 0.7,
                          indent: 52,
                          endIndent: 16,
                          color: hairline,
                        ),
                      _buildRow(
                        item: group.entries[i],
                        accent: accent,
                        textMain: textMain,
                        textMuted: textMuted,
                        chevron: chevron,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
      },
    );
  }

  Widget _buildRow({
    required _HubEntry item,
    required Color accent,
    required Color textMain,
    required Color textMuted,
    required Color chevron,
  }) {
    return InkWell(
      onTap: item.onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
        child: Row(
          children: [
            SizedBox(
              width: 24,
              child: Icon(item.icon, size: 21, color: accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: textMain,
                    ),
                  ),
                  const SizedBox(height: 1.5),
                  Text(
                    item.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 12,
                      color: textMuted,
                    ),
                  ),
                ],
              ),
            ),
            if (item.badgeText != null) ...[
              Container(
                margin: const EdgeInsets.only(right: 6),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: Color(0xFFE53935),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      item.badgeText!,
                      style: TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: accent,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: chevron,
            ),
          ],
        ),
      ),
    );
  }
}

class _HubGroup {
  final String title;
  final List<_HubEntry> entries;

  const _HubGroup({required this.title, required this.entries});
}

class _HubEntry {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? badgeText;
  final VoidCallback onTap;

  const _HubEntry({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.badgeText,
    required this.onTap,
  });
}
