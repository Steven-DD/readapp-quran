import "package:al_furkan/src/screen/azkar/azkar_detail_screen.dart";
import "package:al_furkan/src/screen/learning/widgets/learning_list_widgets.dart";
import "package:al_furkan/src/theme/app_colors.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";
import "package:gap/gap.dart";

/// Level-2 Azkar flat list screen under a selected category.
/// Tapping an item opens Level-3 `AzkarDetailScreen` at `initialIndex`.
class AzkarListScreen extends StatefulWidget {
  final String categoryName;
  final List<Map<String, dynamic>> azkarList;
  final Color primary;

  const AzkarListScreen({
    super.key,
    required this.categoryName,
    required this.azkarList,
    required this.primary,
  });

  @override
  State<AzkarListScreen> createState() => _AzkarListScreenState();
}

class _AzkarListScreenState extends State<AzkarListScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = "";

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return widget.azkarList;
    return widget.azkarList.where((e) {
      final zh = e["translation_zh"]?.toString().toLowerCase() ?? "";
      final descZh = e["description_zh"]?.toString().toLowerCase() ?? "";
      final refZh = e["reference_zh"]?.toString().toLowerCase() ?? "";
      final ar = e["zekr"]?.toString().toLowerCase() ?? "";
      return zh.contains(q) ||
          descZh.contains(q) ||
          refZh.contains(q) ||
          ar.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final card = isDark ? AppColors.darkCard : AppColors.lightCard;
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final items = _filtered;
    final zh = UiL10n.zhEnabled;

    return Directionality(
      textDirection: UiL10n.rtl(context),
      child: Scaffold(
        backgroundColor: bg,
        appBar: learningSubPageAppBar(
          context,
          title: UiL10n.t(context, widget.categoryName),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: LearningSearchBar(
                controller: _searchCtrl,
                query: _query,
                hintText: zh ? "筛选本分类赞词..." : "ابحث في هذا القسم...",
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            Expanded(
              child: items.isEmpty
                  ? Center(
                      child: Text(
                        zh ? "未找到匹配的赞词" : "لا توجد نتائج.",
                        style: TextStyle(
                          fontFamily: "NotoSans",
                          color: textSub,
                          fontSize: 14.5,
                        ),
                      ),
                    )
                  : ListView.separated(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const Gap(10),
                      itemBuilder: (context, index) {
                        final item = items[index];
                        final rawCount = item["count"]?.toString() ?? "1";
                        final count = int.tryParse(rawCount) ?? 1;
                        final countLabel = zh
                            ? "念诵 ${count <= 0 ? 1 : count} 遍"
                            : (count <= 1 ? "مرة واحدة" : "$count مرات");
                        final translationZh =
                            item["translation_zh"]?.toString().trim() ?? "";
                        final zekr = item["zekr"]?.toString().trim() ?? "";
                        final refZh =
                            item["reference_zh"]?.toString().trim() ?? "";
                        final refAr =
                            item["reference"]?.toString().trim() ?? "";
                        final displayRef = zh && refZh.isNotEmpty ? refZh : refAr;
                        final hasAudio =
                            (item["audio"]?.toString().trim() ?? "").isNotEmpty;

                        return Material(
                          color: card,
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => AzkarDetailScreen(
                                    categoryName: widget.categoryName,
                                    azkarList: [items[index]],
                                    primary: widget.primary,
                                  ),
                                ),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.all(15),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: border, width: 0.8),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (zh && translationZh.isNotEmpty) ...[
                                    Text(
                                      translationZh,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: "NotoSans",
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        height: 1.45,
                                        color: textMain,
                                      ),
                                    ),
                                    if (zekr.isNotEmpty) ...[
                                      const Gap(6),
                                      SizedBox(
                                        width: double.infinity,
                                        child: Text(
                                          zekr,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textDirection: TextDirection.rtl,
                                          textAlign: TextAlign.start,
                                          style: TextStyle(
                                            fontFamily: "Amiri-Regular",
                                            fontFamilyFallback: const [
                                              "AlQuranNeov5x1",
                                              "KFGQPC-Uthmanic-HAFS-Regular",
                                            ],
                                            fontSize: 14,
                                            height: 1.55,
                                            color: textSub,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ] else
                                    Text(
                                      zekr,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      textDirection: TextDirection.rtl,
                                      style: TextStyle(
                                        fontFamily: "Amiri-Regular",
                                        fontFamilyFallback: const [
                                          "AlQuranNeov5x1",
                                          "KFGQPC-Uthmanic-HAFS-Regular",
                                        ],
                                        fontSize: 16,
                                        height: 1.65,
                                        color: textMain,
                                      ),
                                    ),
                                  const Gap(10),
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: widget.primary.withValues(
                                            alpha: isDark ? 0.18 : 0.10,
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          countLabel,
                                          style: TextStyle(
                                            fontFamily: "NotoSans",
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: widget.primary,
                                          ),
                                        ),
                                      ),
                                      if (hasAudio) ...[
                                        const Gap(6),
                                        Icon(
                                          Icons.volume_up_outlined,
                                          size: 14,
                                          color: widget.primary,
                                        ),
                                      ],
                                      const Gap(8),
                                      Expanded(
                                        child: Text(
                                          displayRef,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontFamily: "NotoSans",
                                            fontSize: 12,
                                            color: textSub,
                                          ),
                                        ),
                                      ),
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        size: 18,
                                        color: textSub.withValues(alpha: 0.6),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
