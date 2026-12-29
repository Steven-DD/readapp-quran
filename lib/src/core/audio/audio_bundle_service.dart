import "dart:io";

import "package:al_furkan/main.dart";
import "package:al_furkan/src/core/audio/model/recitation_info_model.dart";
import "package:al_furkan/src/core/audio/resources/recitations.dart";
import "package:al_furkan/src/core/audio/services/offline_audio_service.dart";
import "package:al_furkan/src/resources/quran_resources/quran_ayah_count.dart";
import "package:al_furkan/src/utils/quran_resources/segmented_resources_manager.dart";
import "package:archive/archive.dart";
import "package:flutter/foundation.dart";
import "package:flutter/services.dart" show rootBundle;
import "package:hive_ce_flutter/hive_flutter.dart";
import "package:path/path.dart" as p;

/// Unpacks the full Murattal recitation bundled in the APK
/// (assets/audio_bundled/SSS.zip, one zip per surah, mp3 entries stored
/// uncompressed) into the offline audio storage. After extraction the
/// reciter behaves exactly like a fully user-downloaded one: word-by-word
/// playback works offline, download manager shows every surah complete.
class AudioBundleService {
  AudioBundleService._();

  static const String _flagKey = "audio_bundle_seed_done_v1";
  static const String _assetDir = "assets/audio_bundled";

  /// Must match the recitations.dart entry the bundled segments dataset
  /// (abdul-basit-abdul-samad-murattal-hafs-950) was built for.
  static const String reciterName =
      SegmentedResourcesManager.bundledReciterName;
  static const String reciterStyle =
      SegmentedResourcesManager.bundledReciterStyle;

  static bool _running = false;

  static Future<void> ensureExtracted() async {
    if (_running) return;
    if (applicationDataPath == null) return;
    if (!Hive.isBoxOpen("user")) return;
    final userBox = Hive.box("user");
    if (userBox.get(_flagKey, defaultValue: false) == true) return;

    _running = true;
    try {
      // Standard slim builds omit assets/audio_bundled/ and fetch on demand
      // from Hugging Face mirrors. Probe the first archive once to skip quietly.
      try {
        await rootBundle.load("$_assetDir/001.zip");
      } catch (_) {
        await userBox.put(_flagKey, true);
        debugPrint("ℹ️ Audio bundle not packaged in this build; using on-demand HF mirrors.");
        return;
      }

      final ReciterInfoModel reciter = recitationsInfoList
          .map((e) => ReciterInfoModel.fromMap(e))
          .firstWhere(
            (r) => r.name == reciterName && (r.style ?? "") == reciterStyle,
          );

      int done = 0;
      for (int surah = 1; surah <= 114; surah++) {
        final int ayahCount = quranAyahCount[surah - 1];
        final String dir = OfflineAudioService.surahDirFor(reciter, surah);

        // Idempotent per surah: skip when the files are already in place
        // (also honours user deletions only via the done-flag below).
        if (await _surahComplete(dir, ayahCount)) {
          done++;
          continue;
        }

        final String assetPath =
            "$_assetDir/${surah.toString().padLeft(3, '0')}.zip";
        try {
          final ByteData bytes = await rootBundle.load(assetPath);
          final Uint8List zipBytes = bytes.buffer.asUint8List(
            bytes.offsetInBytes,
            bytes.lengthInBytes,
          );
          await compute(_extractZipIsolate, (zipBytes, dir, ayahCount));
          done++;
          debugPrint("📦 Audio bundle: surah $surah extracted ($done/114)");
        } catch (e) {
          debugPrint("❌ Audio bundle: failed to extract surah $surah: $e");
        }
      }

      await userBox.put(_flagKey, true);
      debugPrint("✅ Audio bundle extraction complete ($done/114 surahs)");

      // Also install the bundled word-segment dataset for this reciter so
      // word-by-word highlighting works offline.
      try {
        await SegmentedResourcesManager.installBundledSegments(
          SegmentedResourcesManager.bundledSegmentsUrl,
        );
      } catch (e) {
        debugPrint("ℹ️ Bundled segments install skipped: $e");
      }
    } catch (e) {
      debugPrint("❌ Audio bundle extraction failed: $e");
    } finally {
      _running = false;
    }
  }

  static Future<bool> _surahComplete(String dir, int expectedAyahs) async {
    final Directory d = Directory(dir);
    if (!await d.exists()) return false;
    int mp3 = 0;
    await for (final entity in d.list()) {
      if (entity is File && entity.path.endsWith(".mp3")) mp3++;
    }
    return mp3 >= expectedAyahs;
  }
}

/// Isolate entry: decode the zip (mp3 entries are stored uncompressed) and
/// write each ayah file into the target surah directory.
void _extractZipIsolate((Uint8List, String, int) message) {
  final (Uint8List zipBytes, String targetDir, int expectedAyahs) = message;
  final Archive archive = ZipDecoder().decodeBytes(zipBytes);

  final Directory dir = Directory(targetDir);
  if (!dir.existsSync()) dir.createSync(recursive: true);

  for (final ArchiveFile file in archive) {
    if (file.isFile) {
      final String name = p.basename(file.name);
      final File out = File(p.join(targetDir, name));
      out.writeAsBytesSync(file.content as List<int>);
    }
  }
  debugPrint("📦 extracted ${archive.length} files (expected $expectedAyahs)");
}
