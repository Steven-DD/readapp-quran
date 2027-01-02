import "dart:io";
import "dart:typed_data";

import "package:al_furkan/l10n/app_localizations.dart";
import "package:al_furkan/src/core/audio/cubit/audio_ui_cubit.dart";
import "package:al_furkan/src/core/audio/cubit/ayah_key_cubit.dart";
import "package:al_furkan/src/core/audio/cubit/player_position_cubit.dart";
import "package:al_furkan/src/core/audio/cubit/player_state_cubit.dart";
import "package:al_furkan/src/core/audio/cubit/segmented_quran_reciter_cubit.dart";
import "package:al_furkan/src/core/audio/cubit/sleep_timer_cubit.dart";
import "package:al_furkan/src/core/audio/services/idrisium_audio_tracker.dart";
import "package:al_furkan/src/core/hifz/hifz_cubit.dart";
import "package:al_furkan/src/core/night_mode/night_reading_cubit.dart";
import "package:al_furkan/src/core/reading_stats/reading_stats_cubit.dart";
import "package:al_furkan/src/core/settings/settings_repository.dart";
import "package:al_furkan/src/core/storage/app_boxes.dart";
import "package:al_furkan/src/core/storage/app_storage.dart";
import "package:al_furkan/src/core/unified_quran_settings/cubit/quran_settings_cubit.dart";
import "package:al_furkan/src/resources/translation/language_cubit.dart";
import "package:al_furkan/src/resources/translation/languages.dart";
import "package:al_furkan/src/screen/mushaf/mushaf_screen.dart";
import "package:al_furkan/src/screen/mushaf/widgets/wahy_mushaf_top_header.dart";
import "package:al_furkan/src/screen/quran_script_view/cubit/ayah_to_highlight.dart";
import "package:al_furkan/src/screen/settings/cubit/quran_script_view_cubit.dart";
import "package:al_furkan/src/theme/app_theme.dart";
import "package:al_furkan/src/theme/controller/theme_cubit.dart";
import "package:al_furkan/src/theme/functions/theme_functions.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:al_furkan/src/widget/audio/audio_controller_ui.dart";
import "package:al_furkan/src/widget/quran_script_words/cubit/word_playing_state_cubit.dart";
import "package:flutter/material.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:flutter_localizations/flutter_localizations.dart";
import "package:flutter_screenutil/flutter_screenutil.dart";
import "package:flutter_test/flutter_test.dart";
import "package:hive_ce_flutter/hive_flutter.dart";
import "package:shared_preferences/shared_preferences.dart";

void main() {
  late Directory tempDir;
  late ThemeCubit themeCubit;
  late LanguageCubit languageCubit;
  late QuranSettingsCubit quranSettingsCubit;
  late NightReadingCubit nightReadingCubit;
  late HifzCubit hifzCubit;
  late ReadingStatsCubit readingStatsCubit;
  late AyahKeyCubit ayahKeyCubit;
  late AyahToHighlight ayahToHighlight;
  late WordPlayingStateCubit wordPlayingStateCubit;
  late AudioUiCubit audioUiCubit;
  late AudioAyahHighlightCubit audioAyahHighlightCubit;
  late PlayerStateCubit playerStateCubit;
  late PlayerPositionCubit playerPositionCubit;
  late SegmentedQuranReciterCubit reciterCubit;
  late SleepTimerCubit sleepTimerCubit;
  late QuranViewCubit quranViewCubit;
  final originalZh = UiL10n.zhEnabled;

  setUp(() async {
    UiL10n.zhEnabled = true;
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await ThemeFunctions.initThemeFunction();

    tempDir = await Directory.systemTemp.createTemp("mushaf_layout_reg_");
    Hive.init(tempDir.path);
    final userBox = await Hive.openBox<dynamic>(
      AppBoxes.user,
      bytes: Uint8List(0),
    );
    final pinnedBox = await Hive.openBox<dynamic>(
      AppBoxes.pinned,
      bytes: Uint8List(0),
    );
    final notesBox = await Hive.openBox<dynamic>(
      AppBoxes.notes,
      bytes: Uint8List(0),
    );
    await Hive.openBox<dynamic>("quran_settings", bytes: Uint8List(0));
    await Hive.openBox<dynamic>(AppBoxes.readingStats, bytes: Uint8List(0));

    final settingsRepo = LocalSettingsRepository(
      AppStorage(
        preferences: prefs,
        userBox: userBox,
        pinnedBox: pinnedBox,
        notesBox: notesBox,
      ),
    );

    themeCubit = ThemeCubit();
    languageCubit = LanguageCubit(defaultAppLocalization);
    quranSettingsCubit = QuranSettingsCubit();
    nightReadingCubit = NightReadingCubit();
    hifzCubit = HifzCubit();
    readingStatsCubit = ReadingStatsCubit();
    ayahKeyCubit = AyahKeyCubit();
    ayahToHighlight = AyahToHighlight(null);
    wordPlayingStateCubit = WordPlayingStateCubit();
    audioUiCubit = AudioUiCubit();
    audioAyahHighlightCubit = AudioAyahHighlightCubit();
    playerStateCubit = PlayerStateCubit(PlayerState());
    playerPositionCubit = PlayerPositionCubit();
    reciterCubit = SegmentedQuranReciterCubit();
    sleepTimerCubit = SleepTimerCubit();
    quranViewCubit = QuranViewCubit(settingsRepo);
  });

  tearDown(() async {
    UiL10n.zhEnabled = originalZh;
    await themeCubit.close();
    await languageCubit.close();
    await quranSettingsCubit.close();
    await nightReadingCubit.close();
    await hifzCubit.close();
    await readingStatsCubit.close();
    await ayahKeyCubit.close();
    await ayahToHighlight.close();
    await wordPlayingStateCubit.close();
    await audioUiCubit.close();
    await audioAyahHighlightCubit.close();
    await playerStateCubit.close();
    await playerPositionCubit.close();
    await reciterCubit.close();
    await sleepTimerCubit.close();
    await quranViewCubit.close();
    await Hive.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  testWidgets(
    "MushafScreen expands MushafView to full viewport height and anchors AudioControllerUi near the bottom",
    (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ThemeCubit>.value(value: themeCubit),
            BlocProvider<LanguageCubit>.value(value: languageCubit),
            BlocProvider<QuranSettingsCubit>.value(value: quranSettingsCubit),
            BlocProvider<NightReadingCubit>.value(value: nightReadingCubit),
            BlocProvider<HifzCubit>.value(value: hifzCubit),
            BlocProvider<ReadingStatsCubit>.value(value: readingStatsCubit),
            BlocProvider<AyahKeyCubit>.value(value: ayahKeyCubit),
            BlocProvider<AyahToHighlight>.value(value: ayahToHighlight),
            BlocProvider<WordPlayingStateCubit>.value(
              value: wordPlayingStateCubit,
            ),
            BlocProvider<AudioUiCubit>.value(value: audioUiCubit),
            BlocProvider<AudioAyahHighlightCubit>.value(
              value: audioAyahHighlightCubit,
            ),
            BlocProvider<PlayerStateCubit>.value(value: playerStateCubit),
            BlocProvider<PlayerPositionCubit>.value(value: playerPositionCubit),
            BlocProvider<SegmentedQuranReciterCubit>.value(value: reciterCubit),
            BlocProvider<SleepTimerCubit>.value(value: sleepTimerCubit),
            BlocProvider<QuranViewCubit>.value(value: quranViewCubit),
          ],
          child: ScreenUtilInit(
            designSize: const Size(360, 690),
            minTextAdapt: true,
            splitScreenMode: true,
            builder: (_, child) => MaterialApp(
              theme: AppTheme.lightTheme(),
              locale: const Locale("zh"),
              supportedLocales: const [Locale("zh"), Locale("en")],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: const MushafScreen(
                embeddedInShell: true,
                bottomNavInset: 64.0,
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(tester.takeException(), isNull);

      final headerRect = tester.getRect(find.byType(WahyMushafTopHeader));
      final mushafRect = tester.getRect(find.byType(MushafView));
      final audioRect = tester.getRect(find.byType(AudioControllerUi));

      expect(headerRect.top, equals(0.0));
      expect(headerRect.height, lessThan(120.0));

      // Regression assertion: MushafView must fill the full 800px viewport,
      // not collapse to WahyMushafTopHeader's height.
      expect(mushafRect.height, equals(800.0));
      expect(mushafRect.height, greaterThan(headerRect.height * 4));

      // Regression assertion: AudioControllerUi must sit near the bottom
      // above bottomNavInset (64 + 12 = 76), not clipped off the top edge.
      expect(audioRect.top, greaterThan(550.0));
      expect(audioRect.bottom, lessThanOrEqualTo(800.0 - 64.0));
    },
  );
}
