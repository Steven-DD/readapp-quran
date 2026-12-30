import 'dart:convert';
import 'dart:math';

import 'package:adhan_dart/adhan_dart.dart' hide Prayer;
import 'package:al_furkan/src/resources/quran_resources/meaning_of_surah.dart';
import 'package:al_furkan/src/screen/prayer_time/models/calculation_method_enum.dart';
import 'package:al_furkan/src/screen/prayer_time/models/prayer_enum.dart';
import 'package:al_furkan/src/screen/prayer_time/prayer_time_extensions.dart';
import 'package:al_furkan/src/screen/settings/widgets/responsive_ayah_widget_design.dart';
import 'package:al_furkan/src/screen/settings/widgets/responsive_prayer_widget_design.dart';
import 'package:al_furkan/src/screen/settings/widgets/responsive_zekr_widget_design.dart';
import 'package:al_furkan/src/screen/settings/widgets/widget_design_tokens.dart';
import 'package:al_furkan/src/utils/quran_resources/preinstalled_translations.dart';
import 'package:al_furkan/src/utils/quran_resources/quran_tafsir_function.dart';
import 'package:al_furkan/src/utils/quran_resources/quran_translation_function.dart';
import 'package:al_furkan/src/utils/ui_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qcf_quran/qcf_quran.dart' hide getSurahName, getSurahNameArabic;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

/// Holds cleaned translation and tafsir snippets for the study widget.
class AyahStudySnippet {
  final String? translation;
  final String? translationSource;
  final String? tafsir;
  final String? tafsirSource;

  const AyahStudySnippet({
    this.translation,
    this.translationSource,
    this.tafsir,
    this.tafsirSource,
  });
}

@pragma('vm:entry-point')
void ayahWidgetCallbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    try {
      if (!Hive.isBoxOpen("user")) {
        final dir = await getApplicationDocumentsDirectory();
        Hive.init(dir.path);
        await Hive.openBox("user");
      }
      await AyahOfTheDayService.updateWidget(forceRefresh: true);
    } catch (e) {
      debugPrint("Background AyahWidget Update Failed: $e");
    }
    return Future.value(true);
  });
}

/// Handles background taps from interactive home-screen widget buttons
/// (e.g., `换一节` hotspot on the 4×4 Daily Ayah Study widget).
@pragma('vm:entry-point')
Future<void> ayahWidgetInteractivityCallback(Uri? uri) async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    if (!Hive.isBoxOpen("user")) {
      final dir = await getApplicationDocumentsDirectory();
      Hive.init(dir.path);
      await Hive.openBox("user");
    }
    if (uri?.queryParameters['action'] == 'refresh_ayah') {
      await AyahOfTheDayService.updateWidget(
        forceRefresh: true,
        ignoreCustomVerse: true,
      );
    }
  } catch (e) {
    debugPrint("Widget interactivity callback failed: $e");
  }
}

class AyahOfTheDayService {
  static const String appGroupId = 'com.readapp.quran';
  static const String androidWidgetName = 'AyahWidgetProvider';
  static const String androidStudyWidgetName = 'AyahStudyWidgetProvider';
  static const String androidPrayerWidgetName = 'PrayerWidgetProvider';
  static const String androidNextPrayerWidgetName = 'NextPrayerWidgetProvider';
  static const String androidWordWidgetName = 'WordWidgetProvider';
  static const String periodicTaskName = "updateAyahWidgetTask";

  static const Map<String, List<String>> _categoryAyahs = {
    "sabr": ["2:153", "2:155", "3:200", "8:46", "39:10", "11:115", "16:127", "40:55", "76:24", "20:130"],
    "rahmah": ["39:53", "7:156", "2:163", "6:12", "6:54", "40:7", "17:24", "23:109", "12:87", "21:107"],
    "jannah": ["2:25", "3:133", "18:31", "39:73", "47:15", "56:15", "76:12", "88:8", "9:72", "32:17"],
    "dua": ["2:201", "2:286", "3:8", "3:193", "14:40", "20:25", "25:74", "40:60", "23:118", "27:19"],
    "tawbah": ["66:8", "24:31", "20:82", "39:53", "4:17", "9:104", "42:25", "3:135", "5:39", "25:70"],
  };

  static final RegExp _htmlTagRe = RegExp(r"<[^>]+>");
  static final RegExp _linkedAyahKeyRe = RegExp(r"^\d+:\d+$");
  static final RegExp _whitespaceRe = RegExp(r"\s+");

  static String formatAyahTextForWidget(String rawText) {
    final stripped = rawText.replaceAll(_htmlTagRe, "");
    return _preventOrphanFirstWord(stripped);
  }

  /// Strips HTML tags, decodes common entities, and collapses whitespace
  /// for clean display inside study widgets.
  static String cleanStudyText(String raw) {
    if (raw.isEmpty) return "";
    final stripped = raw
        .replaceAll(_htmlTagRe, " ")
        .replaceAll("&nbsp;", " ")
        .replaceAll("&quot;", '"')
        .replaceAll("&#39;", "'")
        .replaceAll("&apos;", "'")
        .replaceAll("&lt;", "<")
        .replaceAll("&gt;", ">")
        .replaceAll("&amp;", "&");
    return stripped.replaceAll(_whitespaceRe, " ").trim();
  }

  static String buildWidgetSurahName(int surah, int verse) {
    final verseStr = UiL10n.zhEnabled
        ? verse.toString()
        : _toArabicDigits(verse.toString());
    return UiL10n.fmtStatic(
      "سورة {surah} - آية {verse}",
      {"surah": getSurahNameLocalized(surah), "verse": verseStr},
    );
  }

  static String formatHijriDateStatic() {
    try {
      final h = HijriCalendar.now();
      if (UiL10n.zhEnabled) {
        return "伊历 ${h.hYear}/${h.hMonth}/${h.hDay}";
      }
      return "${_toArabicDigits(h.hDay.toString())} ${h.longMonthName} ${_toArabicDigits(h.hYear.toString())}";
    } catch (_) {
      return "";
    }
  }

  static Future<String?> _readLinkedTafsirFromBox(
    LazyBox box,
    String initialKey,
  ) async {
    String currentKey = initialKey;
    for (int hop = 0; hop < 3; hop++) {
      final raw = await box.get(currentKey, defaultValue: null);
      if (raw is! Map) return null;
      final candidate = (raw["text"] ?? raw["t"])?.toString().trim() ?? "";
      if (candidate.isEmpty) return null;
      if (_linkedAyahKeyRe.hasMatch(candidate)) {
        currentKey = candidate;
        continue;
      }
      return cleanStudyText(candidate);
    }
    return null;
  }

  /// Loads cleaned translation and tafsir snippets for [surah]:[verse].
  /// Safe in both foreground and background isolates; falls back gracefully
  /// to bundled preinstalled Chinese boxes if user selections are empty.
  static Future<AyahStudySnippet> loadAyahStudyData(int surah, int verse) async {
    final key = "$surah:$verse";
    String? translationText;
    String? translationSource;
    String? tafsirText;
    String? tafsirSource;

    // 1. Translation
    try {
      final downloaded = await QuranTranslationFunction.getDownloadedTranslations(key);
      for (final item in downloaded) {
        final raw = (item.translation?["t"] ?? item.translation?["text"])
            ?.toString()
            .trim();
        if (raw != null && raw.isNotEmpty) {
          final cleaned = cleanStudyText(raw);
          if (cleaned.isNotEmpty &&
              !cleaned.startsWith("Translation Not Found")) {
            translationText = cleaned;
            translationSource = item.bookInfo?.name;
            break;
          }
        }
      }
    } catch (e) {
      debugPrint("Widget translation lookup failed: $e");
    }

    if (translationText == null) {
      try {
        final zhBook = PreinstalledTranslations.zhTranslation;
        final boxName = QuranTranslationFunction.getTranslationBoxName(
          translationBook: zhBook,
        );
        if (await Hive.boxExists(boxName)) {
          final box = Hive.isBoxOpen(boxName)
              ? Hive.lazyBox(boxName)
              : await Hive.openLazyBox(boxName);
          final raw = await box.get(key, defaultValue: null);
          if (raw is Map) {
            final text = (raw["t"] ?? raw["text"])?.toString() ?? "";
            final cleaned = cleanStudyText(text);
            if (cleaned.isNotEmpty) {
              translationText = cleaned;
              translationSource = zhBook.name;
            }
          }
        }
      } catch (e) {
        debugPrint("Widget preinstalled translation fallback failed: $e");
      }
    }

    // 2. Tafsir
    try {
      final tafsirs = await QuranTafsirFunction.getDownloadedTafsirs(key);
      if (tafsirs.isNotEmpty) {
        final preferred = UiL10n.zhEnabled
            ? tafsirs.firstWhere(
                (t) => t.bookInfo.language.toLowerCase() == "chinese",
                orElse: () => tafsirs.first,
              )
            : tafsirs.first;
        final book = preferred.bookInfo;
        final boxName = QuranTafsirFunction.getTafsirBoxName(tafsirBook: book);
        final box = Hive.isBoxOpen(boxName)
            ? Hive.lazyBox(boxName)
            : await Hive.openLazyBox(boxName);
        final resolved = await _readLinkedTafsirFromBox(box, key);
        if (resolved != null && resolved.isNotEmpty) {
          tafsirText = resolved;
          tafsirSource = book.name;
        }
        if (tafsirText == null) {
          final raw = (preferred.tafsir["text"] ?? preferred.tafsir["t"])
              ?.toString()
              .trim();
          if (raw != null && raw.isNotEmpty && !_linkedAyahKeyRe.hasMatch(raw)) {
            final cleaned = cleanStudyText(raw);
            if (cleaned.isNotEmpty) {
              tafsirText = cleaned;
              tafsirSource = book.name;
            }
          }
        }
      }
    } catch (e) {
      debugPrint("Widget tafsir lookup failed: $e");
    }

    if (tafsirText == null) {
      try {
        final zhTafsir = PreinstalledTranslations.zhTafsir;
        final boxName = QuranTafsirFunction.getTafsirBoxName(tafsirBook: zhTafsir);
        if (await Hive.boxExists(boxName)) {
          final box = Hive.isBoxOpen(boxName)
              ? Hive.lazyBox(boxName)
              : await Hive.openLazyBox(boxName);
          final resolved = await _readLinkedTafsirFromBox(box, key);
          if (resolved != null && resolved.isNotEmpty) {
            tafsirText = resolved;
            tafsirSource = zhTafsir.name;
          }
        }
      } catch (e) {
        debugPrint("Widget preinstalled tafsir fallback failed: $e");
      }
    }

    return AyahStudySnippet(
      translation: translationText,
      translationSource: translationSource,
      tafsir: tafsirText,
      tafsirSource: tafsirSource,
    );
  }

  static Future<Map<String, String>?> _getRandomZekr({String? category}) async {
    try {
      final jsonString = await rootBundle.loadString('assets/wahy/json/azkar.json');
      final Map<String, dynamic> data = json.decode(jsonString);
      final List<dynamic> azkarList = data['data'] as List<dynamic>;

      List<dynamic> filteredAzkar = azkarList;
      if (category != null && category != 'random') {
        const categoryMap = {
          'morning': 'أذكار الصباح',
          'evening': 'أذكار المساء',
          'sleep': 'أذكار النوم',
          'wakeup': 'أذكار الاستيقاظ من النوم',
          'prayer': 'أذكار الصلاة',
        };
        final categoryName = categoryMap[category] ?? category;
        filteredAzkar = azkarList.where((z) => z['category'] == categoryName).toList();
      }

      if (filteredAzkar.isEmpty) return null;
      final randomZekr = filteredAzkar[Random().nextInt(filteredAzkar.length)];
      final rawCategory = (randomZekr['category'] as String? ?? '').trim();
      final localizedCategory = UiL10n.tStatic(rawCategory);
      final rawDesc = (randomZekr['description'] as String? ?? '').trim();
      final descZh = (randomZekr['description_zh'] as String? ?? '').trim();
      final description =
          (UiL10n.zhEnabled && descZh.isNotEmpty) ? descZh : rawDesc;
      final translationZh =
          (randomZekr['translation_zh'] as String? ?? '').trim();

      return {
        'text': randomZekr['zekr'] as String,
        'translation': translationZh,
        'reference': description.isEmpty
            ? localizedCategory
            : '$localizedCategory - $description',
        'count': randomZekr['count'] as String? ?? '1',
      };
    } catch (e) {
      debugPrint("Error fetching random zekr: $e");
      return null;
    }
  }

  static Future<void> setupBackgroundUpdates() async {
    await HomeWidget.setAppGroupId(appGroupId);
    await HomeWidget.registerInteractivityCallback(
      ayahWidgetInteractivityCallback,
    );
    await Workmanager().initialize(
      ayahWidgetCallbackDispatcher,
    );
    final box = Hive.box("user");
    final frequencyMinutes =
        box.get("widget_update_frequency_minutes", defaultValue: 15) as int;

    // Minimum allowed by Android is 15 minutes
    final safeFrequency = frequencyMinutes < 15 ? 15 : frequencyMinutes;

    await Workmanager().registerPeriodicTask(
      "ayahWidgetUpdate",
      periodicTaskName,
      frequency: Duration(minutes: safeFrequency),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
    );
  }

  static CalculationParameters _resolveCalculationParameters(String? name) {
    if (name != null) {
      for (final m in CalculationMethodEnum.values) {
        if (m.name == name) {
          return getCalculationParameters(m);
        }
      }
    }
    return CalculationMethodParameters.muslimWorldLeague();
  }

  static String _prayerKeyOf(Prayer prayer) {
    switch (prayer) {
      case Prayer.fajr:
        return "fajr";
      case Prayer.sunrise:
        return "sunrise";
      case Prayer.dhuhr:
        return "dhuhr";
      case Prayer.asr:
        return "asr";
      case Prayer.maghrib:
        return "maghrib";
      case Prayer.isha:
        return "isha";
      default:
        return "fajr";
    }
  }

  static Future<Map<String, dynamic>> _calculatePrayerTimes() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final locString = prefs.getString("user_location");
      if (locString == null) return {};

      final locJson = json.decode(locString);
      final lat = (locJson["latitude"] as num?)?.toDouble();
      final lng = (locJson["longitude"] as num?)?.toDouble();
      if (lat == null || lng == null) return {};

      final coordinates = Coordinates(lat, lng);

      // Default to MWL, respecting user's saved calculation method and madhab.
      final methodName = prefs.getString("selected_calculation_method");
      final params = _resolveCalculationParameters(methodName);
      final madhabName = prefs.getString("selected_madhab");
      if (madhabName != null) {
        for (final m in Madhab.values) {
          if (m.name == madhabName) {
            params.madhab = m;
            break;
          }
        }
      }

      final now = DateTime.now();
      final PrayerTimes prayerTimes = PrayerTimes(
        coordinates: coordinates,
        date: now,
        calculationParameters: params,
        precision: true,
      );

      String formatTime(DateTime? time) {
        if (time == null) return UiL10n.zhEnabled ? "00:00" : "٠٠:٠٠";
        final localTime = time.isUtc ? time.toLocal() : time;
        if (UiL10n.zhEnabled) {
          return DateFormat('HH:mm', 'en').format(localTime);
        }
        final f = DateFormat('hh:mm a', 'en');
        String raw = f.format(localTime);
        raw = raw
            .replaceAll("AM", UiL10n.tStatic("ص"))
            .replaceAll("PM", UiL10n.tStatic("م"));
        return _toArabicDigits(raw);
      }

      final prayerNames = <Prayer, String>{
        Prayer.fajr: UiL10n.tStatic("الفجر"),
        Prayer.sunrise: UiL10n.tStatic("الشروق"),
        Prayer.dhuhr: UiL10n.tStatic("الظهر"),
        Prayer.asr: UiL10n.tStatic("العصر"),
        Prayer.maghrib: UiL10n.tStatic("المغرب"),
        Prayer.isha: UiL10n.tStatic("العشاء"),
      };

      final timesByKey = <String, String>{
        "fajr": formatTime(prayerTimes.fajrLocal),
        "sunrise": formatTime(prayerTimes.sunriseLocal),
        "dhuhr": formatTime(prayerTimes.dhuhrLocal),
        "asr": formatTime(prayerTimes.asrLocal),
        "maghrib": formatTime(prayerTimes.maghribLocal),
        "isha": formatTime(prayerTimes.ishaLocal),
      };

      final Map<String, String> formattedTimes = {
        prayerNames[Prayer.fajr]!: timesByKey["fajr"]!,
        prayerNames[Prayer.sunrise]!: timesByKey["sunrise"]!,
        prayerNames[Prayer.dhuhr]!: timesByKey["dhuhr"]!,
        prayerNames[Prayer.asr]!: timesByKey["asr"]!,
        prayerNames[Prayer.maghrib]!: timesByKey["maghrib"]!,
        prayerNames[Prayer.isha]!: timesByKey["isha"]!,
      };

      final currentPrayer = prayerTimes.currentPrayerExtension(date: now);
      final nextPrayer = prayerTimes.nextPrayerExtension(date: now);
      final currentDateTime = prayerTimes.currentPrayerDateTime(now: now);
      final nextDateTime = prayerTimes.nextPrayerDateTime(now: now);
      final progress = prayerTimes.percentageOfTimeLeftUntilNextPrayer(now: now);
      final diffSecs = nextDateTime.difference(now).inSeconds;
      final remainingMinutes = diffSecs <= 0 ? 0 : (diffSecs / 60).ceil();

      String nextPrayerStr = prayerNames[nextPrayer] ?? prayerNames[Prayer.fajr]!;
      String nextKey = _prayerKeyOf(nextPrayer);
      String nextTimeStr = formatTime(nextDateTime);

      if (now.isAfter(prayerTimes.ishaLocal)) {
        final tomorrow = now.add(const Duration(days: 1));
        final tomorrowTimes = PrayerTimes(
          coordinates: coordinates,
          date: tomorrow,
          calculationParameters: params,
          precision: true,
        );
        final tmrFajr = formatTime(tomorrowTimes.fajrLocal);
        formattedTimes[prayerNames[Prayer.fajr]!] = tmrFajr;
        timesByKey["fajr"] = tmrFajr;
        nextPrayerStr = prayerNames[Prayer.fajr]!;
        nextKey = "fajr";
        nextTimeStr = tmrFajr;
      }

      final passedKeys = <String>{};
      final scheduleTimes = <String, DateTime>{
        "fajr": prayerTimes.fajrLocal,
        "sunrise": prayerTimes.sunriseLocal,
        "dhuhr": prayerTimes.dhuhrLocal,
        "asr": prayerTimes.asrLocal,
        "maghrib": prayerTimes.maghribLocal,
        "isha": prayerTimes.ishaLocal,
      };
      if (!now.isAfter(prayerTimes.ishaLocal)) {
        for (final entry in scheduleTimes.entries) {
          if (entry.value.isBefore(now)) {
            passedKeys.add(entry.key);
          }
        }
      }

      String? locationLabel;
      try {
        final locLabelRaw = (locJson["city"] ?? locJson["name"] ?? locJson["label"])
            ?.toString()
            .trim();
        if (locLabelRaw != null && locLabelRaw.isNotEmpty) {
          locationLabel = locLabelRaw;
        }
      } catch (_) {}

      double? qiblaDegrees;
      try {
        qiblaDegrees = Qibla.qibla(coordinates);
      } catch (_) {}

      return {
        "times": formattedTimes,
        "timesByKey": timesByKey,
        "next": nextPrayerStr,
        "nextTime": nextTimeStr,
        "nextKey": nextKey,
        "currentName": prayerNames[currentPrayer] ?? prayerNames[Prayer.isha]!,
        "currentKey": _prayerKeyOf(currentPrayer),
        "currentTime": formatTime(currentDateTime),
        "progress": progress,
        "remainingMinutes": remainingMinutes,
        "passedKeys": passedKeys,
        "hijriDate": formatHijriDateStatic(),
        "qiblaDegrees": qiblaDegrees,
        "iftarTime": timesByKey["maghrib"],
        "locationLabel": locationLabel,
      };
    } catch (e) {
      debugPrint("Failed to load or parse location for adhan: $e");
      return {};
    }
  }

  static Future<void> updateWidget({
    bool forceRefresh = false,
    bool ignoreCustomVerse = false,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final savedLang = prefs.getString("selectedLanguageCode");
    UiL10n.zhEnabled = savedLang == null ? true : savedLang == "zh";
    await loadMetaSurah();
    await HomeWidget.setAppGroupId(appGroupId);
    final box = Hive.box("user");

    final prayerCfg = WidgetFamilyConfig.loadFromBox(box, WidgetFamily.prayer);
    final ayahCfg = WidgetFamilyConfig.loadFromBox(box, WidgetFamily.ayah);
    final zekrCfg = WidgetFamilyConfig.loadFromBox(box, WidgetFamily.zekr);

    final customSurah =
        ignoreCustomVerse ? null : box.get("widget_custom_surah") as int?;
    final customVerse =
        ignoreCustomVerse ? null : box.get("widget_custom_verse") as int?;
    final frequencyMinutes =
        box.get("widget_update_frequency_minutes", defaultValue: 1440) as int;
    final lastTimeStr = box.get("widget_last_update_time") as String?;
    final lastTime = lastTimeStr != null ? DateTime.tryParse(lastTimeStr) : null;

    int? surah, verse;
    bool shouldGenerateNew = false;

    if (forceRefresh) {
      shouldGenerateNew = true;
    } else if (lastTime != null &&
        DateTime.now().difference(lastTime).inMinutes >= frequencyMinutes) {
      shouldGenerateNew = true;
    }

    if (customSurah != null && customVerse != null) {
      shouldGenerateNew = false;
      surah = customSurah;
      verse = customVerse;
    }

    if (!shouldGenerateNew && surah == null) {
      final existingKey = await HomeWidget.getWidgetData<String>('ayah_key');
      if (existingKey != null && existingKey.contains(':')) {
        final parts = existingKey.split(':');
        surah = int.tryParse(parts[0]);
        verse = int.tryParse(parts[1]);
      }
    }

    // Always pick a valid Quran surah/verse independently for Ayah widgets.
    if (surah == null || verse == null) {
      final category =
          box.get("widget_ayah_category", defaultValue: "random") as String;
      if (category != "random" && _categoryAyahs.containsKey(category)) {
        final list = _categoryAyahs[category]!;
        final parts = list[Random().nextInt(list.length)].split(":");
        surah = int.tryParse(parts[0]);
        verse = int.tryParse(parts[1]);
      } else {
        surah = Random().nextInt(114) + 1;
        verse = Random().nextInt(getVerseCount(surah)) + 1;
      }
      box.put("widget_last_update_time", DateTime.now().toIso8601String());
    }

    final int studySurah = surah ?? 55;
    final int studyVerse = verse ?? 13;
    final studyAyahText = formatAyahTextForWidget(
      getVerse(studySurah, studyVerse, verseEndSymbol: false),
    );
    final studySurahName = buildWidgetSurahName(studySurah, studyVerse);
    final studySnippet = await loadAyahStudyData(studySurah, studyVerse);

    // Always fetch a Zekr independently for Zekr widgets.
    final azkarCategory =
        box.get("widget_azkar_category", defaultValue: "random") as String;
    final zekrData = await _getRandomZekr(category: azkarCategory);
    final String zekrText;
    final String zekrTranslation;
    final String zekrReference;
    final String zekrCountLabel;
    if (zekrData != null) {
      zekrText = zekrData['text']!;
      zekrTranslation = zekrData['translation'] ?? "";
      final count = zekrData['count']!;
      final countStr = UiL10n.zhEnabled ? count : _toArabicDigits(count);
      zekrCountLabel = UiL10n.zhEnabled
          ? (count == "1" ? "每日赞词" : "$countStr 遍")
          : (count == "1" ? "مرة" : "$countStr مرات");
      zekrReference = zekrData['reference']!;
    } else {
      zekrText = UiL10n.tStatic("سبحان الله وبحمده، سبحان الله العظيم");
      zekrTranslation = UiL10n.zhEnabled ? "赞颂安拉超绝万物，并赞美他" : "";
      zekrReference = UiL10n.tStatic("ذكر عشوائي");
      zekrCountLabel = UiL10n.zhEnabled ? "每日赞词" : "ذكر";
    }

    final hijriDateStr = formatHijriDateStatic();

    await HomeWidget.saveWidgetData<String>('ayah_key', "$studySurah:$studyVerse");

    // Clean, unambiguous deep links for all 5 widgets
    final ayahDeepLink =
        'alfurkan://widget?action=jump_to_ayah&surah=$studySurah&verse=$studyVerse';
    await HomeWidget.saveWidgetData<String>('ayah_url', ayahDeepLink);
    await HomeWidget.saveWidgetData<String>('ayah_study_url', ayahDeepLink);
    await HomeWidget.saveWidgetData<String>(
      'word_url',
      'alfurkan://widget?action=open_azkar',
    );
    await HomeWidget.saveWidgetData<String>(
      'prayer_url',
      'alfurkan://widget?action=open_prayer',
    );
    await HomeWidget.saveWidgetData<String>(
      'next_prayer_url',
      'alfurkan://widget?action=open_prayer',
    );

    // Prayer times calculation (always computed for Prayer & phase glow)
    Map<String, String>? prayerTimes;
    String? nextPrayerName;
    String? nextPrayerTime;
    String? nextPrayerKey;
    String? currentPrayerName;
    String? currentPrayerKey;
    String? currentPrayerTime;
    double prayerProgress = 0.0;
    int? remainingMinutes;
    Set<String>? passedKeys;
    double? qiblaDegrees;
    String? iftarTime;
    String? locationLabel;

    final prayerMap = await _calculatePrayerTimes();
    if (prayerMap.isNotEmpty) {
      prayerTimes = prayerMap["times"] as Map<String, String>;
      nextPrayerName = prayerMap["next"] as String?;
      nextPrayerTime = prayerMap["nextTime"] as String?;
      nextPrayerKey = prayerMap["nextKey"] as String?;
      currentPrayerName = prayerMap["currentName"] as String?;
      currentPrayerKey = prayerMap["currentKey"] as String?;
      currentPrayerTime = prayerMap["currentTime"] as String?;
      prayerProgress = (prayerMap["progress"] as double?) ?? 0.0;
      remainingMinutes = prayerMap["remainingMinutes"] as int?;
      passedKeys = prayerMap["passedKeys"] as Set<String>?;
      qiblaDegrees = prayerMap["qiblaDegrees"] as double?;
      iftarTime = prayerMap["iftarTime"] as String?;
      locationLabel = prayerMap["locationLabel"] as String?;
    }

    final bool prayerIsAuto =
        prayerCfg.themeId == WidgetDesignTokens.autoSystemThemeId;
    final bool ayahIsAuto =
        ayahCfg.themeId == WidgetDesignTokens.autoSystemThemeId;
    final bool zekrIsAuto =
        zekrCfg.themeId == WidgetDesignTokens.autoSystemThemeId;
    await HomeWidget.saveWidgetData<bool>(
      WidgetFamily.prayer.autoThemeDataKey,
      prayerIsAuto,
    );
    await HomeWidget.saveWidgetData<bool>(
      WidgetFamily.ayah.autoThemeDataKey,
      ayahIsAuto,
    );
    await HomeWidget.saveWidgetData<bool>(
      WidgetFamily.zekr.autoThemeDataKey,
      zekrIsAuto,
    );
    await HomeWidget.saveWidgetData<bool>(
      'widget_is_auto_theme',
      prayerIsAuto,
    );

    Future<void> renderPrayerSet({
      required bool darkVariant,
      required String suffix,
      required bool writeLegacyAliases,
    }) async {
      for (final bucket in const [
        WidgetSizeBucket.s1x1,
        WidgetSizeBucket.s2x2,
        WidgetSizeBucket.s4x2,
        WidgetSizeBucket.s4x4,
      ]) {
        try {
          final key = 'prayer_img_${bucket.keySuffix}$suffix';
          await HomeWidget.renderFlutterWidget(
            ResponsivePrayerWidgetDesign(
              bucket: bucket,
              themeId: prayerCfg.themeId,
              styleId: prayerCfg.styleId,
              systemDark: darkVariant,
              fullBleed: true,
              translucent: prayerCfg.translucent,
              phaseGlow: prayerCfg.phaseGlow,
              prayerTimes: prayerTimes,
              nextPrayerName: nextPrayerName,
              nextPrayerTime: nextPrayerTime,
              nextPrayerKey: nextPrayerKey,
              currentPrayerName: currentPrayerName,
              currentPrayerKey: currentPrayerKey,
              currentPrayerTime: currentPrayerTime,
              progress: prayerProgress,
              remainingMinutes: remainingMinutes,
              hijriDate: hijriDateStr,
              locationLabel: locationLabel,
              qiblaDegrees: qiblaDegrees,
              iftarTime: iftarTime,
              passedPrayerKeys: passedKeys,
            ),
            logicalSize: bucket.canvasSize,
            pixelRatio: 1.5,
            key: key,
          );
          if (writeLegacyAliases && bucket == WidgetSizeBucket.s4x2) {
            final path = await HomeWidget.getWidgetData<String>(key);
            if (path != null) {
              await HomeWidget.saveWidgetData<String>('prayer_image', path);
            }
          }
          if (writeLegacyAliases && bucket == WidgetSizeBucket.s2x2) {
            final path = await HomeWidget.getWidgetData<String>(key);
            if (path != null) {
              await HomeWidget.saveWidgetData<String>('next_prayer_image', path);
            }
          }
        } catch (e) {
          debugPrint("Error rendering Prayer ${bucket.keySuffix}$suffix: $e");
        }
      }
    }

    Future<void> renderAyahSet({
      required bool darkVariant,
      required String suffix,
      required bool writeLegacyAliases,
    }) async {
      for (final bucket in const [
        WidgetSizeBucket.s2x1,
        WidgetSizeBucket.s2x2,
        WidgetSizeBucket.s4x2,
        WidgetSizeBucket.s4x4,
      ]) {
        try {
          final key = 'ayah_img_${bucket.keySuffix}$suffix';
          await HomeWidget.renderFlutterWidget(
            ResponsiveAyahWidgetDesign(
              bucket: bucket,
              themeId: ayahCfg.themeId,
              styleId: ayahCfg.styleId,
              systemDark: darkVariant,
              fullBleed: true,
              translucent: ayahCfg.translucent,
              phaseGlow: ayahCfg.phaseGlow,
              currentPrayerKey: currentPrayerKey ?? nextPrayerKey,
              ayahText: studyAyahText,
              surahName: studySurahName,
              translationText: studySnippet.translation,
              translationSource: studySnippet.translationSource,
              tafsirText: studySnippet.tafsir,
              tafsirSource: studySnippet.tafsirSource,
              studyMode: ayahCfg.studyMode,
              contentType: "quran",
              fontFamily: ayahCfg.fontFamily,
              fontSizeMultiplier: ayahCfg.fontSizeMultiplier,
              hijriDate: hijriDateStr,
            ),
            logicalSize: bucket.canvasSize,
            pixelRatio: 1.5,
            key: key,
          );
          if (writeLegacyAliases && bucket == WidgetSizeBucket.s4x2) {
            final path = await HomeWidget.getWidgetData<String>(key);
            if (path != null) {
              await HomeWidget.saveWidgetData<String>('ayah_image', path);
            }
          }
          if (writeLegacyAliases && bucket == WidgetSizeBucket.s4x4) {
            final path = await HomeWidget.getWidgetData<String>(key);
            if (path != null) {
              await HomeWidget.saveWidgetData<String>('ayah_study_image', path);
            }
          }
        } catch (e) {
          debugPrint("Error rendering Ayah ${bucket.keySuffix}$suffix: $e");
        }
      }
    }

    Future<void> renderZekrSet({
      required bool darkVariant,
      required String suffix,
      required bool writeLegacyAliases,
    }) async {
      for (final bucket in const [
        WidgetSizeBucket.s1x1,
        WidgetSizeBucket.s2x1,
        WidgetSizeBucket.s2x2,
      ]) {
        try {
          final key = 'zekr_img_${bucket.keySuffix}$suffix';
          await HomeWidget.renderFlutterWidget(
            ResponsiveZekrWidgetDesign(
              bucket: bucket,
              themeId: zekrCfg.themeId,
              styleId: zekrCfg.styleId,
              systemDark: darkVariant,
              fullBleed: true,
              translucent: zekrCfg.translucent,
              phaseGlow: zekrCfg.phaseGlow,
              currentPrayerKey: currentPrayerKey ?? nextPrayerKey,
              zekrText: zekrText,
              translationText: zekrTranslation,
              reference: zekrReference,
              countLabel: zekrCountLabel,
              fontFamily: zekrCfg.fontFamily,
              fontSizeMultiplier: zekrCfg.fontSizeMultiplier,
            ),
            logicalSize: bucket.canvasSize,
            pixelRatio: 1.5,
            key: key,
          );
          if (writeLegacyAliases && bucket == WidgetSizeBucket.s2x1) {
            final path = await HomeWidget.getWidgetData<String>(key);
            if (path != null) {
              await HomeWidget.saveWidgetData<String>('word_image', path);
            }
          }
        } catch (e) {
          debugPrint("Error rendering Zekr ${bucket.keySuffix}$suffix: $e");
        }
      }
    }

    debugPrint(
      "Rendering independent widget families (prayerAuto=$prayerIsAuto, ayahAuto=$ayahIsAuto, zekrAuto=$zekrIsAuto)...",
    );

    if (prayerIsAuto) {
      await renderPrayerSet(darkVariant: false, suffix: "_light", writeLegacyAliases: true);
      await renderPrayerSet(darkVariant: true, suffix: "_dark", writeLegacyAliases: false);
    } else {
      await renderPrayerSet(
        darkVariant: WidgetDesignTokens.themeById(prayerCfg.themeId).isDark,
        suffix: "",
        writeLegacyAliases: true,
      );
    }

    if (ayahIsAuto) {
      await renderAyahSet(darkVariant: false, suffix: "_light", writeLegacyAliases: true);
      await renderAyahSet(darkVariant: true, suffix: "_dark", writeLegacyAliases: false);
    } else {
      await renderAyahSet(
        darkVariant: WidgetDesignTokens.themeById(ayahCfg.themeId).isDark,
        suffix: "",
        writeLegacyAliases: true,
      );
    }

    if (zekrIsAuto) {
      await renderZekrSet(darkVariant: false, suffix: "_light", writeLegacyAliases: true);
      await renderZekrSet(darkVariant: true, suffix: "_dark", writeLegacyAliases: false);
    } else {
      await renderZekrSet(
        darkVariant: WidgetDesignTokens.themeById(zekrCfg.themeId).isDark,
        suffix: "",
        writeLegacyAliases: true,
      );
    }

    await Future.wait([
      HomeWidget.updateWidget(
        name: androidWidgetName,
        androidName: androidWidgetName,
        qualifiedAndroidName: 'com.readapp.quran.$androidWidgetName',
      ),
      HomeWidget.updateWidget(
        name: androidStudyWidgetName,
        androidName: androidStudyWidgetName,
        qualifiedAndroidName: 'com.readapp.quran.$androidStudyWidgetName',
      ),
      HomeWidget.updateWidget(
        name: androidPrayerWidgetName,
        androidName: androidPrayerWidgetName,
        qualifiedAndroidName: 'com.readapp.quran.$androidPrayerWidgetName',
      ),
      HomeWidget.updateWidget(
        name: androidNextPrayerWidgetName,
        androidName: androidNextPrayerWidgetName,
        qualifiedAndroidName: 'com.readapp.quran.$androidNextPrayerWidgetName',
      ),
      HomeWidget.updateWidget(
        name: androidWordWidgetName,
        androidName: androidWordWidgetName,
        qualifiedAndroidName: 'com.readapp.quran.$androidWordWidgetName',
      ),
    ]);
  }

  static String _preventOrphanFirstWord(String text) {
    if (text.isEmpty) return text;
    final firstSpaceIndex = text.indexOf(' ');
    if (firstSpaceIndex != -1 && firstSpaceIndex <= 10) {
      return text.replaceFirst(' ', '\u00A0');
    }
    return text;
  }

  static String _toArabicDigits(String number) {
    const arabics = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    final buffer = StringBuffer();
    for (final ch in number.split('')) {
      final digit = int.tryParse(ch);
      if (digit == null) {
        buffer.write(ch);
      } else {
        buffer.write(arabics[digit]);
      }
    }
    return buffer.toString();
  }
}
