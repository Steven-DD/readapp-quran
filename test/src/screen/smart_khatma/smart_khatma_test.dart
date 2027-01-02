import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:al_furkan/l10n/app_localizations.dart";
import "package:al_furkan/src/resources/quran_resources/meaning_of_surah.dart";
import "package:al_furkan/src/resources/translation/language_cubit.dart";
import "package:al_furkan/src/resources/translation/languages.dart";
import "package:al_furkan/src/screen/smart_khatma/khatma_plan_calculator.dart";
import "package:al_furkan/src/screen/smart_khatma/smart_khatma_page.dart";
import "package:al_furkan/src/theme/app_theme.dart";
import "package:al_furkan/src/theme/controller/theme_cubit.dart";
import "package:al_furkan/src/theme/functions/theme_functions.dart";
import "package:al_furkan/src/utils/basic_functions.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:flutter_localizations/flutter_localizations.dart";
import "package:flutter_test/flutter_test.dart";
import "package:hive_ce_flutter/hive_flutter.dart";
import "package:shared_preferences/shared_preferences.dart";

void main() {
  group("KhatmaPlanCalculator", () {
    test("juz mode 30d aligns cleanly to canonical 30 juz boundaries", () {
      final day1 = KhatmaPlanCalculator.taskForDay(
        dayIndex: 0,
        totalDays: 30,
        mode: KhatmaDivisionMode.juz,
      );
      expect(day1.startAyahKey, equals("1:1"));
      expect(day1.endAyahKey, equals("2:141"));
      expect(
        KhatmaPlanCalculator.formatScopeBadge(day1, zh: true),
        equals("第 1 卷"),
      );

      final day2 = KhatmaPlanCalculator.taskForDay(
        dayIndex: 1,
        totalDays: 30,
        mode: KhatmaDivisionMode.juz,
      );
      expect(day2.startAyahKey, equals("2:142"));
      expect(day2.endAyahKey, equals("2:252"));
      expect(
        KhatmaPlanCalculator.formatScopeBadge(day2, zh: true),
        equals("第 2 卷"),
      );

      final day30 = KhatmaPlanCalculator.taskForDay(
        dayIndex: 29,
        totalDays: 30,
        mode: KhatmaDivisionMode.juz,
      );
      expect(day30.endAyahKey, equals("114:6"));
      expect(
        KhatmaPlanCalculator.formatScopeBadge(day30, zh: true),
        equals("第 30 卷"),
      );

      // All 30 days contiguous with zero gaps or overlaps
      for (int i = 0; i < 29; i++) {
        final cur = KhatmaPlanCalculator.taskForDay(
          dayIndex: i,
          totalDays: 30,
          mode: KhatmaDivisionMode.juz,
        );
        final next = KhatmaPlanCalculator.taskForDay(
          dayIndex: i + 1,
          totalDays: 30,
          mode: KhatmaDivisionMode.juz,
        );
        final curEndAbs = convertKeyToAyahNumber(cur.endAyahKey)!;
        final nextStartAbs = convertKeyToAyahNumber(next.startAyahKey)!;
        expect(nextStartAbs, equals(curEndAbs + 1));
      }
    });

    test("juz mode 60d aligns to exact half-juz (hizb) boundaries", () {
      final day1 = KhatmaPlanCalculator.taskForDay(
        dayIndex: 0,
        totalDays: 60,
        mode: KhatmaDivisionMode.juz,
      );
      final day2 = KhatmaPlanCalculator.taskForDay(
        dayIndex: 1,
        totalDays: 60,
        mode: KhatmaDivisionMode.juz,
      );
      final day60 = KhatmaPlanCalculator.taskForDay(
        dayIndex: 59,
        totalDays: 60,
        mode: KhatmaDivisionMode.juz,
      );

      expect(day1.startAyahKey, equals("1:1"));
      expect(day1.endAyahKey, equals("2:74"));
      expect(
        KhatmaPlanCalculator.formatScopeBadge(day1, zh: true),
        equals("第 1 卷上半卷"),
      );
      expect(day2.startAyahKey, equals("2:75"));
      expect(
        KhatmaPlanCalculator.formatScopeBadge(day2, zh: true),
        equals("第 1 卷下半卷"),
      );
      expect(day60.endAyahKey, equals("114:6"));
    });

    test("pages mode 30d differs from juz mode and covers 1..604 without overflow",
        () {
      final juzDay1 = KhatmaPlanCalculator.taskForDay(
        dayIndex: 0,
        totalDays: 30,
        mode: KhatmaDivisionMode.juz,
      );
      final pageDay1 = KhatmaPlanCalculator.taskForDay(
        dayIndex: 0,
        totalDays: 30,
        mode: KhatmaDivisionMode.pages,
      );
      final pageDay30 = KhatmaPlanCalculator.taskForDay(
        dayIndex: 29,
        totalDays: 30,
        mode: KhatmaDivisionMode.pages,
      );

      expect(pageDay1.startPage, equals(1));
      expect(pageDay1.endPage, equals(20));
      expect(pageDay1.endAyahKey, isNot(equals(juzDay1.endAyahKey)));
      expect(pageDay30.startPage, equals(584));
      expect(pageDay30.endPage, equals(604));

      for (final totalDays in [7, 30, 45]) {
        int expectedStart = 1;
        for (int i = 0; i < totalDays; i++) {
          final task = KhatmaPlanCalculator.taskForDay(
            dayIndex: i,
            totalDays: totalDays,
            mode: KhatmaDivisionMode.pages,
          );
          expect(task.startPage, equals(expectedStart));
          expect(task.endPage, greaterThanOrEqualTo(task.startPage));
          expectedStart = task.endPage + 1;
        }
        expect(expectedStart, equals(605));
      }
    });
  });

  group("SmartKhatmaPage widget flow", () {
    final originalZh = UiL10n.zhEnabled;
    late Map<String, dynamic> prevNames;
    late ThemeCubit themeCubit;
    late LanguageCubit languageCubit;

    setUp(() async {
      UiL10n.zhEnabled = true;
      SharedPreferences.setMockInitialValues({});
      await ThemeFunctions.initThemeFunction();
      prevNames = surahNameLocalization;
      surahNameLocalization = jsonDecode(
        File("assets/meta_data/surah_name_localization.json").readAsStringSync(),
      ) as Map<String, dynamic>;
      await Hive.openBox<dynamic>("user", bytes: Uint8List(0));
      themeCubit = ThemeCubit();
      languageCubit = LanguageCubit(defaultAppLocalization);
    });

    tearDown(() async {
      UiL10n.zhEnabled = originalZh;
      surahNameLocalization = prevNames;
      await themeCubit.close();
      await languageCubit.close();
      await Hive.close();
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

    testWidgets(
      "renders natural Chinese copy, supports distinct modes, check-in, undo, and schedule",
      (tester) async {
        tester.view.physicalSize = const Size(420, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(buildHost(const SmartKhatmaPage()));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text("制定古兰经通读计划"), findsOneWidget);
        expect(find.text("新建通读计划"), findsOneWidget);
        expect(find.textContaining("按意义划分"), findsNothing);
        expect(find.textContaining("通读开始自"), findsNothing);
        expect(find.textContaining("本功课已完成"), findsNothing);

        // Open setup
        await tester.tap(find.text("新建通读计划"));
        await tester.pumpAndSettle();

        expect(find.text("按卷划分"), findsOneWidget);
        expect(find.text("按页均分"), findsOneWidget);
        expect(find.text("每日 1 卷 · 莱麦丹月常用"), findsOneWidget);

        // Switching to 按页均分 updates quota previews genuinely
        await tester.tap(find.text("按页均分"));
        await tester.pumpAndSettle();
        expect(find.text("每日约 20 页 · 604 页均分"), findsOneWidget);

        // Switch back to 按卷划分 and start 30-day plan
        await tester.tap(find.text("按卷划分"));
        await tester.pumpAndSettle();
        await tester.tap(find.text("开启通读计划"));
        await tester.pumpAndSettle();

        expect(find.text("第 1 天"), findsOneWidget);
        expect(find.text("第 1 卷"), findsOneWidget);
        expect(find.text("开端章 · 第 1 节"), findsOneWidget);
        expect(find.text("黄牛章 · 第 141 节"), findsOneWidget);

        // Mark today done -> advances to Day 2 / 第 2 卷
        await tester.tap(find.text("标记今日已完成"));
        await tester.pumpAndSettle();
        expect(find.text("第 2 天"), findsOneWidget);
        expect(find.text("第 2 卷"), findsOneWidget);
        expect(find.text("撤销上次打卡"), findsOneWidget);

        // Undo returns to Day 1
        await tester.tap(find.text("撤销上次打卡"));
        await tester.pumpAndSettle();
        expect(find.text("第 1 天"), findsOneWidget);
        expect(find.text("第 1 卷"), findsOneWidget);

        // Open full schedule
        await tester.tap(find.text("查看完整进度表"));
        await tester.pumpAndSettle();
        expect(find.text("完整进度表"), findsOneWidget);
        expect(find.text("今日"), findsOneWidget);
      },
    );
  });
}
