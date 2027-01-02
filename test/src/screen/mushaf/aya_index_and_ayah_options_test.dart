import "dart:convert";
import "dart:io";

import "package:al_furkan/l10n/app_localizations.dart";
import "package:al_furkan/src/resources/quran_resources/meaning_of_surah.dart";
import "package:al_furkan/src/resources/translation/language_cubit.dart";
import "package:al_furkan/src/resources/translation/languages.dart";
import "package:al_furkan/src/screen/learning/widgets/learning_list_widgets.dart";
import "package:al_furkan/src/screen/mushaf/index/aya_index_page.dart";
import "package:al_furkan/src/screen/quran_reader/widgets/ayah_options_sheet.dart";
import "package:al_furkan/src/theme/app_theme.dart";
import "package:al_furkan/src/theme/controller/theme_cubit.dart";
import "package:al_furkan/src/theme/functions/theme_functions.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:flutter_localizations/flutter_localizations.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

void main() {
  final originalZh = UiL10n.zhEnabled;
  late Map<String, dynamic> prevNames;
  late Map<String, dynamic> prevMeanings;
  late ThemeCubit themeCubit;
  late LanguageCubit languageCubit;

  setUp(() async {
    UiL10n.zhEnabled = true;
    SharedPreferences.setMockInitialValues({});
    await ThemeFunctions.initThemeFunction();
    prevNames = surahNameLocalization;
    prevMeanings = surahMeaningLocalization;
    surahNameLocalization = jsonDecode(
      File("assets/meta_data/surah_name_localization.json").readAsStringSync(),
    ) as Map<String, dynamic>;
    surahMeaningLocalization = jsonDecode(
      File("assets/meta_data/surah_meaning_localization.json")
          .readAsStringSync(),
    ) as Map<String, dynamic>;
    themeCubit = ThemeCubit();
    languageCubit = LanguageCubit(defaultAppLocalization);
  });

  tearDown(() async {
    UiL10n.zhEnabled = originalZh;
    surahNameLocalization = prevNames;
    surahMeaningLocalization = prevMeanings;
    await themeCubit.close();
    await languageCubit.close();
  });

  Widget buildHost(Widget child) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<ThemeCubit>.value(value: themeCubit),
        BlocProvider<LanguageCubit>.value(value: languageCubit),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme(),
        locale: const Locale("zh"),
        supportedLocales: const [Locale("zh"), Locale("ar"), Locale("en")],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: child,
      ),
    );
  }

  group("AyaIndexPage (Surah-only search & selection)", () {
    testWidgets(
      "renders only Surah index with LearningSearchBar and no tabs/notes/stars/bookmarks",
      (tester) async {
        int? jumpedPage;
        String? jumpedKey;

        await tester.pumpWidget(
          buildHost(
            AyaIndexPage(
              isEmbedded: true,
              onOpenLocation: (page, ayahKey) {
                jumpedPage = page;
                jumpedKey = ayahKey;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text("章目索引"), findsOneWidget);
        expect(find.byType(LearningSearchBar), findsOneWidget);
        expect(find.byType(TabBar), findsNothing);
        expect(find.text("笔记"), findsNothing);
        expect(find.text("已标星"), findsNothing);
        expect(find.text("书签"), findsNothing);
        expect(find.text("通读"), findsNothing);

        // Filter by surah number "36"
        await tester.enterText(find.byType(TextField), "36");
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pumpAndSettle();
        expect(find.text("雅辛"), findsOneWidget);

        // Filter by Chinese name "雅辛"
        await tester.enterText(find.byType(TextField), "雅辛");
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pumpAndSettle();
        final yaSinRow = find.descendant(
          of: find.byType(ListView),
          matching: find.text("雅辛"),
        );
        expect(yaSinRow, findsOneWidget);

        // Tap 雅辛 -> navigates to 36:1
        await tester.tap(yaSinRow);
        await tester.pumpAndSettle();
        expect(jumpedKey, equals("36:1"));
        expect(jumpedPage, isNotNull);
        expect(jumpedPage!, greaterThan(0));

        // Non-matching query shows empty state
        await tester.enterText(find.byType(TextField), "zzzzzz");
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pumpAndSettle();
        expect(find.text("未找到匹配的章节"), findsOneWidget);
      },
    );
  });

  group("AyahOptionsSheet (no notes/stars/bookmarks)", () {
    testWidgets(
      "keeps share, listen, library, and pronunciation while removing star/bookmark/note actions",
      (tester) async {
        await tester.pumpWidget(
          buildHost(
            Scaffold(
              body: AyahOptionsSheet(
                ayahKey: "1:1",
                ayahText: "بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ",
                onShareAsImage: () {},
                onListen: () {},
                onListenRange: () async {},
                onViewTafsir: () {},
                onWordsPronunciation: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byIcon(Icons.share_outlined), findsOneWidget);
        expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
        expect(find.byIcon(Icons.playlist_play_rounded), findsOneWidget);
        expect(find.byIcon(Icons.menu_book_outlined), findsOneWidget);
        expect(find.byIcon(Icons.record_voice_over_outlined), findsOneWidget);

        expect(find.byIcon(Icons.star_rounded), findsNothing);
        expect(find.byIcon(Icons.star_outline_rounded), findsNothing);
        expect(find.byIcon(Icons.bookmark_rounded), findsNothing);
        expect(find.byIcon(Icons.edit_outlined), findsNothing);
        expect(find.text("笔记"), findsNothing);
        expect(find.text("书签"), findsNothing);
        expect(find.text("添加书签"), findsNothing);
        expect(find.text("移除书签"), findsNothing);
      },
    );
  });
}
