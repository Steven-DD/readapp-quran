import "dart:async";

import "package:al_furkan/l10n/app_localizations.dart";
import "package:al_furkan/src/core/navigation/wahy_page_route.dart";
import "package:al_furkan/src/resources/quran_resources/meaning_of_surah.dart";
import "package:al_furkan/src/screen/learning/widgets/learning_list_widgets.dart";
import "package:al_furkan/src/screen/quran_script_view/quran_script_view.dart";
import "package:al_furkan/src/screen/surah_list_view/model/surah_info_model.dart";
import "package:al_furkan/src/theme/app_colors.dart";
import "package:al_furkan/src/utils/filter/filter_surah.dart";
import "package:al_furkan/src/utils/number_localization.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:gap/gap.dart";
import "package:qcf_quran/qcf_quran.dart" as qcf;

class SurahListView extends StatefulWidget {
  final List<SurahInfoModel> surahInfoList;
  final void Function(int page, String ayahKey)? onOpenLocation;

  const SurahListView({
    super.key,
    required this.surahInfoList,
    this.onOpenLocation,
  });

  @override
  State<SurahListView> createState() => _SurahListViewState();
}

class _SurahListViewState extends State<SurahListView> {
  final TextEditingController searchController = TextEditingController();
  final ScrollController scrollController = ScrollController();
  Timer? _debounce;
  String _query = "";

  @override
  void initState() {
    super.initState();
    if (surahNameLocalization.isEmpty || surahMeaningLocalization.isEmpty) {
      loadMetaSurah().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    searchController.dispose();
    scrollController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    if (value.isEmpty) {
      if (mounted) setState(() => _query = "");
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 180), () {
      if (mounted) setState(() => _query = value);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (surahNameLocalization.isEmpty || surahMeaningLocalization.isEmpty) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
      return Center(child: CircularProgressIndicator(color: primary));
    }

    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool zh = UiL10n.zhEnabled;
    final Color card = isDark ? AppColors.darkCard : AppColors.lightCard;
    final Color border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final Color primary =
        isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final Color textMain =
        isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final Color textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final List<SurahInfoModel> filteredSurah =
        getFilteredSurah(context, _query);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          LearningSearchBar(
            controller: searchController,
            query: _query,
            hintText: zh ? "搜索章节名称或序号..." : l10n.searchForASurah,
            onChanged: _onSearchChanged,
            onClear: () {
              _debounce?.cancel();
              setState(() => _query = "");
            },
          ),
          const Gap(12),
          Expanded(
            child: filteredSurah.isEmpty
                ? Center(
                    child: Text(
                      zh ? "未找到匹配的章节" : UiL10n.t(context, "لا توجد نتائج."),
                      style: TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 14.5,
                        color: textSub,
                      ),
                    ),
                  )
                : Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: card,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: border, width: 0.8),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ListView.separated(
                      controller: scrollController,
                      physics: const BouncingScrollPhysics(),
                      padding: EdgeInsets.zero,
                      itemCount: filteredSurah.length,
                      separatorBuilder: (_, _) => Divider(
                        height: 1,
                        thickness: 0.7,
                        indent: 60,
                        endIndent: 16,
                        color: border,
                      ),
                      itemBuilder: (context, index) {
                        final surah = filteredSurah[index];
                        final surahId = surah.id;
                        final surahName = getSurahName(context, surahId);
                        final placeLabel = surah.revelationPlace == "makkah"
                            ? (zh ? "麦加章" : "مكية")
                            : (zh ? "麦地那章" : "مدنية");
                        final ayahsText = zh
                            ? "${surah.versesCount} 节"
                            : l10n.ayahsCount(
                                localizedNumber(context, surah.versesCount),
                              );
                        final hasSajda = qcf.isSajdaVerse(surahId, 1) ||
                            qcf.allSajdaVerses.any((s) => s.surah == surahId);

                        return InkWell(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            final onOpen = widget.onOpenLocation;
                            if (onOpen != null) {
                              onOpen(
                                qcf.getPageNumber(surahId, 1),
                                "$surahId:1",
                              );
                              return;
                            }
                            Navigator.push(
                              context,
                              WahyPageRoute(
                                page: QuranScriptView(
                                  startKey: "$surahId:1",
                                  endKey: "$surahId:${surah.versesCount}",
                                ),
                              ),
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: primary.withValues(
                                      alpha: isDark ? 0.16 : 0.10,
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    localizedNumber(context, surahId),
                                    style: TextStyle(
                                      fontFamily: "NotoSans",
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: primary,
                                    ),
                                  ),
                                ),
                                const Gap(12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        surahName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: "NotoSans",
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: textMain,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        "$placeLabel · $ayahsText",
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: "NotoSans",
                                          fontSize: 12,
                                          color: textSub,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Gap(8),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (hasSajda)
                                      Padding(
                                        padding: const EdgeInsetsDirectional.only(
                                          end: 4,
                                        ),
                                        child: Text(
                                          "۩",
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: primary,
                                          ),
                                        ),
                                      ),
                                    Text(
                                      "surah${surahId.toString().padLeft(3, '0')}",
                                      style: TextStyle(
                                        fontSize: 18,
                                        color: textMain.withValues(alpha: 0.85),
                                        fontFamily: "surah-name-v1",
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
