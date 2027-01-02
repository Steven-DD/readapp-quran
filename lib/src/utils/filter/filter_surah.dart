import "package:al_furkan/src/resources/quran_resources/meaning_of_surah.dart";
import "package:al_furkan/src/resources/quran_resources/meta/meta_data_surah.dart";
import "package:al_furkan/src/resources/translation/language_cubit.dart";
import "package:al_furkan/src/screen/surah_list_view/model/surah_info_model.dart";
import "package:al_furkan/src/utils/filter/search_pattern_in_text.dart";
import "package:flutter/widgets.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:intl/intl.dart";
import "package:qcf_quran/qcf_quran.dart" as qcf;

List<SurahInfoModel> getFilteredSurah(
  BuildContext context,
  String filterString,
) {
  final List<SurahInfoModel> surahInfoList =
      metaDataSurah.values.map((e) => SurahInfoModel.fromMap(e)).toList();
  final String query = filterString.trim().toLowerCase();
  if (query.isEmpty) {
    return surahInfoList;
  }

  String langCode;
  try {
    langCode = context.read<LanguageCubit>().state.locale.languageCode;
  } catch (_) {
    langCode = Localizations.maybeLocaleOf(context)?.languageCode ?? "en";
  }
  final NumberFormat numberFormat = NumberFormat.decimalPattern(langCode);

  final List<({SurahInfoModel surah, int rank})> directMatches = [];
  for (final surah in surahInfoList) {
    final String idStr = "${surah.id}";
    final String localizedId = numberFormat.format(surah.id).toLowerCase();
    final String localizedName = getSurahName(context, surah.id).toLowerCase();
    final String simpleName = qcf.getSurahName(surah.id).toLowerCase();
    final String arabicName = qcf.getSurahNameArabic(surah.id).toLowerCase();
    final String meaning = getSurahMeaning(context, surah.id).toLowerCase();

    int? rank;
    if (idStr == query || localizedId == query) {
      rank = 0;
    } else if (localizedName == query ||
        simpleName == query ||
        arabicName == query) {
      rank = 1;
    } else if (localizedName.startsWith(query) ||
        simpleName.startsWith(query) ||
        arabicName.startsWith(query) ||
        idStr.startsWith(query) ||
        localizedId.startsWith(query)) {
      rank = 2;
    } else if (localizedName.contains(query) ||
        simpleName.contains(query) ||
        arabicName.contains(query) ||
        meaning.contains(query) ||
        idStr.contains(query) ||
        localizedId.contains(query)) {
      rank = 3;
    }

    if (rank != null) {
      directMatches.add((surah: surah, rank: rank));
    }
  }

  if (directMatches.isNotEmpty) {
    directMatches.sort((a, b) {
      final byRank = a.rank.compareTo(b.rank);
      if (byRank != 0) return byRank;
      return a.surah.id.compareTo(b.surah.id);
    });
    return directMatches.map((e) => e.surah).toList();
  }

  if (query.length < 2) {
    return const <SurahInfoModel>[];
  }

  final List<({SurahInfoModel surah, double score})> fuzzyMatches = [];
  for (final surah in surahInfoList) {
    final String localizedName = getSurahName(context, surah.id).toLowerCase();
    final String simpleName = qcf.getSurahName(surah.id).toLowerCase();
    final String arabicName = qcf.getSurahNameArabic(surah.id).toLowerCase();
    final String haystack =
        "${surah.id} $localizedName $simpleName $arabicName".toLowerCase();
    final double score = searchPatternInText(query, haystack);
    if (score >= 60.0) {
      fuzzyMatches.add((surah: surah, score: score));
    }
  }

  fuzzyMatches.sort((a, b) {
    final byScore = b.score.compareTo(a.score);
    if (byScore != 0) return byScore;
    return a.surah.id.compareTo(b.surah.id);
  });
  return fuzzyMatches.map((e) => e.surah).toList();
}
