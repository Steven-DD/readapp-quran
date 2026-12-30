import "dart:io";

import "package:al_furkan/src/screen/azkar/azkar_detail_screen.dart";
import "package:al_furkan/src/screen/azkar/azkar_list_screen.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:hive_ce/hive.dart";

void main() {
  late Directory tempDir;
  final originalZh = UiL10n.zhEnabled;

  final sampleAzkar = <Map<String, dynamic>>[
    {
      "category": "أذكار الصباح",
      "count": "3",
      "description": "مثال تجريبي",
      "description_zh": "早晚念诵此赞词，功德殊胜。",
      "reference": "رواه مسلم",
      "reference_zh": "《穆斯林圣训实录》",
      "translation_zh": "赞主清净，并感赞他。",
      "zekr": "سُبْحَانَ اللَّهِ وَبِحَمْدِهِ",
    },
    {
      "category": "أذكار الصباح",
      "count": "1",
      "description": "",
      "description_zh": "",
      "reference": "",
      "reference_zh": "",
      "translation_zh": "真主至大。",
      "zekr": "اللَّهُ أَكْبَرُ",
    },
  ];

  setUp(() async {
    UiL10n.zhEnabled = true;
    tempDir = await Directory.systemTemp.createTemp("azkar_detail_test_");
    Hive.init(tempDir.path);
    await Hive.openBox<dynamic>("user");
  });

  tearDown(() async {
    UiL10n.zhEnabled = originalZh;
    await Hive.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  Widget buildHost({required Brightness brightness, double textScale = 1.0}) {
    return MaterialApp(
      theme: ThemeData(brightness: brightness),
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(390, 844),
          textScaler: TextScaler.linear(textScale),
        ),
        child: AzkarDetailScreen(
          categoryName: "أذكار الصباح",
          azkarList: sampleAzkar,
          primary: const Color(0xFF2D7A5F),
        ),
      ),
    );
  }

  testWidgets("counts down, resets, completes, and advances cleanly",
      (tester) async {
    await tester.pumpWidget(buildHost(brightness: Brightness.dark));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text("念诵 3 遍"), findsOneWidget);
    expect(find.text("点击计数 · 剩余 3 / 3"), findsOneWidget);

    // Tap counter pill once -> 2 / 3
    await tester.tap(find.text("点击计数 · 剩余 3 / 3"));
    await tester.pumpAndSettle();
    expect(find.text("点击计数 · 剩余 2 / 3"), findsOneWidget);

    // Tap reset -> back to 3 / 3
    await tester.tap(find.byIcon(Icons.refresh_rounded));
    await tester.pumpAndSettle();
    expect(find.text("点击计数 · 剩余 3 / 3"), findsOneWidget);

    // Tap 3 times -> done + auto-advance to second zekr
    await tester.tap(find.text("点击计数 · 剩余 3 / 3"));
    await tester.pump();
    await tester.tap(find.text("点击计数 · 剩余 2 / 3"));
    await tester.pump();
    await tester.tap(find.text("点击计数 · 剩余 1 / 3"));
    await tester.pump();
    expect(find.text("已完成"), findsWidgets);

    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    // Arrived at second zekr (count = 1)
    expect(find.text("念诵 1 遍"), findsOneWidget);
    expect(find.text("点击完成（1 遍）"), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets("renders cleanly in light mode at font_scale = 2.0",
      (tester) async {
    await tester.pumpWidget(
      buildHost(brightness: Brightness.light, textScale: 2.0),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text("念诵 3 遍"), findsOneWidget);
    expect(find.text("点击计数 · 剩余 3 / 3"), findsOneWidget);
    expect(find.text("赞主清净，并感赞他。"), findsOneWidget);
    expect(find.text("说明"), findsOneWidget);
    expect(find.text("早晚念诵此赞词，功德殊胜。"), findsOneWidget);
    expect(find.text("出处：《穆斯林圣训实录》"), findsOneWidget);
  });

  testWidgets("toggles and persists Chinese translation visibility",
      (tester) async {
    await tester.pumpWidget(buildHost(brightness: Brightness.dark));
    await tester.pumpAndSettle();

    expect(find.text("赞主清净，并感赞他。"), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.byIcon(Icons.translate_rounded));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();

    expect(find.text("赞主清净，并感赞他。"), findsNothing);
    expect(
      Hive.box<dynamic>("user").get("azkar_show_translation"),
      isFalse,
    );

    await tester.runAsync(() async {
      await tester.tap(find.byIcon(Icons.translate_rounded));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();

    expect(find.text("赞主清净，并感赞他。"), findsOneWidget);
    expect(
      Hive.box<dynamic>("user").get("azkar_show_translation"),
      isTrue,
    );
  });

  testWidgets("keeps Arabic mode intact when zhEnabled is false",
      (tester) async {
    UiL10n.zhEnabled = false;
    await tester.pumpWidget(buildHost(brightness: Brightness.light));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text("赞主清净，并感赞他。"), findsNothing);
    expect(find.text("功德与说明"), findsNothing);
    expect(find.text("مثال تجريبي"), findsOneWidget);
    expect(find.text("رواه مسلم"), findsOneWidget);
  });

  testWidgets("shows audio button when audio path present and configures font fallback",
      (tester) async {
    final audioAzkar = <Map<String, dynamic>>[
      {
        "category": "أذكار الصباح",
        "count": "1",
        "description": "",
        "description_zh": "",
        "reference": "",
        "reference_zh": "",
        "translation_zh": "除真主外绝无应受崇拜的。",
        "zekr": "﴿ٱللَّهُ لَآ إِلَـٰهَ إِلَّا هُوَ﴾.",
        "audio": "azkar/audio/75.mp3",
      },
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.light),
        home: MediaQuery(
          data: const MediaQueryData(size: Size(390, 844)),
          child: AzkarDetailScreen(
            categoryName: "أذكار الصباح",
            azkarList: audioAzkar,
            primary: const Color(0xFF2D7A5F),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.volume_up_rounded), findsOneWidget);

    final arabicTextFinder = find.text("﴿ٱللَّهُ لَآ إِلَـٰهَ إِلَّا هُوَ﴾.");
    expect(arabicTextFinder, findsOneWidget);
    final defaultStyle = DefaultTextStyle.of(tester.element(arabicTextFinder)).style;
    expect(defaultStyle.fontFamily, "KFGQPC-Uthmanic-HAFS-Regular");
    expect(defaultStyle.fontFamilyFallback, contains("AlQuranNeov5x1"));
  });

  testWidgets(
      "AzkarListScreen filters entries and opens single-item AzkarDetailScreen",
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.light),
        home: MediaQuery(
          data: const MediaQueryData(size: Size(390, 844)),
          child: AzkarListScreen(
            categoryName: "أذكار الصباح",
            azkarList: sampleAzkar,
            primary: const Color(0xFF2D7A5F),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text("晨间赞词"), findsOneWidget);
    expect(find.text("赞主清净，并感赞他。"), findsOneWidget);
    expect(find.text("真主至大。"), findsOneWidget);

    // Search narrows down to matching item
    await tester.enterText(find.byType(TextField), "真主至大");
    await tester.pumpAndSettle();
    expect(find.text("赞主清净，并感赞他。"), findsNothing);
    expect(find.text("真主至大。"), findsOneWidget);

    // Clear search and tap 2nd item -> opens pure single-item detail screen
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text("真主至大。"));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(AzkarDetailScreen), findsOneWidget);
    expect(find.byType(PageView), findsNothing);
    expect(find.byIcon(Icons.arrow_forward_rounded), findsNothing);
    expect(find.textContaining("第 1 / 1"), findsNothing);
    expect(find.text("真主至大。"), findsOneWidget);

    // Completing the single item stays on the same screen in 已完成 state
    await tester.tap(find.text("点击完成（1 遍）"));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(find.byType(AzkarDetailScreen), findsOneWidget);
    expect(find.text("已完成"), findsWidgets);
  });
}
