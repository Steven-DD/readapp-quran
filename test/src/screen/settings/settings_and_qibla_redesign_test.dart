import "dart:typed_data";

import "package:al_furkan/l10n/app_localizations.dart";
import "package:al_furkan/src/core/hifz/hifz_cubit.dart";
import "package:al_furkan/src/core/night_mode/night_reading_cubit.dart";
import "package:al_furkan/src/core/storage/app_boxes.dart";
import "package:al_furkan/src/core/unified_quran_settings/cubit/quran_settings_cubit.dart";
import "package:al_furkan/src/resources/translation/language_cubit.dart";
import "package:al_furkan/src/resources/translation/languages.dart";
import "package:al_furkan/src/screen/location_handler/cubit/location_data_qibla_data_cubit.dart";
import "package:al_furkan/src/screen/location_handler/model/lat_lon.dart";
import "package:al_furkan/src/screen/location_handler/model/location_data_qibla_data_state.dart";
import "package:al_furkan/src/screen/qibla/qibla_direction.dart";
import "package:al_furkan/src/screen/qibla/qibla_guidance.dart";
import "package:al_furkan/src/screen/settings/settings_page.dart";
import "package:al_furkan/src/theme/app_theme.dart";
import "package:al_furkan/src/theme/controller/theme_cubit.dart";
import "package:al_furkan/src/theme/functions/theme_functions.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:flutter_compass_v2/flutter_compass_v2.dart";
import "package:flutter_localizations/flutter_localizations.dart";
import "package:flutter_test/flutter_test.dart";
import "package:hive_ce_flutter/hive_flutter.dart";
import "package:shared_preferences/shared_preferences.dart";

void main() {
  final originalZh = UiL10n.zhEnabled;
  late ThemeCubit themeCubit;
  late LanguageCubit languageCubit;
  late QuranSettingsCubit quranSettingsCubit;
  late HifzCubit hifzCubit;
  late NightReadingCubit nightReadingCubit;
  late LocationQiblaPrayerDataCubit locationCubit;

  setUp(() async {
    UiL10n.zhEnabled = true;
    SharedPreferences.setMockInitialValues({});
    await ThemeFunctions.initThemeFunction();
    await Hive.openBox<dynamic>("user", bytes: Uint8List(0));
    await Hive.openBox<dynamic>("quran_settings", bytes: Uint8List(0));
    await Hive.openBox<dynamic>(AppBoxes.readingStats, bytes: Uint8List(0));

    themeCubit = ThemeCubit();
    languageCubit = LanguageCubit(defaultAppLocalization);
    quranSettingsCubit = QuranSettingsCubit();
    hifzCubit = HifzCubit();
    nightReadingCubit = NightReadingCubit();
    final xian = LatLon(latitude: 34.3416, longitude: 108.9398);
    locationCubit = LocationQiblaPrayerDataCubit(
      initState: LocationQiblaPrayerDataState(
        latLon: xian,
        kaabaAngle: calculateQiblaAngle(xian.latitude, xian.longitude),
      ),
    );
  });

  tearDown(() async {
    UiL10n.zhEnabled = originalZh;
    await themeCubit.close();
    await languageCubit.close();
    await quranSettingsCubit.close();
    await hifzCubit.close();
    await nightReadingCubit.close();
    await locationCubit.close();
    await Hive.close();
  });

  Widget buildHost(Widget child) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<ThemeCubit>.value(value: themeCubit),
        BlocProvider<LanguageCubit>.value(value: languageCubit),
        BlocProvider<QuranSettingsCubit>.value(value: quranSettingsCubit),
        BlocProvider<HifzCubit>.value(value: hifzCubit),
        BlocProvider<NightReadingCubit>.value(value: nightReadingCubit),
        BlocProvider<LocationQiblaPrayerDataCubit>.value(value: locationCubit),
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
    "SettingsPage unifies appearance, typography, layout, display, and reading aids at 360px",
    (tester) async {
      tester.view.physicalSize = const Size(360, 2200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(buildHost(const SettingsPage()));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text("经书与外观设置"), findsOneWidget);
      expect(find.text("开端章 · 第 6 节"), findsOneWidget);
      expect(find.text("浅色"), findsOneWidget);
      expect(find.text("深色"), findsOneWidget);
      expect(find.text("跟随系统"), findsOneWidget);
      expect(find.text("经文字号"), findsOneWidget);
      expect(find.text("单页"), findsOneWidget);
      expect(find.text("双页"), findsOneWidget);
      expect(find.text("连续滚动"), findsOneWidget);
      expect(find.text("显示节号"), findsOneWidget);
      expect(find.text("诵读自动滚动"), findsOneWidget);
      expect(find.text("夜间护眼滤镜"), findsOneWidget);
      expect(find.text("背诵遮罩模式"), findsOneWidget);

      // Toggle Night Reading inline controls
      nightReadingCubit.toggle();
      await tester.pumpAndSettle();
      expect(find.text("暖色调"), findsOneWidget);
      expect(find.text("暗度调节"), findsOneWidget);
      expect(find.text("日落自动开启"), findsOneWidget);

      // Toggle Hifz inline controls
      hifzCubit.toggleHifz();
      await tester.pumpAndSettle();
      expect(find.text("遮罩程度"), findsOneWidget);
      expect(find.text("点击经文显示（测试模式）"), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    "QiblaDirection removes warning, avoids overflow at 360px, shows WMM2025 sources, and dismisses share sheet on outside tap",
    (tester) async {
      tester.view.physicalSize = const Size(360, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        buildHost(
          QiblaDirection(
            compassStream: Stream<CompassEvent>.value(
              CompassEvent.fromList([280.0, 0.0, 0.0]),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(tester.takeException(), isNull);
      // Warning card removed
      expect(find.byIcon(Icons.warning_rounded), findsNothing);
      expect(find.textContaining("重要提示"), findsNothing);

      // Clean metrics & action row
      expect(find.text("天房方位"), findsOneWidget);
      expect(find.text("手机朝向"), findsOneWidget);
      expect(find.text("当前偏差"), findsOneWidget);
      expect(find.text("校准指南针"), findsOneWidget);
      expect(find.text("更新位置"), findsOneWidget);
      expect(find.text("AR 实景"), findsOneWidget);

      // Algorithm summary & sources
      expect(find.text("算法与数据来源"), findsOneWidget);
      expect(find.textContaining("21.422487°N"), findsOneWidget);
      expect(find.textContaining("WMM2025"), findsOneWidget);
      expect(find.textContaining("adhan_dart"), findsOneWidget);
      expect(find.textContaining("Haversine"), findsOneWidget);

      // Open share sheet and verify tapping outside dismisses it automatically
      await tester.ensureVisible(find.text("分享朝向信息"));
      await tester.tap(find.text("分享朝向信息"));
      await tester.pumpAndSettle();
      expect(find.text("复制文本"), findsOneWidget);
      expect(find.text("系统分享"), findsOneWidget);

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text("复制文本"), findsNothing);
      expect(find.text("系统分享"), findsNothing);
    },
  );
}
