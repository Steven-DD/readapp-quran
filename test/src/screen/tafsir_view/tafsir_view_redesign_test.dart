import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:al_furkan/l10n/app_localizations.dart";
import "package:al_furkan/src/core/settings/settings_repository.dart";
import "package:al_furkan/src/core/storage/app_storage.dart";
import "package:al_furkan/src/core/unified_quran_settings/cubit/quran_settings_cubit.dart";
import "package:al_furkan/src/resources/quran_resources/meaning_of_surah.dart";
import "package:al_furkan/src/resources/quran_resources/models/mutashabihat_book_model.dart";
import "package:al_furkan/src/resources/quran_resources/quran_ayah_count.dart";
import "package:al_furkan/src/resources/translation/language_cubit.dart";
import "package:al_furkan/src/resources/translation/languages.dart";
import "package:al_furkan/src/screen/settings/cubit/quran_script_view_cubit.dart";
import "package:al_furkan/src/screen/tafsir_view/tafsir_view.dart";
import "package:al_furkan/src/theme/controller/theme_cubit.dart";
import "package:al_furkan/src/theme/functions/theme_functions.dart";
import "package:al_furkan/src/utils/encode_decode.dart";
import "package:al_furkan/src/utils/quran_resources/quran_mutashabihat_function.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:flutter_localizations/flutter_localizations.dart";
import "package:flutter_test/flutter_test.dart";
import "package:hive_ce/hive.dart";
import "package:qcf_quran/qcf_quran.dart" as qcf;
import "package:shared_preferences/shared_preferences.dart";

void main() {
  test("UiL10n maps details header key to 详情", () {
    expect(UiL10n.zh["التفاصيل"], equals("详情"));
  });

  test("bundled tafsir_zh_abridged.json.txt has zero stray HTML or special symbols",
      () {
    final file = File("assets/wahy/preinstalled/tafsir_zh_abridged.json.txt");
    expect(file.existsSync(), isTrue);

    final decoded = jsonDecode(
      decodeBZip2String(file.readAsStringSync().trim()),
    ) as Map<String, dynamic>;
    expect(decoded.length, 6236);

    const forbidden = [
      "<",
      ">",
      "{",
      "}",
      "｛",
      "｝",
      "【",
      "】",
      "•",
      "－",
      "-",
      ".....",
      "天堂",
      "地狱",
      "魔鬼",
    ];
    for (final entry in decoded.entries) {
      final key = entry.key;
      final value = entry.value;
      final fields = value is Map
          ? value.entries.map((e) => (e.key.toString(), e.value.toString()))
          : [("val", value.toString())];
      for (final (fname, text) in fields) {
        for (final bad in forbidden) {
          expect(
            text.contains(bad),
            isFalse,
            reason: "Tafsir $key.$fname still contains '$bad': $text",
          );
        }
      }
    }

    expect((decoded["30:1"] as Map)["t"], contains("“艾列弗，俩目，米目。”"));
    expect((decoded["2:1"] as Map)["t"], contains("……"));
    expect((decoded["2:200"] as Map)["t"], contains("\n如："));
    expect((decoded["37:31"] as Map)["t"], contains("（《萨德章》第 85 节）"));
    expect((decoded["43:57"] as Map)["t"], contains("“你们和你们舍真主而崇拜的"));
  });

  test("TafsirView.sanitizeAyahText strips all stray marks across all 6236 ayahs",
      () {
    expect(
      TafsirView.sanitizeAyahText("۞ إِنَّ ٱللَّهَ\u00A0لَا"),
      equals("إِنَّ ٱللَّهَ لَا"),
    );
    expect(
      TafsirView.sanitizeAyahText(r"وَقِفُوهُمۡۖ إِنَّهُم مَّسۡـُٔولُونَ\n"),
      equals("وَقِفُوهُمۡۖ إِنَّهُم مَّسۡـُٔولُونَ"),
    );
    expect(
      TafsirView.sanitizeAyahText("ٱلْعَظِيمِ ۩\u200f ٢٦"),
      equals("ٱلْعَظِيمِ ۩"),
    );

    final badChar = RegExp(r"[\r\n\\\u00A0\u06DE\u200B-\u200F\uFEFF<>]");
    for (int s = 1; s <= 114; s++) {
      final count = quranAyahCount[s - 1];
      for (int a = 1; a <= count; a++) {
        final raw = qcf.getVerse(s, a, verseEndSymbol: false);
        final cleaned = TafsirView.sanitizeAyahText(raw);
        expect(cleaned, isNotEmpty, reason: "Empty after sanitize for $s:$a");
        expect(
          badChar.hasMatch(cleaned),
          isFalse,
          reason: "Unexpected char left in $s:$a: $cleaned",
        );
      }
    }
  });

  group("TafsirView redesigned layout", () {
    late Directory tempDir;
    late ThemeCubit themeCubit;
    late QuranViewCubit quranViewCubit;
    late QuranSettingsCubit quranSettingsCubit;
    late LanguageCubit languageCubit;
    final originalZh = UiL10n.zhEnabled;

    setUp(() async {
      UiL10n.zhEnabled = true;
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await ThemeFunctions.initThemeFunction();

      tempDir = await Directory.systemTemp.createTemp("tafsir_view_test_");
      Hive.init(tempDir.path);
      final userBox = await Hive.openBox<dynamic>("user", bytes: Uint8List(0));
      final pinnedBox =
          await Hive.openBox<dynamic>("pinned", bytes: Uint8List(0));
      final notesBox =
          await Hive.openBox<dynamic>("notes", bytes: Uint8List(0));
      await Hive.openBox<dynamic>("quran_settings", bytes: Uint8List(0));

      final settingsRepo = LocalSettingsRepository(
        AppStorage(
          preferences: prefs,
          userBox: userBox,
          pinnedBox: pinnedBox,
          notesBox: notesBox,
        ),
      );
      themeCubit = ThemeCubit();
      quranViewCubit = QuranViewCubit(settingsRepo);
      quranSettingsCubit = QuranSettingsCubit();
      languageCubit = LanguageCubit(defaultAppLocalization);
    });

    tearDown(() async {
      UiL10n.zhEnabled = originalZh;
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await themeCubit.close();
      await quranViewCubit.close();
      await quranSettingsCubit.close();
      await languageCubit.close();
      await Hive.close();
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    Widget buildHost(Widget child) {
      return MultiBlocProvider(
        providers: [
          BlocProvider<ThemeCubit>.value(value: themeCubit),
          BlocProvider<QuranViewCubit>.value(value: quranViewCubit),
          BlocProvider<QuranSettingsCubit>.value(value: quranSettingsCubit),
          BlocProvider<LanguageCubit>.value(value: languageCubit),
        ],
        child: MaterialApp(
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

    testWidgets(
      "shows 详情 AppBar and 5 tabs without edit/reorder buttons",
      (tester) async {
        await tester.pumpWidget(
          buildHost(const TafsirView(ayahKey: "1:1", initialTab: 2)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(tester.takeException(), isNull);
        expect(find.text("详情"), findsOneWidget);
        expect(find.text("经注"), findsOneWidget);
        expect(find.text("语法解析"), findsOneWidget);
        expect(find.text("词法形态"), findsOneWidget);
        expect(find.text("诵读读法"), findsOneWidget);
        expect(find.text("相似经文"), findsOneWidget);

        expect(find.text("编辑"), findsNothing);
        expect(find.text("排序"), findsNothing);
        expect(find.text("资源"), findsNothing);

        final tabBar = tester.widget<TabBar>(find.byType(TabBar));
        expect(tabBar.controller?.index, equals(2));
      },
    );

    testWidgets(
      "renders clean sanitized Arabic ayah with KFGQPC font for 2:26 and 37:24",
      (tester) async {
        await tester.pumpWidget(
          buildHost(const TafsirView(ayahKey: "2:26", initialTab: 0)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(tester.takeException(), isNull);
        final expected226 = TafsirView.sanitizeAyahText(
          qcf.getVerse(2, 26, verseEndSymbol: false),
        );
        final ayah226 = tester.widget<Text>(find.text(expected226));
        expect(ayah226.style?.fontFamily, equals("KFGQPC-Uthmanic-HAFS-Regular"));
        expect(expected226.contains("\u06DE"), isFalse);
        expect(expected226.contains("\u00A0"), isFalse);

        await tester.pumpWidget(
          buildHost(const TafsirView(ayahKey: "37:24", initialTab: 0)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(tester.takeException(), isNull);
        final expected3724 = TafsirView.sanitizeAyahText(
          qcf.getVerse(37, 24, verseEndSymbol: false),
        );
        final ayah3724 = tester.widget<Text>(find.text(expected3724));
        expect(
          ayah3724.style?.fontFamily,
          equals("KFGQPC-Uthmanic-HAFS-Regular"),
        );
        expect(expected3724.contains(r"\n"), isFalse);
      },
    );

    testWidgets(
      "shows download button only when mutashabihat resource is not downloaded",
      (tester) async {
        // Not downloaded yet -> download button visible
        await tester.pumpWidget(
          buildHost(const TafsirView(ayahKey: "1:1", initialTab: 4)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(tester.takeException(), isNull);
        expect(find.byIcon(Icons.download_rounded), findsOneWidget);

        // Simulate resource downloaded, but ayah 1:1 has no similar entry
        final book = MutashabihatBookModel(
          language: "Arabic",
          name: "尊贵古兰经相似经文",
          description: "",
          totalEntries: 3185,
          score: 100,
          fullPath:
              "quranic_universal_library/mutashabihat/similar_ayah.json.txt",
        );
        final boxName = QuranMutashabihatFunction.getMutashabihatBoxName(
          mutashabihatBook: book,
        );
        await tester.runAsync(() async {
          await Hive.openLazyBox<dynamic>(boxName);
          await Hive.box<dynamic>("user").put(
            QuranMutashabihatFunction.downloadedMutashabihatBooksKey,
            [book.toMap()],
          );
          await Hive.box<dynamic>("user").put(
            QuranMutashabihatFunction.selectedMutashabihatListKey,
            [book.toMap()],
          );
        });

        await tester.pumpWidget(
          buildHost(const TafsirView(ayahKey: "1:1", initialTab: 4, key: ValueKey("dl"))),
        );
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(tester.takeException(), isNull);
        expect(find.byIcon(Icons.download_rounded), findsNothing);
      },
    );

    testWidgets(
      "filters similar ayahs between 全部相似 and 精选易混 with persistence and empty-strict fallback",
      (tester) async {
        tester.view.physicalSize = const Size(420, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final prevLoc = surahNameLocalization;
        surahNameLocalization = jsonDecode(
          File("assets/meta_data/surah_name_localization.json")
              .readAsStringSync(),
        ) as Map<String, dynamic>;
        addTearDown(() => surahNameLocalization = prevLoc);

        final fixtures = <String, List<Map<String, dynamic>>>{
          "2:2": [
            {
              "surah": "سورة البَقَرَة · 2:2",
              "muts": [
                {"ayah_key": "8:2", "strict": true},
                {"ayah_key": "27:2", "strict": true},
                {"ayah_key": "31:3", "strict": true},
                {"ayah_key": "32:2"},
                {"ayah_key": "10:37"},
              ],
            },
          ],
          "2:10": [
            {
              "surah": "سورة البَقَرَة · 2:10",
              "muts": [
                {"ayah_key": "8:3"},
                {"ayah_key": "22:35"},
              ],
            },
          ],
        };

        Future<({List<Map<String, dynamic>>? entries, bool hasStrictMeta})>
            loader(String ayahKey) async {
          return (entries: fixtures[ayahKey], hasStrictMeta: true);
        }

        await tester.pumpWidget(
          buildHost(
            TafsirView(
              ayahKey: "2:2",
              initialTab: 4,
              mutashabihatLoader: loader,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(tester.takeException(), isNull);
        expect(find.text("全部相似 (5)"), findsOneWidget);
        expect(find.text("精选易混 (3)"), findsOneWidget);
        expect(find.text("易混"), findsNWidgets(3));
        expect(find.text("优努斯章 · 第 37 节"), findsOneWidget);

        // Toggle to 精选易混 (3)
        await tester.tap(find.text("精选易混 (3)"));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text("优努斯章 · 第 37 节"), findsNothing);
        expect(find.text("战利品章 · 第 2 节"), findsOneWidget);
        expect(
          Hive.box<dynamic>("user").get("mutashabihat_filter_strict_only"),
          isTrue,
        );

        // Ayah with 0 strict matches shows fallback + one-tap switch back
        await tester.pumpWidget(
          buildHost(
            TafsirView(
              ayahKey: "2:10",
              initialTab: 4,
              key: const ValueKey("zero_strict"),
              mutashabihatLoader: loader,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.text("精选易混 (0)"), findsOneWidget);
        expect(find.text("查看全部相似"), findsOneWidget);
        await tester.tap(find.text("查看全部相似"));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text("朝觐章 · 第 35 节"), findsOneWidget);
        expect(
          Hive.box<dynamic>("user").get("mutashabihat_filter_strict_only"),
          isFalse,
        );
      },
    );
  });

  test(
    "QuranMutashabihatFunction reads schema v2 strict entries from real Hive LazyBox",
    () async {
      final tempDir =
          await Directory.systemTemp.createTemp("mutashabihat_lazybox_test_");
      try {
        Hive.init(tempDir.path);
        final book = MutashabihatBookModel(
          language: "Arabic",
          name: "尊贵古兰经相似经文",
          description: "",
          totalEntries: 3185,
          score: 100,
          fullPath:
              "quranic_universal_library/mutashabihat/similar_ayah.json.txt",
        );
        final boxName = QuranMutashabihatFunction.getMutashabihatBoxName(
          mutashabihatBook: book,
        );
        final box = await Hive.openLazyBox<dynamic>(boxName);
        await box.put("meta_data", {
          ...book.toMap(),
          "schema_version": QuranMutashabihatFunction.similarAyahSchemaVersion,
        });
        await box.put("2:2", [
          {
            "surah": "سورة البَقَرَة · 2:2",
            "muts": [
              {"ayah_key": "8:2", "strict": true},
              {"ayah_key": "27:2", "strict": true},
              {"ayah_key": "31:3", "strict": true},
              {"ayah_key": "32:2"},
              {"ayah_key": "10:37"},
            ],
          },
        ]);
        await box.flush();

        final hasStrictMeta =
            await QuranMutashabihatFunction.ensureSimilarAyahStrictSchema(book);
        expect(hasStrictMeta, isTrue);

        final rawEntries =
            await QuranMutashabihatFunction.getMutashabihatForAyah(book, "2:2");
        expect(rawEntries, isNotNull);
        expect(rawEntries, isNotEmpty);

        final items = TafsirView.extractRelatedMutashabihatItems(
          rawEntries!,
          currentAyahKey: "2:2",
        );
        expect(items.length, equals(5));
        expect(items.where((e) => e.isStrict).length, equals(3));
        expect(
          items.where((e) => e.isStrict).map((e) => e.ayahKey).toList(),
          equals(["8:2", "27:2", "31:3"]),
        );
        expect(
          items.where((e) => !e.isStrict).map((e) => e.ayahKey).toList(),
          equals(["32:2", "10:37"]),
        );
      } finally {
        await Hive.close();
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      }
    },
  );

  test("formatAyahRef and extractRelatedMutashabihatKeys format Chinese chapter refs cleanly",
      () {
    final prevLoc = surahNameLocalization;
    final prevZh = UiL10n.zhEnabled;
    UiL10n.zhEnabled = true;
    surahNameLocalization = jsonDecode(
      File("assets/meta_data/surah_name_localization.json").readAsStringSync(),
    ) as Map<String, dynamic>;

    try {
      expect(TafsirView.formatAyahRef("36:19"), equals("雅辛章 · 第 19 节"));
      expect(TafsirView.formatAyahRef("28:19"), equals("故事章 · 第 19 节"));
      expect(TafsirView.formatAyahRef("7:81"), equals("高处章 · 第 81 节"));

      final items = TafsirView.extractRelatedMutashabihatItems(
        [
          {
            "surah": "سورة يسٓ · 36:19",
            "muts": [
              {"ayah_key": "36:19", "strict": true},
              {"ayah_key": "28:19"},
              {"ayah_key": "7:81"},
              {"ayah_key": "28:19", "strict": true},
              {"ayah_key": "999:1"},
            ],
          },
        ],
        currentAyahKey: "36:19",
      );
      expect(items.map((e) => e.ayahKey).toList(), equals(["28:19", "7:81"]));
      expect(items[0].isStrict, isTrue);
      expect(items[1].isStrict, isFalse);
    } finally {
      surahNameLocalization = prevLoc;
      UiL10n.zhEnabled = prevZh;
    }
  });
}
