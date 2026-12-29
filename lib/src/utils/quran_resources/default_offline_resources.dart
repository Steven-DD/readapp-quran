import "dart:async";
import "dart:convert";

import "package:al_furkan/src/resources/quran_resources/models/tafsir_book_model.dart";
import "package:al_furkan/src/utils/quran_resources/quran_tafsir_function.dart";
import "package:al_furkan/src/utils/quran_resources/word_info_repository.dart";
import "package:archive/archive.dart";
import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:hive_ce_flutter/hive_flutter.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";

class DefaultOfflineResources {
  static const String _installFlagKey = "default_offline_resources_installed_v2";
  static const String _enforceFlagKey =
      "default_offline_resources_enforced_v2";

  static const String _saadiJsonGzAsset = "assets/wahy/saadi.json.gz";
  static const String _saadiJsonAsset = "assets/wahy/json/Tafseer_Al_Saddi.json";

  // Canonical identity lives in QuranTafsirFunction (catalog fullPath) so
  // the bundled box satisfies the online catalog entry. Getter re-evaluates
  // the localized name so a language switch is reflected.
  static TafsirBookModel get defaultTafsirSaadi =>
      QuranTafsirFunction.defaultSaadiTafsir;

  static Future<void> ensureInstalled() async {
    if (!Hive.isBoxOpen("user")) {
      await Hive.openBox("user");
    }

    final userBox = Hive.box("user");

    final tafsirBoxName = QuranTafsirFunction.getTafsirBoxName(
      tafsirBook: defaultTafsirSaadi,
    );

    final bool saadiInstalled = await _ensureBoxHasAyahDataOrReinstall(
      boxName: tafsirBoxName,
      reinstall: _installSaadiTafsir,
    );

    final bool alreadyEnforced =
        userBox.get(_enforceFlagKey, defaultValue: false) == true;
    if (!alreadyEnforced) {
      await userBox.put(_enforceFlagKey, true);
    }

    // Unpack bundled offline word-info datasets (eerab / tasreef / qeraat).
    unawaited(WordInfoRepository.ensureAllBundledInstalled());

    // I'rab data installation removed as it is optional and user will download it later.

    final bool alreadyInstalled =
        userBox.get(_installFlagKey, defaultValue: false) == true;
    if (alreadyInstalled) {
      // Do NOT force-enable a default every start.
      // Only auto-select if the user has no tafsir selected at all AND the key has never been set.
      if (!userBox.containsKey(QuranTafsirFunction.selectedTafsirListKey)) {
        await _selectDefaultTafsirForLocale(saadiInstalled: saadiInstalled);
      }
      return;
    }

    final bool installedNow = saadiInstalled || await _installSaadiTafsir();

    // First install: make sure at least one tafsir is enabled if available locally.
    if (!userBox.containsKey(QuranTafsirFunction.selectedTafsirListKey)) {
      await _selectDefaultTafsirForLocale(saadiInstalled: installedNow);
    }

    await userBox.put(_installFlagKey, true);
  }

  /// Chinese UI defaults to the bundled Chinese tafsir; everything else uses
  /// Saadi when installed locally (otherwise falls back to bundled Chinese tafsir
  /// or leaves selection empty for on-demand HF mirror download).
  static Future<void> _selectDefaultTafsirForLocale({
    required bool saadiInstalled,
  }) async {
    final TafsirBookModel zh = QuranTafsirFunction.zhTafsir;
    final bool zhInstalled = await Hive.boxExists(
      QuranTafsirFunction.getTafsirBoxName(tafsirBook: zh),
    );
    if (UiL10n.zhEnabled && zhInstalled) {
      await QuranTafsirFunction.setTafsirSelection(zh);
      return;
    }
    if (saadiInstalled) {
      await QuranTafsirFunction.setTafsirSelection(defaultTafsirSaadi);
      return;
    }
    if (zhInstalled) {
      await QuranTafsirFunction.setTafsirSelection(zh);
    }
  }

  static Future<bool> _ensureBoxHasAyahDataOrReinstall({
    required String boxName,
    required Future<bool> Function() reinstall,
  }) async {
    final bool exists = await Hive.boxExists(boxName);
    if (!exists) {
      return await reinstall();
    }

    try {
      final box = await Hive.openLazyBox(boxName);
      final v = await box.get("1:1", defaultValue: null);
      if (v != null) return true;
    } catch (_) {
      // Fallthrough to reinstall
    }

    try {
      if (Hive.isBoxOpen(boxName)) {
        await Hive.lazyBox(boxName).close();
      }
      await Hive.deleteBoxFromDisk(boxName);
    } catch (_) {}

    return await reinstall();
  }

  static Future<bool> _installSaadiTafsir() async {
    Map<dynamic, dynamic> data;
    try {
      final ByteData bytes = await rootBundle.load(_saadiJsonGzAsset);
      final raw =
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
      final decoded = GZipDecoder().decodeBytes(raw);
      final jsonString = utf8.decode(decoded);
      data = await compute(_decodeJsonToMap, jsonString);
    } catch (_) {
      try {
        final assetString = await rootBundle.loadString(_saadiJsonAsset);
        data = await compute((message) {
          final rawJson = jsonDecode(message);
          if (rawJson is Map && rawJson.containsKey("tafsir")) {
            final List tafsirList = rawJson["tafsir"];
            final converted = <String, dynamic>{};
            for (int s = 0; s < tafsirList.length; s++) {
              final verses = tafsirList[s] as List;
              for (int v = 0; v < verses.length; v++) {
                converted["${s + 1}:${v + 1}"] = {"text": verses[v]};
              }
            }
            return converted;
          }
          if (rawJson is Map) return rawJson;
          return <String, dynamic>{};
        }, assetString);
      } catch (_) {
        // Slim builds offload Arabic Saadi tafsir to Hugging Face mirrors.
        return false;
      }
    }

    if (data.isEmpty) return false;

    final boxName = QuranTafsirFunction.getTafsirBoxName(
      tafsirBook: defaultTafsirSaadi,
    );
    final LazyBox box = await Hive.openLazyBox(boxName);

    for (final entry in data.entries) {
      await box.put(entry.key.toString(), entry.value);
    }

    await box.put("meta_data", defaultTafsirSaadi.toMap());

    await QuranTafsirFunction.setToListAlreadyDownloaded(
      tafsirBook: defaultTafsirSaadi,
    );

    final userBox = Hive.box("user");
    if (!userBox.containsKey(QuranTafsirFunction.selectedTafsirListKey)) {
      await QuranTafsirFunction.setTafsirSelection(defaultTafsirSaadi);
    }
    return true;
  }

  static Map<dynamic, dynamic> _decodeJsonToMap(String source) {
    final decoded = jsonDecode(source);
    if (decoded is Map) return decoded;
    return {};
  }

}