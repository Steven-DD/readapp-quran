import "package:al_furkan/src/screen/hadith/hadith_detail_screen.dart";
import "package:al_furkan/src/screen/hadith/models/hadith_models.dart";
import "package:al_furkan/src/screen/learning/widgets/learning_list_widgets.dart";
import "package:al_furkan/src/theme/app_colors.dart";
import "package:flutter/material.dart";
import "package:gap/gap.dart";

class HadithListScreen extends StatefulWidget {
  final String title;
  final List<HadithEntry> hadiths;

  const HadithListScreen({
    super.key,
    required this.title,
    required this.hadiths,
  });

  @override
  State<HadithListScreen> createState() => _HadithListScreenState();
}

class _HadithListScreenState extends State<HadithListScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = "";

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<HadithEntry> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return widget.hadiths;
    return widget.hadiths.where((e) {
      return e.title.toLowerCase().contains(q) ||
          e.hadeeth.toLowerCase().contains(q) ||
          e.attribution.toLowerCase().contains(q) ||
          e.hadeethAr.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final card = isDark ? AppColors.darkCard : AppColors.lightCard;
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final items = _filtered;

    return Scaffold(
      backgroundColor: bg,
      appBar: learningSubPageAppBar(context, title: widget.title),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: LearningSearchBar(
              controller: _searchCtrl,
              query: _query,
              hintText: "筛选本分类圣训...",
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: items.isEmpty
                ? Center(
                    child: Text(
                      "未找到匹配的圣训",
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
                      final h = items[index];
                      final gradeColor = h.grade == "健全"
                          ? const Color(0xFF16A34A)
                          : (h.grade == "优良"
                              ? const Color(0xFFD97706)
                              : primary);
                      return Material(
                        color: card,
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => HadithDetailScreen(
                                  categoryTitle: widget.title,
                                  hadiths: items,
                                  initialIndex: index,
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
                                Text(
                                  h.title.isNotEmpty ? h.title : h.hadeeth,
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
                                const Gap(6),
                                Text(
                                  h.hadeeth,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: "NotoSans",
                                    fontSize: 13.5,
                                    height: 1.55,
                                    color: textSub,
                                  ),
                                ),
                                const Gap(10),
                                Row(
                                  children: [
                                    if (h.grade.isNotEmpty)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: gradeColor.withValues(
                                            alpha: isDark ? 0.18 : 0.10,
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          h.grade,
                                          style: TextStyle(
                                            fontFamily: "NotoSans",
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: gradeColor,
                                          ),
                                        ),
                                      ),
                                    const Gap(8),
                                    Expanded(
                                      child: Text(
                                        h.attribution,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: "NotoSans",
                                          fontSize: 12,
                                          color: textSub,
                                        ),
                                      ),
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
    );
  }
}
