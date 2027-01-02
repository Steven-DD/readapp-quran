import "package:al_furkan/src/resources/quran_resources/meta/meta_data_surah.dart";
import "package:al_furkan/src/screen/learning/widgets/learning_list_widgets.dart";
import "package:al_furkan/src/screen/surah_list_view/model/surah_info_model.dart";
import "package:al_furkan/src/screen/surah_list_view/surah_list_view.dart";
import "package:al_furkan/src/theme/app_colors.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";

class AyaIndexPage extends StatelessWidget {
  final bool isEmbedded;
  final void Function(int page, String ayahKey)? onOpenLocation;

  const AyaIndexPage({
    super.key,
    this.isEmbedded = false,
    this.onOpenLocation,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final Color textMain =
        isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final Color textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final String title =
        UiL10n.zhEnabled ? "章目索引" : UiL10n.t(context, "السور");

    final surahList = SurahListView(
      onOpenLocation: onOpenLocation,
      surahInfoList:
          metaDataSurah.values.map((v) => SurahInfoModel.fromMap(v)).toList(),
    );

    if (isEmbedded) {
      return Scaffold(
        backgroundColor: bg,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 10, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontFamily: "NotoSans",
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: textMain,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(Icons.close_rounded, color: textSub, size: 22),
                    ),
                  ],
                ),
              ),
              Expanded(child: surahList),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: bg,
      appBar: learningSubPageAppBar(context, title: title),
      body: SafeArea(
        top: false,
        child: surahList,
      ),
    );
  }
}
