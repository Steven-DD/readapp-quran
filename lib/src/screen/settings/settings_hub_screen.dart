import "package:al_furkan/src/core/unified_quran_settings/quran_settings_bottom_sheet.dart";
import "package:al_furkan/src/screen/about/about_the_app.dart";
import "package:al_furkan/src/screen/custom_playlist/custom_playlist_screen.dart";
import "package:al_furkan/src/screen/mushaf/index/aya_index_page.dart";
import "package:al_furkan/src/screen/offline_player/offline_player_screen.dart";
import "package:al_furkan/src/screen/prayer_time/prayer_settings_screen.dart";
import "package:al_furkan/src/screen/qibla/qibla_direction.dart";
import "package:al_furkan/src/screen/quran_resources/quran_resources_view.dart";
import "package:al_furkan/src/screen/reading_stats/reading_stats_screen.dart";
import "package:al_furkan/src/screen/settings/app_language_settings.dart";
import "package:al_furkan/src/screen/settings/notification_settings_page_enhanced.dart";
import "package:al_furkan/src/screen/settings/settings_page.dart";
import "package:al_furkan/src/screen/settings/widgets/home_widget_studio_screen.dart";
import "package:al_furkan/src/screen/smart_khatma/smart_khatma_page.dart";
import "package:al_furkan/src/theme/app_colors.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";

/// Grouped, decluttered Settings hub (Tab 4).
/// Organizes the 13 settings & utility entries into 4 clean editorial card
/// sections (`我的功修` / `外观与经书` / `礼拜与提醒` / `资源与通用`).
/// Sunnah prayer guidance now lives under Tab 3 (`学习 → 圣行`).
class SettingsHubScreen extends StatelessWidget {
  final VoidCallback? onOpenBookmarks;
  final void Function(int page, String ayahKey)? onJumpToLocation;
  final bool embeddedInShell;
  final double bottomNavInset;

  const SettingsHubScreen({
    super.key,
    this.onOpenBookmarks,
    this.onJumpToLocation,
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

    final groups = <_HubGroup>[
      _HubGroup(
        title: zh ? "我的功修" : "عبادتي",
        entries: [
          _HubEntry(
            icon: Icons.bookmarks_outlined,
            title: zh ? "书签与笔记" : UiL10n.t(context, "الفهرس والانتقال"),
            subtitle: zh ? "已收藏的经文与心得" : "العلامات والملاحظات",
            onTap: () {
              HapticFeedback.selectionClick();
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AyaIndexPage(
                    initialTabIndex: 2,
                    isEmbedded: false,
                    onOpenLocation: onJumpToLocation == null
                        ? null
                        : (page, ayahKey) {
                            Navigator.of(context, rootNavigator: true)
                                .popUntil((route) => route.isFirst);
                            onJumpToLocation!(page, ayahKey);
                          },
                  ),
                ),
              );
            },
          ),
          _HubEntry(
            icon: Icons.auto_awesome_outlined,
            title: zh ? "通读计划" : UiL10n.t(context, "مساحة الختمة"),
            subtitle: zh ? "每日阅读进度管理" : "متابعة الختمة اليومية",
            onTap: () => _push(context, const SmartKhatmaPage()),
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
        title: zh ? "外观与经书" : "المظهر والمصحف",
        entries: [
          _HubEntry(
            icon: Icons.text_fields_rounded,
            title: zh ? "经书与字体设置" : UiL10n.t(context, "إعدادات المصحف"),
            subtitle: zh ? "经书背景、字号、高亮与显示方式" : "الخط والترجمة والعرض",
            onTap: () {
              HapticFeedback.selectionClick();
              QuranSettingsBottomSheet.show(context);
            },
          ),
          _HubEntry(
            icon: Icons.palette_outlined,
            title: zh ? "外观与阅读偏好" : UiL10n.t(context, "المظهر العام"),
            subtitle: zh ? "主题模式、自动滚动与护眼" : "فاتح / داكن / تلقائي",
            onTap: () => _push(context, const SettingsPage()),
          ),
          _HubEntry(
            icon: Icons.widgets_outlined,
            title: zh ? "桌面小组件工坊" : UiL10n.t(context, "ويدجت آية اليوم"),
            subtitle: zh ? "三类组件独立配色与排版" : "تخصيص الشكل والتحديث",
            onTap: () => _push(context, const HomeWidgetStudioScreen()),
          ),
        ],
      ),
      _HubGroup(
        title: zh ? "礼拜与提醒" : "الصلاة والتنبيهات",
        entries: [
          _HubEntry(
            icon: Icons.explore_outlined,
            title: zh ? "朝向指南针" : UiL10n.t(context, "اتجاه القبلة"),
            subtitle: zh ? "麦加天房方位校准" : "البوصلة الذكية",
            onTap: () => _push(context, QiblaDirection()),
          ),
          _HubEntry(
            icon: Icons.schedule_rounded,
            title: zh ? "礼拜计算与提醒" : "تنبيهات وحساب الصلاة",
            subtitle: zh ? "教法学派、算法、微调与提醒" : "المذهب وطريقة الحساب والتنبيه",
            onTap: () => _push(context, const PrayerSettingsScreen()),
          ),
          _HubEntry(
            icon: Icons.notifications_none_rounded,
            title: zh ? "日常提醒与通知" : UiL10n.t(context, "الإشعارات"),
            subtitle: zh ? "通读计划、每日经文与早晚赞词" : "الختمة وآية اليوم والأذكار",
            onTap: () => _push(context, const NotificationSettingsPageEnhanced()),
          ),
        ],
      ),
      _HubGroup(
        title: zh ? "资源与通用" : "الموارد وعام",
        entries: [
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
            trailingAction: IconButton(
              tooltip: zh ? "自建播放列表" : UiL10n.t(context, "قوائم التشغيل"),
              visualDensity: VisualDensity.compact,
              onPressed: () => _push(context, const CustomPlaylistScreen()),
              icon: Icon(Icons.queue_music_rounded, size: 20, color: accent),
            ),
          ),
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
            ?item.trailingAction,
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
  final VoidCallback onTap;
  final Widget? trailingAction;

  const _HubEntry({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailingAction,
  });
}
