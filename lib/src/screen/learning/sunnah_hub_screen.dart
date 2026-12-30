import "package:al_furkan/features/sunnah/presentation/screens/sunnah_prayer_screen_v2.dart";
import "package:al_furkan/src/screen/learning/widgets/learning_list_widgets.dart";
import "package:al_furkan/src/screen/prayer_time/sunnah_wudu_page.dart";
import "package:al_furkan/src/theme/app_colors.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:gap/gap.dart";

/// Level-1 Sunnah hub embedded inside `LearningHubScreen` (Sub-tab 2).
/// Flat search bar + flat Sunnah topic list (`拜功圣行`, `小净圣行`).
/// Tapping an item opens its standalone Level-2 detail page.
class SunnahHubScreen extends StatefulWidget {
  final bool embeddedInShell;
  final double bottomNavInset;

  const SunnahHubScreen({
    super.key,
    this.embeddedInShell = false,
    this.bottomNavInset = 0,
  });

  @override
  State<SunnahHubScreen> createState() => _SunnahHubScreenState();
}

class _SunnahTopicItem {
  final String id;
  final IconData icon;
  final String titleZh;
  final String titleAr;
  final String subtitleZh;
  final String subtitleAr;
  final List<String> keywords;

  const _SunnahTopicItem({
    required this.id,
    required this.icon,
    required this.titleZh,
    required this.titleAr,
    required this.subtitleZh,
    required this.subtitleAr,
    required this.keywords,
  });
}

class _SunnahHubScreenState extends State<SunnahHubScreen> {
  static const List<_SunnahTopicItem> _topics = <_SunnahTopicItem>[
    _SunnahTopicItem(
      id: "prayer",
      icon: Icons.mosque_outlined,
      titleZh: "拜功圣行",
      titleAr: "سنن الصلاة",
      subtitleZh: "10 项核心要素与圣行 · 经训依据与学者论述",
      subtitleAr: "10 أركان وسنن · أدلة وأقوال العلماء",
      keywords: [
        "礼拜",
        "拜功",
        "立",
        "大赞",
        "举手",
        "右手",
        "开拜",
        "开端章",
        "鞠躬",
        "叩头",
        "末坐",
        "色兰",
        "要素",
        "الصلاة",
        "القيام",
        "تكبيرة",
        "الفاتحة",
        "الركوع",
        "السجود",
        "التشهد",
        "التسليم",
      ],
    ),
    _SunnahTopicItem(
      id: "wudu",
      icon: Icons.water_drop_outlined,
      titleZh: "小净圣行",
      titleAr: "سنن الوضوء",
      subtitleZh: "13 项完整步骤与圣行 · 经训依据与学者论述",
      subtitleAr: "13 خطوة وسنة · أدلة وأقوال العلماء",
      keywords: [
        "小净",
        "洁净",
        "举意",
        "念主之名",
        "洗双手",
        "漱口",
        "呛鼻",
        "洗脸",
        "捋须",
        "洗双手至肘",
        "肘",
        "拨指",
        "抹头",
        "拭耳",
        "洗双脚",
        "顺序",
        "小净后",
        "الوضوء",
        "النية",
        "التسمية",
        "المضمضة",
        "الاستنشاق",
        "الوجه",
        "اليدين",
        "الرأس",
        "الأذنين",
        "الرجلين",
      ],
    ),
  ];

  final TextEditingController _searchCtrl = TextEditingController();
  String _query = "";

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<_SunnahTopicItem> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _topics;
    return _topics.where((t) {
      if (t.titleZh.toLowerCase().contains(q) ||
          t.titleAr.toLowerCase().contains(q) ||
          t.subtitleZh.toLowerCase().contains(q) ||
          t.subtitleAr.toLowerCase().contains(q)) {
        return true;
      }
      return t.keywords.any((k) => k.toLowerCase().contains(q));
    }).toList();
  }

  void _openTopic(_SunnahTopicItem topic) {
    HapticFeedback.selectionClick();
    final page = topic.id == "prayer"
        ? const SunnahPrayerScreenV2(showTabs: false)
        : const SunnahWuduPage(embedded: false);
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => page),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final zh = UiL10n.zhEnabled;
    final items = _filtered;
    final bottomPad = widget.embeddedInShell ? (widget.bottomNavInset + 24) : 28.0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          const Gap(2),
          LearningSearchBar(
            controller: _searchCtrl,
            query: _query,
            hintText: zh ? "搜索圣行主题或步骤关键词..." : "ابحث في السنن...",
            onChanged: (v) => setState(() => _query = v),
          ),
          const Gap(14),
          Expanded(
            child: items.isEmpty
                ? Center(
                    child: Text(
                      zh ? "未找到匹配的圣行" : "لا توجد نتائج.",
                      style: TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 14.5,
                        color: textSub,
                      ),
                    ),
                  )
                : ListView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.only(bottom: bottomPad),
                    children: [
                      LearningFlatGroupCard(
                        children: [
                          for (final item in items)
                            LearningFlatRow(
                              icon: item.icon,
                              title: zh ? item.titleZh : item.titleAr,
                              subtitle: zh ? item.subtitleZh : item.subtitleAr,
                              onTap: () => _openTopic(item),
                            ),
                        ],
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
