import 'dart:convert';
import 'dart:math';

import 'package:adhan_dart/adhan_dart.dart' hide Prayer;
import 'package:al_furkan/src/resources/quran_resources/meaning_of_surah.dart';
import 'package:al_furkan/src/screen/prayer_time/models/calculation_method_enum.dart';
import 'package:al_furkan/src/screen/prayer_time/models/prayer_enum.dart';
import 'package:al_furkan/src/screen/prayer_time/prayer_time_extensions.dart';
import 'package:al_furkan/src/screen/settings/widgets/ayah_study_widget_design.dart';
import 'package:al_furkan/src/screen/settings/widgets/next_prayer_widget_design.dart';
import 'package:al_furkan/src/screen/settings/widgets/prayer_widget_design.dart';
import 'package:al_furkan/src/screen/settings/widgets/premium_widget_design.dart';
import 'package:al_furkan/src/screen/settings/widgets/zekr_mini_widget_design.dart';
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

      return {
        "times": formattedTimes,
        "timesByKey": timesByKey,
        "next": nextPrayerStr,
        "nextTime": nextTimeStr,
        "nextKey": nextKey,
        "currentName": prayerNames[currentPrayer] ?? prayerNames[Prayer.isha]!,
        "currentTime": formatTime(currentDateTime),
        "progress": progress,
        "remainingMinutes": remainingMinutes,
        "passedKeys": passedKeys,
        "hijriDate": formatHijriDateStatic(),
      };
    } catch (e) {
      debugPrint("Failed to load or parse location for adhan: $e");
      return {};
    }
  }

  static Future<void> updateWidget({bool forceRefresh = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final savedLang = prefs.getString("selectedLanguageCode");
    UiL10n.zhEnabled = savedLang == null ? true : savedLang == "zh";
    await loadMetaSurah();
    await HomeWidget.setAppGroupId(appGroupId);
    final box = Hive.box("user");

    final contentType =
        box.get("widget_content_type", defaultValue: "quran") as String;
    final widgetTheme =
        box.get("widget_theme", defaultValue: "midnight_ocean") as String;
    final widgetStyle =
        box.get("widget_visual_style", defaultValue: "ios_editorial") as String;
    final widgetStudyMode =
        box.get("widget_study_mode", defaultValue: "translation") as String;
    final widgetFontFamily =
        box.get("widget_font_family", defaultValue: "") as String;
    final String widgetPrayerMode =
        box.get("widget_prayer_mode", defaultValue: "all") as String;

    final customSurah = box.get("widget_custom_surah") as int?;
    final customVerse = box.get("widget_custom_verse") as int?;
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

    // Ensure we always have a valid surah/verse for the study widget.
    int? pickSurah() {
      final category =
          box.get("widget_ayah_category", defaultValue: "random") as String;
      if (category != "random" && _categoryAyahs.containsKey(category)) {
        final list = _categoryAyahs[category]!;
        final parts = list[Random().nextInt(list.length)].split(":");
        surah = int.tryParse(parts[0]);
        verse = int.tryParse(parts[1]);
      } else {
        surah = Random().nextInt(114) + 1;
        verse = Random().nextInt(getVerseCount(surah!)) + 1;
      }
      box.put("widget_last_update_time", DateTime.now().toIso8601String());
      return surah;
    }

    String contentText = "";
    String contentReference = "";
    int studySurah;
    int studyVerse;

    if (contentType == "azkar") {
      final azkarCategory =
          box.get("widget_azkar_category", defaultValue: "random") as String;
      final zekrData = await _getRandomZekr(category: azkarCategory);
      if (zekrData != null) {
        contentText = zekrData['text']!;
        final count = zekrData['count']!;
        final countStr = UiL10n.zhEnabled ? count : _toArabicDigits(count);
        contentReference = count != "1"
            ? UiL10n.fmtStatic(
                "{ref} ({count} مرات)",
                {"ref": zekrData['reference']!, "count": countStr},
              )
            : zekrData['reference']!;
      } else {
        contentText = UiL10n.tStatic("سبحان الله وبحمده، سبحان الله العظيم");
        contentReference = UiL10n.tStatic("ذكر عشوائي");
      }

      if (surah == null || verse == null) {
        pickSurah();
      }
      studySurah = surah ?? 55;
      studyVerse = verse ?? 13;
    } else {
      if (surah == null || verse == null) {
        pickSurah();
      }
      studySurah = surah!;
      studyVerse = verse!;
      contentText = formatAyahTextForWidget(
        getVerse(studySurah, studyVerse, verseEndSymbol: false),
      );
      contentReference = buildWidgetSurahName(studySurah, studyVerse);
    }

    final studyAyahText = formatAyahTextForWidget(
      getVerse(studySurah, studyVerse, verseEndSymbol: false),
    );
    final studySurahName = buildWidgetSurahName(studySurah, studyVerse);
    final studySnippet = await loadAyahStudyData(studySurah, studyVerse);
    final hijriDateStr = formatHijriDateStatic();

    await HomeWidget.saveWidgetData<String>('ayah_key', "$studySurah:$studyVerse");

    // Deep Links for all 5 widgets
    final ayahDeepLink =
        'alfurkan://widget?action=jump_to_ayah&surah=$studySurah&verse=$studyVerse';
    if (contentType == "azkar") {
      await HomeWidget.saveWidgetData<String>(
        'ayah_url',
        'alfurkan://widget?action=open_azkar',
      );
      await HomeWidget.saveWidgetData<String>(
        'word_url',
        'alfurkan://widget?action=open_azkar',
      );
    } else {
      await HomeWidget.saveWidgetData<String>('ayah_url', ayahDeepLink);
      await HomeWidget.saveWidgetData<String>('word_url', ayahDeepLink);
    }
    await HomeWidget.saveWidgetData<String>('ayah_study_url', ayahDeepLink);
    await HomeWidget.saveWidgetData<String>(
      'prayer_url',
      'alfurkan://widget?action=open_prayer',
    );
    await HomeWidget.saveWidgetData<String>(
      'next_prayer_url',
      'alfurkan://widget?action=open_prayer',
    );

    // Prayer times calculation (always computed for dedicated NextPrayer widget)
    Map<String, String>? prayerTimes;
    String? nextPrayerName;
    String? nextPrayerTime;
    String? nextPrayerKey;
    String? currentPrayerName;
    String? currentPrayerTime;
    double prayerProgress = 0.0;
    int? remainingMinutes;
    Set<String>? passedKeys;

    final prayerMap = await _calculatePrayerTimes();
    if (prayerMap.isNotEmpty) {
      prayerTimes = prayerMap["times"] as Map<String, String>;
      nextPrayerName = prayerMap["next"] as String?;
      nextPrayerTime = prayerMap["nextTime"] as String?;
      nextPrayerKey = prayerMap["nextKey"] as String?;
      currentPrayerName = prayerMap["currentName"] as String?;
      currentPrayerTime = prayerMap["currentTime"] as String?;
      prayerProgress = (prayerMap["progress"] as double?) ?? 0.0;
      remainingMinutes = prayerMap["remainingMinutes"] as int?;
      passedKeys = prayerMap["passedKeys"] as Set<String>?;
    }

    final bool isDarkTheme = PremiumWidgetDesign.themeById(widgetTheme).isDark;
    final double fontSizeMultiplier =
        (box.get("widget_font_size", defaultValue: 1.0) as num).toDouble();

    debugPrint("Background Fetch: Rendering 5 widget images...");

    // 1. Daily Ayah / Zekr Widget
    try {
      await HomeWidget.renderFlutterWidget(
        PremiumWidgetDesign(
          ayahText: contentText,
          surahName: contentReference,
          themeId: widgetTheme,
          styleId: widgetStyle,
          fontFamily: widgetFontFamily,
          contentType: contentType,
          fontSizeMultiplier: fontSizeMultiplier,
          hijriDate: hijriDateStr,
        ),
        logicalSize: PremiumWidgetDesign.canvasSize,
        pixelRatio: 1.0,
        key: 'ayah_image',
      );
    } catch (e) {
      debugPrint("Error rendering PremiumWidgetDesign: $e");
    }

    // 2. Daily Ayah + Translation / Tafsir Study Widget
    try {
      await HomeWidget.renderFlutterWidget(
        AyahStudyWidgetDesign(
          ayahText: studyAyahText,
          surahName: studySurahName,
          translationText: studySnippet.translation,
          translationSource: studySnippet.translationSource,
          tafsirText: studySnippet.tafsir,
          tafsirSource: studySnippet.tafsirSource,
          studyMode: widgetStudyMode,
          fontFamily: widgetFontFamily,
          themeId: widgetTheme,
          styleId: widgetStyle,
          fontSizeMultiplier: fontSizeMultiplier,
        ),
        logicalSize: AyahStudyWidgetDesign.canvasSize,
        pixelRatio: 1.0,
        key: 'ayah_study_image',
      );
    } catch (e) {
      debugPrint("Error rendering AyahStudyWidgetDesign: $e");
    }

    // 3. Full Prayer Schedule Widget
    try {
      await HomeWidget.renderFlutterWidget(
        PrayerWidgetDesign(
          themeId: widgetTheme,
          styleId: widgetStyle,
          prayerDisplayMode: widgetPrayerMode,
          prayerTimes: prayerTimes,
          nextPrayerName: nextPrayerName,
          nextPrayerTime: nextPrayerTime,
          nextPrayerKey: nextPrayerKey,
          remainingMinutes: remainingMinutes,
          hijriDate: hijriDateStr,
          passedPrayerKeys: passedKeys,
          isDark: isDarkTheme,
        ),
        logicalSize: PrayerWidgetDesign.canvasSize,
        pixelRatio: 1.0,
        key: 'prayer_image',
      );
    } catch (e) {
      debugPrint("Error rendering PrayerWidgetDesign: $e");
    }

    // 4. Compact Next Prayer Square Widget
    try {
      await HomeWidget.renderFlutterWidget(
        NextPrayerWidgetDesign(
          themeId: widgetTheme,
          styleId: widgetStyle,
          nextPrayerName: nextPrayerName,
          nextPrayerTime: nextPrayerTime,
          nextPrayerKey: nextPrayerKey,
          currentPrayerName: currentPrayerName,
          currentPrayerTime: currentPrayerTime,
          progress: prayerProgress,
          remainingMinutes: remainingMinutes,
          hijriDate: hijriDateStr,
        ),
        logicalSize: NextPrayerWidgetDesign.canvasSize,
        pixelRatio: 1.5,
        key: 'next_prayer_image',
      );
    } catch (e) {
      debugPrint("Error rendering NextPrayerWidgetDesign: $e");
    }

    // 5. Mini Zekr / Ayah Widget
    try {
      await HomeWidget.renderFlutterWidget(
        ZekrMiniWidgetDesign(
          zekrText: contentText,
          reference: contentReference,
          fontFamily: widgetFontFamily,
          themeId: widgetTheme,
          styleId: widgetStyle,
          isDark: isDarkTheme,
          fontSizeMultiplier: fontSizeMultiplier,
        ),
        logicalSize: ZekrMiniWidgetDesign.canvasSize,
        pixelRatio: 1.5,
        key: 'word_image',
      );
    } catch (e) {
      debugPrint("Error rendering ZekrMiniWidgetDesign: $e");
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
