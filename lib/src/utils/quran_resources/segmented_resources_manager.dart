import "dart:convert";

import "package:al_furkan/l10n/app_localizations.dart";
import "package:al_furkan/src/api/apis_urls.dart";
import "package:al_furkan/src/core/audio/cubit/segmented_quran_reciter_cubit.dart";
import "package:al_furkan/src/core/audio/model/recitation_info_model.dart";
import "package:al_furkan/src/core/audio/resources/recitations.dart";
import "package:al_furkan/src/utils/encode_decode.dart";
import "package:al_furkan/src/screen/setup/cubit/resources_progress_cubit_cubit.dart";
import "package:dio/dio.dart" as dio;
import "package:flutter/cupertino.dart";
import "package:flutter/foundation.dart";
import "package:flutter/services.dart" show rootBundle;
import "package:flutter_bloc/flutter_bloc.dart";
import "package:hive_ce_flutter/hive_flutter.dart";

class SegmentedResourcesManager {
  static final String _selectedBox = "selected_segmented_recitation_box";
  static final String _allBoxKey = "segmented_recitation_boxes";
  static final String _metaKey = "meta_data";
  static Box? _segmentsBox;

  /// Reciter segment datasets bundled inside the APK (base64+bzip2 text).
  /// Keyed by the same relative URL the online catalog uses, so
  /// downloadResources can install them without any network access.
  static const Map<String, String> bundledSegments = {
    "audio/audio_with_segments_compressed/ayah-recitation-abdul-basit-abdul-samad-murattal-hafs-950.json.txt":
        "assets/wahy/preinstalled/segments_abdul_basit_murattal.json.txt",
  };

  /// The reciter whose dataset is bundled — must match the recitations.dart
  /// entry (AudioBundleService extracts the audio files for this reciter).
  static const String bundledReciterName = "Abdul Basit Abdus Samad";
  static const String bundledReciterStyle = "Murattal";
  static const String bundledSegmentsUrl =
      "audio/audio_with_segments_compressed/ayah-recitation-abdul-basit-abdul-samad-murattal-hafs-950.json.txt";

  static String? bundledAssetFor(String url) => bundledSegments[url];

  static Future<void> init() async {
    try {
      if (!Hive.isBoxOpen("user")) {
        await Hive.openBox("user").timeout(const Duration(seconds: 5));
      }
      final String? selectedBox = getSelectedDataBoxName();
      if (selectedBox != null) {
        debugPrint("📦 Opening segments box: $selectedBox");
        await changeSelectedBox(
          selectedBox,
        ).timeout(const Duration(seconds: 8));
        // Invalidate cache so lookups that previously failed can now succeed.
        invalidateCache();
        debugPrint("✅ Segments box opened successfully: $_segmentsBox");
      } else {
        debugPrint("⚠️ No selected segments box found in user preferences");
      }
    } catch (e) {
      debugPrint("❌ Error initializing SegmentedResourcesManager: $e");
      // If the box failed to open, ensure _segmentsBox stays null
      // so getAyahSegments() doesn't use a broken box.
      _segmentsBox = null;
    }
  }

  static Map segmentsCache = {};

  /// Clear the cache so future lookups retry from the box.
  static void invalidateCache() {
    segmentsCache.clear();
  }

  static int _boxNotOpenLogSuppression = 0;

  static List? getAyahSegments(String ayahKey) {
    if (_segmentsBox == null || _segmentsBox?.isOpen == false) {
      // Box not ready yet — do NOT cache -1, so we retry next time.
      // Throttle log to avoid spamming (only log once every 50 calls).
      _boxNotOpenLogSuppression++;
      if (_boxNotOpenLogSuppression == 1 ||
          _boxNotOpenLogSuppression % 50 == 0) {
        debugPrint(
          "⚠️ Segments box is not open for ayahKey: $ayahKey (call #$_boxNotOpenLogSuppression)",
        );
      }
      return null;
    }
    _boxNotOpenLogSuppression = 0; // Reset when box is open

    final cached = segmentsCache[ayahKey];
    if (cached != null) {
      if (cached == -1) return null;
      // cached is a Map — extract segments from it.
      try {
        return List<List>.from(cached["segments"]);
      } catch (e) {
        debugPrint("❌ Error parsing cached segments for $ayahKey: $e");
        return null;
      }
    }

    // Read from box and cache the raw Map (not the parsed list).
    final Map? audioTimeStamp = _segmentsBox?.get(ayahKey, defaultValue: null);

    if (audioTimeStamp != null) {
      segmentsCache[ayahKey] = audioTimeStamp;
      try {
        final segments = List<List>.from(audioTimeStamp["segments"]);
        debugPrint("✅ Found ${segments.length} segments for $ayahKey");
        return segments;
      } catch (e) {
        debugPrint("❌ Error parsing segments for $ayahKey: $e");
        return null;
      }
    } else {
      // Only cache -1 when the box IS open and the key is genuinely missing.
      segmentsCache[ayahKey] = -1;
      debugPrint("⚠️ No segments found for $ayahKey");
      return null;
    }
  }

  static ReciterInfoModel? getOpenSegmentsReciter() {
    final String? metaData = _segmentsBox?.get(_metaKey, defaultValue: null);
    if (metaData == null) return null;
    return ReciterInfoModel.fromJson(_segmentsBox!.get(_metaKey));
  }

  static Future<void> closeAllBoxes() async {
    final List<String> boxesNames = getDownloadedBoxesNames();
    for (String boxName in boxesNames) {
      if (Hive.isBoxOpen(boxName)) {
        await Hive.box(boxName).close();
      }
    }
  }

  static String? getSelectedDataBoxName() {
    return Hive.box("user").get(_selectedBox, defaultValue: null);
  }

  static Future<void> saveSelectedBox(String boxName) async {
    await Hive.box("user").put(_selectedBox, boxName);
  }

  static List<String> getDownloadedBoxesNames() {
    return List<String>.from(
      Hive.box("user").get(_allBoxKey, defaultValue: []),
    );
  }

  static Future<void> changeSelectedBox(String toOpenBox) async {
    // close all opened boxes (with timeout safety)
    final List<String> boxesNames = getDownloadedBoxesNames();
    for (String boxName in boxesNames) {
      if (Hive.isBoxOpen(boxName)) {
        try {
          await Hive.box(boxName).close().timeout(const Duration(seconds: 3));
        } catch (e) {
          debugPrint("⚠️ Timeout/error closing box $boxName: $e");
        }
      }
    }
    // save selected box to user DB
    saveSelectedBox(toOpenBox);
    // open selected box (with timeout safety)
    try {
      _segmentsBox = await Hive.openBox(
        toOpenBox,
      ).timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint("❌ Failed to open segments box $toOpenBox: $e");
      _segmentsBox = null;
      rethrow;
    }
  }

  static Future<bool> downloadResources(
    BuildContext context,
    String url,
  ) async {
    if (await isAlreadyDownloaded(url)) {
      return true;
    }

    final String? bundledAsset = bundledAssetFor(url);
    if (bundledAsset != null) {
      return _installBundledSegments(context, url, bundledAsset);
    }

    // ignore: use_build_context_synchronously
    final AppLocalizations appLocalizations = AppLocalizations.of(context);
    final fullUrl = ApisUrls.base + url;
    final response = await dio.Dio().get(fullUrl);
    final String boxName = praseStringToBoxName(fullUrl);
    if (response.statusCode == 200) {
      _segmentsBox = await Hive.openBox(boxName);
      // ignore: use_build_context_synchronously
      context.read<ResourcesProgressCubit>().updateProgress(
        null,
        appLocalizations.processingSegmentedQuranRecitation,
      );
      final Map segmentsInfo = await compute(
        (message) => jsonDecode(decodeBZip2String(message)),
        response.data,
      );

      for (final ayahKey in segmentsInfo.keys) {
        await _segmentsBox!.put(ayahKey, segmentsInfo[ayahKey]);
      }
      await _segmentsBox?.put(
        _metaKey,
        // ignore: use_build_context_synchronously
        context.read<SegmentedQuranReciterCubit>().state.toJson(),
      );
      await changeSelectedBox(praseStringToBoxName(url));
      return true;
    } else {
      return false;
    }
  }

  /// Installs a bundled segment dataset (base64+bzip2 asset) into the box the
  /// online download would have produced, without touching the network.
  static Future<bool> _installBundledSegments(
    BuildContext context,
    String url,
    String assetPath,
  ) async {
    try {
      // ignore: use_build_context_synchronously
      context.read<ResourcesProgressCubit>().updateProgress(
        null,
        AppLocalizations.of(context).processingSegmentedQuranRecitation,
      );
      return await installBundledSegments(url, assetPath);
    } catch (e) {
      debugPrint("❌ Failed to install bundled segments: $e");
      return false;
    }
  }

  /// Context-free bundled install (also used by the silent first-launch
  /// seeder). The meta entry written here matches the reciter whose dataset
  /// is bundled (see AudioBundleService).
  static Future<bool> installBundledSegments(
    String url, [
    String? assetPathOverride,
  ]) async {
    try {
      final String assetPath = assetPathOverride ?? bundledAssetFor(url) ?? "";
      if (assetPath.isEmpty) return false;
      final String boxName = praseStringToBoxName(url);
      _segmentsBox = await Hive.openBox(boxName);
      final String raw = await rootBundle.loadString(assetPath);
      final Map segmentsInfo = await compute(
        (message) => jsonDecode(decodeBZip2String(message)),
        raw,
      );
      for (final ayahKey in segmentsInfo.keys) {
        await _segmentsBox!.put(ayahKey, segmentsInfo[ayahKey]);
      }
      // Meta: reuse whatever the silent caller stored, else the bundled
      // reciter's model from the recitations catalog.
      final String? existingMeta =
          await _segmentsBox!.get(_metaKey, defaultValue: null) as String?;
      await _segmentsBox?.put(_metaKey, existingMeta ?? _bundledReciterMeta());
      await _registerDownloadedBox(boxName);
      await changeSelectedBox(boxName);
      return true;
    } catch (e) {
      debugPrint("❌ Failed to install bundled segments: $e");
      return false;
    }
  }

  static String _bundledReciterMeta() {
    final ReciterInfoModel reciter = recitationsInfoList
        .map((e) => ReciterInfoModel.fromMap(e))
        .firstWhere(
          (r) =>
              r.name == bundledReciterName &&
              (r.style ?? "") == bundledReciterStyle,
        );
    return reciter.toJson();
  }

  static Future<void> _registerDownloadedBox(String boxName) async {
    final List<String> boxes = getDownloadedBoxesNames();
    if (!boxes.contains(boxName)) {
      boxes.add(boxName);
      await Hive.box("user").put(_allBoxKey, boxes);
    }
  }

  static Future<bool> isAlreadyDownloaded(String url) async {
    return await Hive.boxExists(praseStringToBoxName(url));
  }

  static String praseStringToBoxName(String url) {
    final Uri uri = Uri.parse(url);
    final String boxName = uri.pathSegments.last.replaceAll(
      RegExp(r"[^a-zA-Z0-9]"),
      "_",
    );
    return boxName.isNotEmpty
        ? boxName
        : "default_box_name"; // Fallback if parsing fails or result is empty
  }
}
