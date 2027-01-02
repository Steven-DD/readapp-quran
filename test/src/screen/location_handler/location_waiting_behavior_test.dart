import "dart:async";
import "dart:typed_data";

import "package:al_furkan/l10n/app_localizations.dart";
import "package:al_furkan/src/resources/translation/language_cubit.dart";
import "package:al_furkan/src/resources/translation/languages.dart";
import "package:al_furkan/src/screen/location_handler/cubit/location_data_qibla_data_cubit.dart";
import "package:al_furkan/src/screen/location_handler/location_aquire.dart";
import "package:al_furkan/src/screen/location_handler/model/lat_lon.dart";
import "package:al_furkan/src/screen/location_handler/model/location_data_qibla_data_state.dart";
import "package:al_furkan/src/screen/location_handler/widgets/location_waiting_view.dart";
import "package:al_furkan/src/screen/prayer_time/prayer_time_page.dart";
import "package:al_furkan/src/screen/prayer_time/widgets/nearby_mosques_card.dart";
import "package:al_furkan/src/screen/qibla/qibla_direction.dart";
import "package:al_furkan/src/screen/qibla/qibla_guidance.dart";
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

  setUp(() async {
    UiL10n.zhEnabled = true;
    SharedPreferences.setMockInitialValues({});
    await ThemeFunctions.initThemeFunction();
    await Hive.openBox<dynamic>("user", bytes: Uint8List(0));
    themeCubit = ThemeCubit();
    languageCubit = LanguageCubit(defaultAppLocalization);
  });

  tearDown(() async {
    UiL10n.zhEnabled = originalZh;
    await themeCubit.close();
    await languageCubit.close();
    await Hive.close();
  });

  Widget buildHost(
    Widget child,
    LocationQiblaPrayerDataCubit locationCubit,
  ) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<ThemeCubit>.value(value: themeCubit),
        BlocProvider<LanguageCubit>.value(value: languageCubit),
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

  group("LocationQiblaPrayerDataCubit.getLocation", () {
    test("transitions isGettingLocation, deduplicates concurrent calls, and saves result",
        () async {
      final completer = Completer<LatLon?>();
      int fetchCalls = 0;
      final cubit = LocationQiblaPrayerDataCubit(
        initState: const LocationQiblaPrayerDataState(),
        locationFetcher: () {
          fetchCalls++;
          return completer.future;
        },
      );
      addTearDown(cubit.close);

      final first = cubit.getLocation();
      final duplicate = cubit.getLocation();
      expect(await duplicate, isFalse);
      expect(fetchCalls, equals(1));
      expect(cubit.state.isGettingLocation, isTrue);

      final target = LatLon(latitude: 34.3416, longitude: 108.9398);
      completer.complete(target);
      expect(await first, isTrue);
      expect(cubit.state.isGettingLocation, isFalse);
      expect(cubit.state.latLon?.latitude, equals(target.latitude));
      expect(cubit.state.latLon?.longitude, equals(target.longitude));
      expect(cubit.state.kaabaAngle, isNotNull);
    });

    test("preserves previous location and clears locating flag on failure",
        () async {
      final previous = LatLon(latitude: 39.9042, longitude: 116.4074);
      final cubit = LocationQiblaPrayerDataCubit(
        initState: LocationQiblaPrayerDataState(
          latLon: previous,
          kaabaAngle: calculateQiblaAngle(previous.latitude, previous.longitude),
        ),
        locationFetcher: () async => null,
      );
      addTearDown(cubit.close);

      expect(await cubit.getLocation(), isFalse);
      expect(cubit.state.isGettingLocation, isFalse);
      expect(cubit.state.latLon?.latitude, equals(previous.latitude));
      expect(cubit.state.latLon?.longitude, equals(previous.longitude));
    });
  });

  group("QiblaDirection waits for location and compass readiness", () {
    testWidgets(
      "shows waiting view and disables AR button while locating, then unlocks on completion",
      (tester) async {
        final completer = Completer<LatLon?>();
        final xian = LatLon(latitude: 34.3416, longitude: 108.9398);
        final cubit = LocationQiblaPrayerDataCubit(
          initState: LocationQiblaPrayerDataState(
            latLon: xian,
            kaabaAngle: calculateQiblaAngle(xian.latitude, xian.longitude),
          ),
          locationFetcher: () => completer.future,
        );
        addTearDown(cubit.close);

        final compassController = StreamController<CompassEvent>.broadcast();
        addTearDown(compassController.close);

        await tester.pumpWidget(
          buildHost(
            QiblaDirection(compassStream: compassController.stream),
            cubit,
          ),
        );
        await tester.pump();

        // Waiting for compass stream first emission should NOT show sensor-unavailable error
        expect(find.text("正在初始化指南针..."), findsOneWidget);
        expect(find.text("传感器不可用"), findsNothing);

        // Trigger locating while existing coordinates are present
        final locFuture = cubit.getLocation();
        await tester.pump();
        expect(find.text("正在获取当前位置..."), findsOneWidget);
        expect(find.text("天房方位"), findsNothing);
        expect(find.text("分享朝向信息"), findsNothing);
        final arBtn = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.view_in_ar_rounded),
        );
        expect(arBtn.onPressed, isNull);

        // Finish locating so StreamBuilder re-subscribes, then emit next compass reading
        completer.complete(xian);
        await locFuture;
        await tester.pump();
        compassController.add(CompassEvent.fromList([280.0, 0.0, 0.0]));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text("正在获取当前位置..."), findsNothing);
        expect(find.text("天房方位"), findsOneWidget);
        final arBtnReady = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.view_in_ar_rounded),
        );
        expect(arBtnReady.onPressed, isNotNull);
      },
    );
  });

  group("PrayerTimePage and NearbyMosquesCard wait for location", () {
    testWidgets(
      "shows waiting view instead of LocationAcquire when latLon is null and isGettingLocation is true",
      (tester) async {
        final cubit = LocationQiblaPrayerDataCubit(
          initState: const LocationQiblaPrayerDataState(
            isGettingLocation: true,
          ),
        );
        addTearDown(cubit.close);

        await tester.pumpWidget(
          buildHost(const PrayerTimePage(embeddedInShell: true), cubit),
        );
        await tester.pump();

        expect(find.text("正在获取当前位置..."), findsOneWidget);
        expect(find.byType(LocationWaitingView), findsOneWidget);
        expect(find.byType(LocationAcquire), findsNothing);
      },
    );

    testWidgets(
      "gates header shortcuts, prayer cards, and NearbyMosquesCard while refreshing location",
      (tester) async {
        tester.view.physicalSize = const Size(420, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final xian = LatLon(latitude: 34.3416, longitude: 108.9398);
        final cubit = LocationQiblaPrayerDataCubit(
          initState: LocationQiblaPrayerDataState(
            latLon: xian,
            kaabaAngle: calculateQiblaAngle(xian.latitude, xian.longitude),
            isGettingLocation: true,
          ),
        );
        addTearDown(cubit.close);

        await tester.pumpWidget(
          buildHost(
            const PrayerTimePage(
              embeddedInShell: true,
              isActiveTab: false,
            ),
            cubit,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(LocationWaitingBanner), findsOneWidget);
        expect(find.text("等待定位完成..."), findsOneWidget);
        expect(find.text("正在等待定位完成，稍后自动检索附近清真寺..."), findsOneWidget);

        // Header Qibla shortcut is disabled while locating
        final qiblaBtn = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.explore_outlined),
        );
        expect(qiblaBtn.onPressed, isNull);

        // NearbyMosquesCard refresh button is disabled while locating
        final mosqueCard = find.byType(NearbyMosquesCard);
        final mosqueRefreshBtn = tester.widget<IconButton>(
          find.descendant(of: mosqueCard, matching: find.byType(IconButton)),
        );
        expect(mosqueRefreshBtn.onPressed, isNull);
      },
    );
  });
}
