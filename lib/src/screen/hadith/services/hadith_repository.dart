import "dart:convert";
import "dart:io";

import "package:al_furkan/src/core/audio/services/hf_audio_mirror.dart";
import "package:al_furkan/src/screen/hadith/models/hadith_models.dart";
import "package:dio/dio.dart";
import "package:flutter/services.dart";
import "package:path/path.dart" as p;
import "package:path_provider/path_provider.dart";

/// Loads bundled starter Hadiths (HadeethEnc.com) and downloads/caches
/// per-category bilingual Hadith packs from `DingAI/readapp-quran-assets`
/// with China-first mirroring (`hf-mirror.com` → `huggingface.co`).
class HadithRepository {
  static const String starterAssetPath = "assets/wahy/json/hadith_starter_zh.json";
  static const String remoteIndexPath = "hadith/zh/index.json";
  static const int _minValidBytes = 128;

  static const List<HadithCategory> defaultCategories = <HadithCategory>[
    HadithCategory(
      id: "1",
      title: "尊贵的《古兰经》及其知识",
      titleAr: "القرآن الكريم وعلومه",
      count: 68,
      file: "hadith/zh/cat_1.json.gz",
    ),
    HadithCategory(
      id: "2",
      title: "圣训及其知识",
      titleAr: "الحديث وعلومه",
      count: 10,
      file: "hadith/zh/cat_2.json.gz",
    ),
    HadithCategory(
      id: "3",
      title: "信仰",
      titleAr: "العقيدة",
      count: 100,
      file: "hadith/zh/cat_3.json.gz",
    ),
    HadithCategory(
      id: "4",
      title: "教法及其基础",
      titleAr: "الفقه وأصوله",
      count: 120,
      file: "hadith/zh/cat_4.json.gz",
    ),
    HadithCategory(
      id: "5",
      title: "尊贵及礼节",
      titleAr: "الفضائل والآداب",
      count: 120,
      file: "hadith/zh/cat_5.json.gz",
    ),
    HadithCategory(
      id: "6",
      title: "宣教与劝善戒恶",
      titleAr: "الدعوة والحسبة",
      count: 97,
      file: "hadith/zh/cat_6.json.gz",
    ),
    HadithCategory(
      id: "7",
      title: "生平和历史",
      titleAr: "السيرة والتاريخ",
      count: 100,
      file: "hadith/zh/cat_7.json.gz",
    ),
  ];

  final Dio _dio;
  List<HadithEntry>? _starterCache;

  HadithRepository({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 10),
                receiveTimeout: const Duration(seconds: 30),
              ),
            );

  /// Ordered mirror URLs (`hf-mirror.com` first, then `huggingface.co`).
  static List<String> candidateUrls(String relPath) {
    final clean = relPath.trim().replaceFirst(RegExp(r"^/+"), "");
    if (clean.isEmpty) return const <String>[];
    return <String>[
      "${HfAudioMirror.mirrorHost}/datasets/${HfAudioMirror.officialDatasetRepo}/resolve/main/$clean",
      "${HfAudioMirror.originHost}/datasets/${HfAudioMirror.officialDatasetRepo}/resolve/main/$clean",
    ];
  }

  Future<Directory> _cacheDir() async {
    final supportDir = await getApplicationSupportDirectory();
    final dir = Directory(p.join(supportDir.path, "hadith_zh"));
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> _categoryFile(String categoryId) async {
    final dir = await _cacheDir();
    final safeId = categoryId.replaceAll(RegExp(r"[^A-Za-z0-9_-]"), "_");
    return File(p.join(dir.path, "cat_$safeId.json.gz"));
  }

  Future<List<HadithEntry>> loadStarterPack() async {
    final existing = _starterCache;
    if (existing != null) return existing;

    final raw = await rootBundle.loadString(starterAssetPath);
    final decoded = json.decode(raw) as Map<String, dynamic>;
    final list = (decoded["data"] as List<dynamic>? ?? const <dynamic>[])
        .map((e) => HadithEntry.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    _starterCache = list;
    return list;
  }

  /// Loads categories from bundled starter metadata immediately, and refreshes
  /// remotely from `hadith/zh/index.json` when reachable.
  Future<List<HadithCategory>> loadCategories({bool allowRemote = false}) async {
    List<HadithCategory> categories = defaultCategories;
    try {
      final raw = await rootBundle.loadString(starterAssetPath);
      final decoded = json.decode(raw) as Map<String, dynamic>;
      final rawCats = decoded["categories"];
      if (rawCats is List && rawCats.isNotEmpty) {
        categories = rawCats
            .map((e) => HadithCategory.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
    } catch (_) {}

    if (!allowRemote) return categories;

    for (final url in candidateUrls(remoteIndexPath)) {
      try {
        final resp = await _dio.get<dynamic>(url);
        if (resp.statusCode == 200) {
          final map = resp.data is String
              ? json.decode(resp.data as String) as Map<String, dynamic>
              : Map<String, dynamic>.from(resp.data as Map);
          final rawCats = map["categories"];
          if (rawCats is List && rawCats.isNotEmpty) {
            return rawCats
                .map((e) => HadithCategory.fromJson(Map<String, dynamic>.from(e as Map)))
                .toList();
          }
        }
      } catch (_) {}
    }
    return categories;
  }

  Future<bool> isCategoryCached(String categoryId) async {
    try {
      final file = await _categoryFile(categoryId);
      return file.existsSync() && file.lengthSync() > _minValidBytes;
    } catch (_) {
      return false;
    }
  }

  Future<List<HadithEntry>> _parseGzipPack(File file) async {
    final gzBytes = await file.readAsBytes();
    final jsonBytes = gzip.decode(gzBytes);
    final decoded = json.decode(utf8.decode(jsonBytes)) as Map<String, dynamic>;
    return (decoded["data"] as List<dynamic>? ?? const <dynamic>[])
        .map((e) => HadithEntry.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// Returns cached category Hadiths if present; otherwise downloads from
  /// `hf-mirror.com` → `huggingface.co`, validates gzip+JSON, and caches.
  Future<List<HadithEntry>> loadCategoryHadiths(HadithCategory category) async {
    final target = await _categoryFile(category.id);
    if (target.existsSync() && target.lengthSync() > _minValidBytes) {
      try {
        return await _parseGzipPack(target);
      } catch (_) {
        try {
          await target.delete();
        } catch (_) {}
      }
    }

    final part = File("${target.path}.part");
    Object? lastErr;

    for (final url in candidateUrls(category.file)) {
      try {
        if (part.existsSync()) await part.delete();
        await _dio.download(url, part.path, deleteOnError: true);
        if (!part.existsSync() || part.lengthSync() <= _minValidBytes) {
          throw const FileSystemException("Downloaded Hadith pack too small");
        }
        // Validate gzip + JSON before replacing cached file
        final parsed = await _parseGzipPack(part);
        if (target.existsSync()) await target.delete();
        await part.rename(target.path);
        return parsed;
      } catch (e) {
        lastErr = e;
        if (part.existsSync()) {
          try {
            await part.delete();
          } catch (_) {}
        }
      }
    }

    throw lastErr ?? StateError("Failed to download Hadith category ${category.id}");
  }

  /// Searches across the bundled starter pack and any locally cached packs.
  Future<List<HadithEntry>> searchLocalHadiths(String query) async {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const <HadithEntry>[];

    final byId = <String, HadithEntry>{};
    for (final item in await loadStarterPack()) {
      byId[item.id] = item;
    }
    try {
      final dir = await _cacheDir();
      if (dir.existsSync()) {
        for (final entity in dir.listSync()) {
          if (entity is File && entity.path.endsWith(".json.gz")) {
            try {
              for (final item in await _parseGzipPack(entity)) {
                byId[item.id] = item;
              }
            } catch (_) {}
          }
        }
      }
    } catch (_) {}

    return byId.values.where((e) {
      return e.title.toLowerCase().contains(q) ||
          e.hadeeth.toLowerCase().contains(q) ||
          e.hadeethAr.toLowerCase().contains(q) ||
          e.attribution.toLowerCase().contains(q) ||
          e.explanation.toLowerCase().contains(q);
    }).toList();
  }
}
