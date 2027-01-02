import "dart:convert";
import "dart:io";

import "package:al_furkan/src/resources/quran_resources/meaning_of_surah.dart";
import "package:al_furkan/src/resources/translation/language_cubit.dart";
import "package:al_furkan/src/resources/translation/languages.dart";
import "package:flutter/material.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late Map<String, dynamic> prevNames;
  late Map<String, dynamic> prevMeanings;

  setUpAll(() {
    prevNames = surahNameLocalization;
    prevMeanings = surahMeaningLocalization;

    surahNameLocalization = jsonDecode(
      File("assets/meta_data/surah_name_localization.json").readAsStringSync(),
    ) as Map<String, dynamic>;
    surahMeaningLocalization = jsonDecode(
      File("assets/meta_data/surah_meaning_localization.json")
          .readAsStringSync(),
    ) as Map<String, dynamic>;
  });

  tearDownAll(() {
    surahNameLocalization = prevNames;
    surahMeaningLocalization = prevMeanings;
  });

  testWidgets(
    "getSurahMeaning uses localized meaning when present and falls back to surahMeaningLocalization['en'], not surahNameLocalization['en']",
    (tester) async {
      // Pick a language in usedAppLanguageMap and remove it from the in-memory
      // surahMeaningLocalization map to exercise the fallback branch.
      final jaLocale = usedAppLanguageMap.firstWhere(
        (l) => l.locale.languageCode == "ja",
      );
      surahMeaningLocalization.remove("ja");
      final languageCubit = LanguageCubit(jaLocale);
      addTearDown(languageCubit.close);

      late BuildContext capturedContext;
      await tester.pumpWidget(
        BlocProvider<LanguageCubit>.value(
          value: languageCubit,
          child: MaterialApp(
            home: Builder(
              builder: (context) {
                capturedContext = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      // Missing locale key must fall back to surahMeaningLocalization["en"], not surahNameLocalization["en"]
      expect(getSurahMeaning(capturedContext, 1), equals("The Opening"));
      expect(
        getSurahMeaning(capturedContext, 1),
        isNot(equals(surahNameLocalization["en"][0])),
      );
      expect(getSurahMeaning(capturedContext, 2), equals("The Cow"));

      // Out-of-bounds indices return empty string
      expect(getSurahMeaning(capturedContext, 0), isEmpty);
      expect(getSurahMeaning(capturedContext, 115), isEmpty);
    },
  );
}
