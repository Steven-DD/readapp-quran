import "dart:io";

import "package:al_furkan/l10n/app_localizations.dart";
import "package:al_furkan/src/core/settings/settings_repository.dart";
import "package:al_furkan/src/core/storage/app_storage.dart";
import "package:al_furkan/src/core/unified_quran_settings/cubit/quran_settings_cubit.dart";
import "package:al_furkan/src/screen/settings/cubit/quran_script_view_cubit.dart";
import "package:al_furkan/src/screen/tafsir_view/tafsir_view.dart";
import "package:al_furkan/src/theme/controller/theme_cubit.dart";
import "package:al_furkan/src/theme/functions/theme_functions.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:flutter_localizations/flutter_localizations.dart";
import "package:flutter_test/flutter_test.dart";
import "package:hive_ce/hive.dart";
import "package:shared_preferences/shared_preferences.dart";

void main() {
  test("UiL10n maps details header key to 详情", () {
    expect(UiL10n.zh["التفاصيل"], equals("详情"));
  });

  group("TafsirView redesigned layout", () {
    late Directory tempDir;
    late ThemeCubit themeCubit;
    late QuranViewCubit quranViewCubit;
    late QuranSettingsCubit quranSettingsCubit;
    final originalZh = UiL10n.zhEnabled;

    setUp(() async {
      UiL10n.zhEnabled = true;
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await ThemeFunctions.initThemeFunction();

      tempDir = await Directory.systemTemp.createTemp("tafsir_view_test_");
      Hive.init(tempDir.path);
      final userBox = await Hive.openBox<dynamic>("user");
      final pinnedBox = await Hive.openBox<dynamic>("pinned");
      final notesBox = await Hive.openBox<dynamic>("notes");
      await Hive.openBox<dynamic>("quran_settings");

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
    });

    tearDown(() async {
      UiL10n.zhEnabled = originalZh;
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await themeCubit.close();
      await quranViewCubit.close();
      await quranSettingsCubit.close();
      await Hive.close();
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    testWidgets(
      "shows 详情 AppBar and 5 tabs without edit/reorder buttons",
      (tester) async {
        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<ThemeCubit>.value(value: themeCubit),
              BlocProvider<QuranViewCubit>.value(value: quranViewCubit),
              BlocProvider<QuranSettingsCubit>.value(value: quranSettingsCubit),
            ],
            child: const MaterialApp(
              locale: Locale("zh"),
              supportedLocales: [Locale("zh"), Locale("ar"), Locale("en")],
              localizationsDelegates: [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: TafsirView(ayahKey: "1:1", initialTab: 2),
            ),
          ),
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

        // Legacy cluttered buttons removed
        expect(find.text("编辑"), findsNothing);
        expect(find.text("排序"), findsNothing);
        expect(find.text("资源"), findsNothing);

        // TabController honors initialTab = 2
        final tabBar = tester.widget<TabBar>(find.byType(TabBar));
        expect(tabBar.controller?.index, equals(2));
      },
    );
  });
}
