import "dart:convert";

import "package:al_furkan/src/resources/quran_resources/models/tafsir_book_model.dart";
import "package:al_furkan/src/resources/quran_resources/models/translation_book_model.dart";
import "package:al_furkan/src/utils/encode_decode.dart";
import "package:al_furkan/src/utils/quran_resources/quran_tafsir_function.dart";
import "package:al_furkan/src/utils/quran_resources/quran_translation_function.dart";
import "package:flutter/foundation.dart";
import "package:flutter/services.dart" show rootBundle;
import "package:hive_ce_flutter/hive_flutter.dart";
import "package:shared_preferences/shared_preferences.dart";

/// Translation/tafsir books bundled inside the APK. They are unpacked into
/// their Hive boxes on first launch so reading works with zero network
/// access; the online catalogs stay untouched.
///
/// IMPORTANT: bundled models reuse the EXACT identities (file_name/fullPath)
/// of the corresponding online catalog entries, so "downloaded" state, the
/// reading panels and the resource screens all resolve to the same book.
/// Only the DATA source differs (bundled asset instead of backend download).
class PreinstalledTranslations {
  static const String _tafsirAssetDir = "assets/wahy/preinstalled";
  static const String _identityMigrationFlag =
      "preinstalled_identity_migration_v1";
  static const String _zhTafsirDefaultFlag =
      "preinstalled_zh_tafsir_default_v2";
  static const String _zhTafsirAssetVersionKey =
      "preinstalled_zh_tafsir_asset_version";
  static const int _zhTafsirAssetVersion = 2;

  /// Bundled Ma Jian (Madinah-reviewed) translation. Identity = the catalog
  /// entry "马坚译本（简体）"; the actual content served is the user's
  /// authoritative Madinah-reviewed dataset.
  static final TranslationBookModel zhTranslation = TranslationBookModel(
    language: "Chinese",
    name: "马坚译本（麦地那校审版）",
    fileName: "Chinese_Translation_(Simplified)_-_Ma_Jain.simple.json.txt",
    score: 100.0,
    type: TranslationResourcesType.simple,
    fullPath: zhTranslationFullPath,
  );

  static const String zhTranslationFullPath =
      "quranic_universal_library/translation/compressed_translation_simple/Chinese/Chinese_Translation_(Simplified)_-_Ma_Jain.simple.json.txt";
  static const String zhTafsirFullPath =
      "quranic_universal_library/compressed_tafsir/Chinese/Abridged_Explanation_of_the_Quran.json.txt";
  static const String saadiCatalogFullPath =
      "quranic_universal_library/compressed_tafsir/Arabic/Tafseer_Al_Saddi.json.txt";

  static const String _zhTranslationAsset =
      "assets/preinstalled_translations/Chinese_Madinah_Reviewed_MaJian.simple.json";

  /// Bundled tafsir models live in QuranTafsirFunction (catalog identities).
  static TafsirBookModel get zhTafsir => QuranTafsirFunction.zhTafsir;
  static TafsirBookModel get defaultSaadiTafsir =>
      QuranTafsirFunction.defaultSaadiTafsir;

  static List<TranslationBookModel> get books => [zhTranslation];

  static bool contains(TranslationBookModel book) =>
      books.any((b) => b.fullPath == book.fullPath);

  /// Returns the bundled translation book for [language], if any. Used by the
  /// setup wizard to substitute the online catalog entry.
  static TranslationBookModel? bookForLanguage(String language) {
    for (final TranslationBookModel book in books) {
      if (book.language.toLowerCase() == language.toLowerCase()) return book;
    }
    return null;
  }

  /// Returns a bundled tafsir equivalent to the requested online book:
  /// Chinese -> bundled Chinese tafsir. Arabic Saadi is downloaded on demand
  /// from Hugging Face mirrors in slim builds.
  static TafsirBookModel? substituteTafsir(TafsirBookModel requested) {
    if (requested.language.toLowerCase() == "chinese") return zhTafsir;
    return null;
  }

  /// One-time migration: pre-v1.3.1 builds registered bundled books under
  /// synthetic fullPaths ("preinstalled/...", "bundled/..."). Rewrite those
  /// registry entries to the catalog identities and drop the orphan box.
  static Future<void> _migrateIdentities() async {
    final userBox = Hive.box("user");
    if (userBox.get(_identityMigrationFlag, defaultValue: false) == true) {
      return;
    }

    const Map<String, String> translationPathFixes = {
      "preinstalled/Chinese_Madinah_Reviewed_MaJian.simple.json":
          zhTranslationFullPath,
    };
    const Map<String, String> tafsirPathFixes = {
      "preinstalled/Chinese/Abridged_Explanation_of_the_Quran.json.txt":
          zhTafsirFullPath,
      "bundled/Arabic/Tafsir_Saadi.json": saadiCatalogFullPath,
    };

    Future<void> fixList(String key, Map<String, String> fixes) async {
      final List? raw = userBox.get(key) as List?;
      if (raw == null) return;
      bool changed = false;
      final List fixed = raw.map((entry) {
        if (entry is Map && fixes.containsKey(entry["full_path"] as String?)) {
          changed = true;
          final Map<String, dynamic> copy = Map<String, dynamic>.from(entry);
          copy["full_path"] = fixes[entry["full_path"]]!;
          return copy;
        }
        return entry;
      }).toList();
      if (changed) await userBox.put(key, fixed);
    }

    await fixList(
      QuranTranslationFunction.downloadedTranslationBooks,
      translationPathFixes,
    );
    await fixList(
      QuranTranslationFunction.selectedTranslationListKey,
      translationPathFixes,
    );
    await fixList(
      QuranTafsirFunction.downloadedTafsirBooksKey,
      tafsirPathFixes,
    );
    await fixList(QuranTafsirFunction.selectedTafsirListKey, tafsirPathFixes);

    // Drop the orphan box created under the old synthetic identity.
    const String orphanTranslationBox =
        "translation_Chinese_Chinese_Madinah_Reviewed_MaJian.simple.json";
    if (await Hive.boxExists(orphanTranslationBox)) {
      if (Hive.isBoxOpen(orphanTranslationBox)) {
        await Hive.lazyBox(orphanTranslationBox).close();
      }
      await Hive.deleteBoxFromDisk(orphanTranslationBox);
    }

    await userBox.put(_identityMigrationFlag, true);
  }

  /// One-time migration for Chinese users: if the saved tafsir selection
  /// contains the Saadi default but NOT the Chinese tafsir, put the Chinese
  /// tafsir first (Saadi stays available). Runs once, after the boxes are
  /// installed, so it only upgrades auto-defaults in existing installs.
  static Future<void> _migrateZhTafsirDefault() async {
    final userBox = Hive.box("user");
    if (userBox.get(_zhTafsirDefaultFlag, defaultValue: false) == true) {
      return;
    }
    // Gate on the persisted UI language so other-locale users are unaffected.
    final prefs = await SharedPreferences.getInstance();
    final String langCode = prefs.getString("selectedLanguageCode") ?? "zh";
    if (langCode != "zh") {
      await userBox.put(_zhTafsirDefaultFlag, true);
      return;
    }
    final List? raw =
        userBox.get(QuranTafsirFunction.selectedTafsirListKey) as List?;
    final List<TafsirBookModel> selected = (raw ?? [])
        .map(
          (e) => TafsirBookModel.fromMap(Map<String, dynamic>.from(e as Map)),
        )
        .toList();

    final bool hasZh = selected.any((b) => b.fullPath == zhTafsirFullPath);
    final bool hasSaadi = selected.any(
      (b) =>
          b.fullPath == saadiCatalogFullPath ||
          b.fullPath == "bundled/Arabic/Tafsir_Saadi.json",
    );

    if (!hasZh && (hasSaadi || selected.isEmpty)) {
      final List<TafsirBookModel> updated = [zhTafsir];
      await userBox.put(
        QuranTafsirFunction.selectedTafsirListKey,
        updated.map((e) => e.toMap()).toList(),
      );
      await userBox.put(
        QuranTafsirFunction.downloadedTafsirBooksKey,
        _mergedDownloadedTafsirs(updated),
      );
    }
    await userBox.put(_zhTafsirDefaultFlag, true);
  }

  static List<Map<String, dynamic>> _mergedDownloadedTafsirs(
    List<TafsirBookModel> books,
  ) {
    final List? raw =
        Hive.box("user").get(QuranTafsirFunction.downloadedTafsirBooksKey)
            as List?;
    final List<Map<String, dynamic>> merged = (raw ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    for (final TafsirBookModel b in books) {
      if (!merged.any((m) => m["full_path"] == b.fullPath)) {
        merged.add(b.toMap());
      }
    }
    return merged;
  }

  /// Unpacks each bundled book once. Safe to call on every start: an
  /// existing Hive box means the data is already on disk.
  static Future<void> seed() async {
    if (!Hive.isBoxOpen("user")) {
      await Hive.openBox("user");
    }
    await _migrateIdentities();

    for (final TranslationBookModel book in books) {
      final String boxName = QuranTranslationFunction.getTranslationBoxName(
        translationBook: book,
      );
      if (await Hive.boxExists(boxName)) continue;

      final String raw = await rootBundle.loadString(_zhTranslationAsset);
      final Map<String, dynamic> data = await compute(
        (String message) => jsonDecode(message) as Map<String, dynamic>,
        raw,
      );

      final LazyBox<dynamic> box = await Hive.openLazyBox(boxName);
      try {
        await box.putAll(data);
        await box.put("meta_data", book.toMap());
      } finally {
        if (box.isOpen) await box.close();
      }

      await QuranTranslationFunction.setToListAlreadyDownloaded(book);
      final List<TranslationBookModel>? selection =
          await QuranTranslationFunction.getTranslationSelections();
      if (selection == null || selection.isEmpty) {
        await QuranTranslationFunction.setTranslationSelection(book);
      }
    }

    await ensureTafsirInstalled();
    await _migrateZhTafsirDefault();
  }

  /// Unpacks the bundled Chinese tafsir into its Hive box on first install
  /// or when [_zhTafsirAssetVersion] increases (so upgraded installs pick up
  /// cleaned text without wiping user preferences).
  static Future<void> ensureTafsirInstalled() async {
    final userBox = Hive.box("user");
    final String boxName = QuranTafsirFunction.getTafsirBoxName(
      tafsirBook: zhTafsir,
    );
    final int installedVersion =
        userBox.get(_zhTafsirAssetVersionKey, defaultValue: 0) as int? ?? 0;
    final bool boxExists = await Hive.boxExists(boxName);
    if (boxExists && installedVersion >= _zhTafsirAssetVersion) {
      // Register as downloaded so resource screens treat it as installed.
      await QuranTafsirFunction.setToListAlreadyDownloaded(
        tafsirBook: zhTafsir,
      );
      return;
    }

    final String raw = await rootBundle.loadString(
      "$_tafsirAssetDir/tafsir_zh_abridged.json.txt",
    );
    final Map<String, dynamic> data = await compute(
      (String message) =>
          jsonDecode(decodeBZip2String(message)) as Map<String, dynamic>,
      raw,
    );

    final LazyBox<dynamic> box = await Hive.openLazyBox(boxName);
    try {
      await box.putAll(data);
      await box.put("meta_data", zhTafsir.toMap());
    } finally {
      if (box.isOpen) await box.close();
    }

    await userBox.put(_zhTafsirAssetVersionKey, _zhTafsirAssetVersion);
    await QuranTafsirFunction.setToListAlreadyDownloaded(tafsirBook: zhTafsir);
  }
}
