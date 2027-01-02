import "dart:convert";

import "package:al_furkan/src/resources/translation/language_cubit.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:flutter_bloc/flutter_bloc.dart";

Map<String, dynamic> surahNameLocalization = {};
Map<String, dynamic> surahMeaningLocalization = {};

Future<void> loadMetaSurah() async {
  if (surahNameLocalization.isEmpty) {
    surahNameLocalization = jsonDecode(
      await rootBundle.loadString(
        "assets/meta_data/surah_name_localization.json",
      ),
    );
  }

  if (surahMeaningLocalization.isEmpty) {
    surahMeaningLocalization = jsonDecode(
      await rootBundle.loadString(
        "assets/meta_data/surah_meaning_localization.json",
      ),
    );
  }
}

String getSurahName(BuildContext context, int index) {
  if (surahNameLocalization.isEmpty) return "سورة $index";
  final Locale locale = context.read<LanguageCubit>().state.locale;
  final data =
      surahNameLocalization[locale.languageCode] ??
      surahNameLocalization["en"] ??
      surahNameLocalization["ar"];
  if (data == null) return "سورة $index";
  final list = List<String>.from(data);
  if (index < 1 || index > list.length) return "سورة $index";
  return list[index - 1];
}

String getSurahNameArabic(int index) {
  if (surahNameLocalization.isEmpty || surahNameLocalization["ar"] == null) {
    return "سورة $index";
  }
  final list = List<String>.from(surahNameLocalization["ar"]);
  if (index < 1 || index > list.length) return "سورة $index";
  return list[index - 1];
}

/// Static locale-aware surah name for non-context callers (notifications,
/// media bar, home widgets). Returns Chinese when [UiL10n.zhEnabled] is true.
String getSurahNameLocalized(int index) {
  if (surahNameLocalization.isEmpty) {
    return UiL10n.fmtStatic("سورة {n}", {"n": index});
  }
  final lang = UiL10n.zhEnabled ? "zh" : "ar";
  final data =
      surahNameLocalization[lang] ??
      surahNameLocalization["en"] ??
      surahNameLocalization["ar"];
  if (data == null) return UiL10n.fmtStatic("سورة {n}", {"n": index});
  final list = List<String>.from(data);
  if (index < 1 || index > list.length) {
    return UiL10n.fmtStatic("سورة {n}", {"n": index});
  }
  return list[index - 1];
}

String getSurahMeaning(BuildContext context, int index) {
  if (surahMeaningLocalization.isEmpty) return "";
  final Locale locale = context.read<LanguageCubit>().state.locale;
  final data =
      surahMeaningLocalization[locale.languageCode] ??
      surahMeaningLocalization["en"];
  if (data == null) return "";
  final list = List<String>.from(data);
  if (index < 1 || index > list.length) return "";
  return list[index - 1];
}
