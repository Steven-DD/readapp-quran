import "package:al_furkan/src/core/services/ayah_of_the_day_service.dart";
import "package:al_furkan/src/screen/settings/widgets/ayah_study_widget_design.dart";
import "package:al_furkan/src/screen/settings/widgets/next_prayer_widget_design.dart";
import "package:al_furkan/src/screen/settings/widgets/prayer_widget_design.dart";
import "package:al_furkan/src/screen/settings/widgets/premium_widget_design.dart";
import "package:al_furkan/src/screen/settings/widgets/widget_design_tokens.dart";
import "package:al_furkan/src/screen/settings/widgets/zekr_mini_widget_design.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";

Widget _host(Widget child, Size size) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: size.width,
          height: size.height,
          child: child,
        ),
      ),
    ),
  );
}

void main() {
  final originalZh = UiL10n.zhEnabled;

  setUp(() {
    UiL10n.zhEnabled = true;
  });

  tearDown(() {
    UiL10n.zhEnabled = originalZh;
  });

  group("WidgetDesignTokens & helpers", () {
    test("all 12 theme presets have unique ids and valid fallback", () {
      final themes = WidgetDesignTokens.availableThemes;
      expect(themes.length, equals(12));
      final ids = themes.map((t) => t.id).toSet();
      expect(ids.length, equals(12));
      expect(WidgetDesignTokens.themeById("missing_id").id, equals(themes.first.id));
      expect(WidgetDesignTokens.themeById("emerald_breeze").id, equals("emerald_breeze"));
      expect(WidgetDesignTokens.themeById("light_crystal").isDark, isFalse);
    });

    test("WidgetVisualStyle.fromId resolves known styles and defaults safely", () {
      expect(
        WidgetVisualStyle.fromId("ios_editorial"),
        equals(WidgetVisualStyle.iosEditorial),
      );
      expect(
        WidgetVisualStyle.fromId("material_you"),
        equals(WidgetVisualStyle.materialYou),
      );
      expect(
        WidgetVisualStyle.fromId("classic_mushaf"),
        equals(WidgetVisualStyle.classicMushaf),
      );
      expect(
        WidgetVisualStyle.fromId("unknown"),
        equals(WidgetVisualStyle.iosEditorial),
      );
    });

    test("formatWidgetRemainingTime formats zh durations accurately", () {
      expect(formatWidgetRemainingTime(null), equals(""));
      expect(formatWidgetRemainingTime(0), equals("即将入拜"));
      expect(formatWidgetRemainingTime(42), equals("还有 42 分钟"));
      expect(formatWidgetRemainingTime(85), equals("还有 1 小时 25 分"));
    });

    test("cleanStudyText strips tags, decodes entities, and normalizes spacing", () {
      expect(
        AyahOfTheDayService.cleanStudyText(
          "<p>你们&nbsp;究竟&quot;否认&quot;&amp;哪一件？</p>\n  <span>恩典</span>",
        ),
        equals('你们 究竟"否认"&哪一件？ 恩典'),
      );
      expect(AyahOfTheDayService.cleanStudyText(""), equals(""));
    });
  });

  group("All 5 home widget designs render cleanly across styles & themes", () {
    final mockTimes = {
      "晨礼": "04:30",
      "日出": "06:05",
      "晌礼": "12:00",
      "晡礼": "15:30",
      "昏礼": "18:15",
      "宵礼": "19:40",
    };

    for (final style in WidgetVisualStyle.values) {
      for (final themeId in const ["midnight_ocean", "desert_sand"]) {
        testWidgets(
          "renders all 5 widgets cleanly for ${style.id} / $themeId",
          (tester) async {
            tester.view.physicalSize = const Size(1200, 1200);
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            // 1. Daily Ayah
            await tester.pumpWidget(
              _host(
                PremiumWidgetDesign(
                  ayahText: "فَبِأَيِّ آلَاءِ رَبِّكُمَا تُكَذِّبَانِ",
                  surahName: "至仁主 - 第 13 节",
                  fontFamily: "",
                  themeId: themeId,
                  styleId: style.id,
                  hijriDate: "伊历 1448/7/19",
                ),
                PremiumWidgetDesign.canvasSize,
              ),
            );
            expect(tester.takeException(), isNull);
            expect(find.text("每日经文"), findsOneWidget);
            expect(find.text("至仁主 - 第 13 节"), findsOneWidget);

            // 2. Daily Ayah Study (translation / tafsir / both)
            for (final mode in const ["translation", "tafsir", "both"]) {
              await tester.pumpWidget(
                _host(
                  AyahStudyWidgetDesign(
                    ayahText: "فَبِأَيِّ آلَاءِ رَبِّكُمَا تُكَذِّبَانِ",
                    surahName: "至仁主 - 第 13 节",
                    translationText: "你们究竟否认你们的主的哪一件恩典呢？",
                    translationSource: "马坚译本",
                    tafsirText: "安拉反问人类与精灵：他赐予的种种恩典你们要否认哪一件？",
                    tafsirSource: "古兰经简明注解",
                    studyMode: mode,
                    themeId: themeId,
                    styleId: style.id,
                  ),
                  AyahStudyWidgetDesign.canvasSize,
                ),
              );
              expect(tester.takeException(), isNull, reason: "mode=$mode");
            }

            // 3. Prayer schedule (populated & empty)
            await tester.pumpWidget(
              _host(
                PrayerWidgetDesign(
                  themeId: themeId,
                  styleId: style.id,
                  prayerDisplayMode: "all",
                  prayerTimes: mockTimes,
                  nextPrayerName: "晡礼",
                  nextPrayerTime: "15:30",
                  nextPrayerKey: "asr",
                  remainingMinutes: 85,
                  hijriDate: "伊历 1448/7/19",
                  passedPrayerKeys: const {"fajr", "sunrise", "dhuhr"},
                ),
                PrayerWidgetDesign.canvasSize,
              ),
            );
            expect(tester.takeException(), isNull);
            expect(find.text("今日礼拜"), findsOneWidget);
            expect(find.text("15:30"), findsOneWidget);

            await tester.pumpWidget(
              _host(
                PrayerWidgetDesign(
                  themeId: themeId,
                  styleId: style.id,
                  prayerDisplayMode: "all",
                  prayerTimes: null,
                ),
                PrayerWidgetDesign.canvasSize,
              ),
            );
            expect(tester.takeException(), isNull);
            expect(find.text("请先在应用内设置礼拜定位"), findsOneWidget);

            // 4. Next Prayer square (populated & empty)
            await tester.pumpWidget(
              _host(
                NextPrayerWidgetDesign(
                  themeId: themeId,
                  styleId: style.id,
                  nextPrayerName: "晡礼",
                  nextPrayerTime: "15:30",
                  nextPrayerKey: "asr",
                  currentPrayerName: "晌礼",
                  currentPrayerTime: "12:00",
                  progress: 0.62,
                  remainingMinutes: 85,
                ),
                NextPrayerWidgetDesign.canvasSize,
              ),
            );
            expect(tester.takeException(), isNull);
            expect(find.text("下一拜"), findsOneWidget);
            expect(find.text("还有 1 小时 25 分"), findsOneWidget);

            await tester.pumpWidget(
              _host(
                NextPrayerWidgetDesign(
                  themeId: themeId,
                  styleId: style.id,
                ),
                NextPrayerWidgetDesign.canvasSize,
              ),
            );
            expect(tester.takeException(), isNull);
            expect(find.text("待设置定位"), findsOneWidget);

            // 5. Mini Zekr
            await tester.pumpWidget(
              _host(
                ZekrMiniWidgetDesign(
                  zekrText: "سُبْحَانَ اللَّهِ وَبِحَمْدِهِ",
                  reference: "每日赞词",
                  fontFamily: "",
                  themeId: themeId,
                  styleId: style.id,
                ),
                ZekrMiniWidgetDesign.canvasSize,
              ),
            );
            expect(tester.takeException(), isNull);
            expect(find.text("每日赞词"), findsOneWidget);
          },
        );
      }
    }
  });
}
