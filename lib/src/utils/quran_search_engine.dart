import "dart:convert";

import "package:flutter/foundation.dart";
import "package:flutter/services.dart" show rootBundle;
import "package:qcf_quran/qcf_quran.dart" as qcf;

class _IndexedAyah {
  final int surahNumber;
  final int verseNumber;
  final String content;
  final String normalizedText;
  final List<String> tokens;

  const _IndexedAyah({
    required this.surahNumber,
    required this.verseNumber,
    required this.content,
    required this.normalizedText,
    required this.tokens,
  });
}

class _IndexedChineseAyah {
  final int surahNumber;
  final int verseNumber;
  final String content;
  final String translation;
  final String normalizedTranslation;

  const _IndexedChineseAyah({
    required this.surahNumber,
    required this.verseNumber,
    required this.content,
    required this.translation,
    required this.normalizedTranslation,
  });
}

const String _zhTranslationAsset =
    "assets/preinstalled_translations/Chinese_Madinah_Reviewed_MaJian.simple.json";

final RegExp _cjkRegex = RegExp(r"[\u4E00-\u9FFF\u3400-\u4DBF]");
final RegExp _zhKeepRegex = RegExp(r"[^\u4E00-\u9FFF\u3400-\u4DBF0-9a-zA-Z\s]");
final RegExp _htmlTagRegex = RegExp(r"<[^>]+>");
final RegExp _whitespaceRegex = RegExp(r"\s+");

final Map<String, List<Map<String, dynamic>>> _quranSearchCache =
    <String, List<Map<String, dynamic>>>{};

List<_IndexedAyah>? _quranSearchIndex;
Map<String, String>? _arabicByAyahKey;
List<_IndexedChineseAyah>? _chineseSearchIndex;

bool containsChineseQuery(String input) => _cjkRegex.hasMatch(input);

String normalizeChineseSearchQuery(String input) {
  return input
      .replaceAll(_htmlTagRegex, " ")
      .replaceAll(_zhKeepRegex, " ")
      .replaceAll(_whitespaceRegex, " ")
      .trim()
      .toLowerCase();
}

/// Returns true if [rawQuery] is valid to execute a search:
/// - Chinese queries allow single-character words (e.g. "忍", "孝", "光").
/// - Arabic/other queries require at least 2 normalized characters.
bool isSearchableQuranQuery(String rawQuery) {
  final trimmed = rawQuery.trim();
  if (trimmed.isEmpty) return false;
  if (containsChineseQuery(trimmed)) {
    return normalizeChineseSearchQuery(trimmed).isNotEmpty;
  }
  return normalizeQuranSearchQuery(trimmed).length >= 2;
}

String normalizeQuranSearchQuery(String input) {
  var text = qcf.normalise(input);

  // Normalize Uthmani and variant characters to standard Arabic letters
  text = text.replaceAll('\u0671', '\u0627'); // Alef Wasla (ٱ) -> Alef (ا)
  text = text.replaceAll('\u0670', '\u0627'); // Dagger Alef -> Alef (ا)
  text = text.replaceAll('\u0622', '\u0627'); // Alef Madda (آ) -> Alef (ا)
  text = text.replaceAll('\u0623', '\u0627'); // Alef Hamza Above (أ) -> Alef (ا)
  text = text.replaceAll('\u0625', '\u0627'); // Alef Hamza Below (إ) -> Alef (ا)
  text = text.replaceAll('\u0649', '\u064A'); // Alif Maksura (ى) -> Yaa (ي)
  text = text.replaceAll('\u0629', '\u0647'); // Taa Marbuta (ة) -> Haa (ه)
  text = text.replaceAll('\u0624', '\u0648'); // Waw Hamza (ؤ) -> Waw (و)
  text = text.replaceAll('\u0626', '\u064A'); // Yaa Hamza (ئ) -> Yaa (ي)
  text = text.replaceAll('\u0640', '');       // Tatweel (ـ) -> empty

  text = text.replaceAll(RegExp(r"[^\u0621-\u064A0-9\s]"), "");

  return text.replaceAll(_whitespaceRegex, " ").trim().toLowerCase();
}

List<_IndexedAyah> _buildQuranSearchIndex() {
  return qcf.quranText
      .map((entry) {
        final surahNumber = (entry["surah_number"] as num).toInt();
        final verseNumber = (entry["verse_number"] as num).toInt();
        final content = (entry["content"] as String?)?.trim() ?? "";
        final textNormal = normalizeQuranSearchQuery(
          (entry["text_normal"] as String?) ?? content,
        );

        return _IndexedAyah(
          surahNumber: surahNumber,
          verseNumber: verseNumber,
          content: content,
          normalizedText: textNormal,
          tokens: textNormal
              .split(" ")
              .where((token) => token.trim().isNotEmpty)
              .toList(growable: false),
        );
      })
      .toList(growable: false);
}

List<_IndexedAyah> get _indexedAyahs =>
    _quranSearchIndex ??= _buildQuranSearchIndex();

Map<String, String> get _arabicContentMap {
  return _arabicByAyahKey ??= {
    for (final ayah in _indexedAyahs)
      "${ayah.surahNumber}:${ayah.verseNumber}": ayah.content,
  };
}

List<_IndexedChineseAyah> _buildChineseIndexFromRaw(Map<String, dynamic> raw) {
  final arabicMap = _arabicContentMap;
  final list = <_IndexedChineseAyah>[];
  raw.forEach((ayahKey, value) {
    final parts = ayahKey.split(":");
    if (parts.length != 2) return;
    final surahNumber = int.tryParse(parts[0]);
    final verseNumber = int.tryParse(parts[1]);
    if (surahNumber == null || verseNumber == null) return;

    String rawTranslation = "";
    if (value is Map) {
      rawTranslation = (value["t"] ?? value["text"] ?? "").toString();
    } else if (value is String) {
      rawTranslation = value;
    }
    final cleaned = rawTranslation
        .replaceAll(_htmlTagRegex, "")
        .replaceAll(_whitespaceRegex, " ")
        .trim();
    if (cleaned.isEmpty) return;

    list.add(
      _IndexedChineseAyah(
        surahNumber: surahNumber,
        verseNumber: verseNumber,
        content: arabicMap[ayahKey] ?? "",
        translation: cleaned,
        normalizedTranslation: normalizeChineseSearchQuery(cleaned),
      ),
    );
  });

  list.sort((a, b) {
    final sc = a.surahNumber.compareTo(b.surahNumber);
    if (sc != 0) return sc;
    return a.verseNumber.compareTo(b.verseNumber);
  });
  return list;
}

@visibleForTesting
void setChineseSearchIndexForTest(Map<String, String>? entries) {
  _quranSearchCache.clear();
  if (entries == null) {
    _chineseSearchIndex = null;
    return;
  }
  _chineseSearchIndex = _buildChineseIndexFromRaw({
    for (final e in entries.entries) e.key: {"t": e.value},
  });
}

Future<List<_IndexedChineseAyah>> _loadChineseIndex() async {
  final existing = _chineseSearchIndex;
  if (existing != null) return existing;

  try {
    final rawStr = await rootBundle.loadString(_zhTranslationAsset);
    final decoded = jsonDecode(rawStr) as Map<String, dynamic>;
    final built = _buildChineseIndexFromRaw(decoded);
    _chineseSearchIndex = built;
    return built;
  } catch (e) {
    debugPrint("Failed to load Chinese search index: $e");
    return const <_IndexedChineseAyah>[];
  }
}

double _scoreAyahMatch(
  String query,
  List<String> queryTokens,
  _IndexedAyah ayah,
) {
  final text = ayah.normalizedText;
  if (text.isEmpty || queryTokens.isEmpty) return 0;

  double score = 0;
  for (final token in queryTokens) {
    if (!text.contains(token)) return 0;
    score += token.length * 100;
  }

  final exactIndex = text.indexOf(query);
  if (exactIndex >= 0) {
    score += 4000.0 - exactIndex;
  }

  score += ayah.content.length <= 180 ? ayah.content.length * 0.1 : 18.0;
  return score;
}

String _buildSnippet(String content, int maxLength) {
  final trimmed = content.replaceAll(_whitespaceRegex, " ").trim();
  if (trimmed.length <= maxLength) return trimmed;
  return "${trimmed.substring(0, maxLength).trim()}...";
}

Future<List<Map<String, dynamic>>> _searchChineseTranslation(
  String rawQuery, {
  required int limit,
  required bool exactPhrase,
  int? surahId,
}) async {
  final normQuery = normalizeChineseSearchQuery(rawQuery);
  if (normQuery.isEmpty) return const <Map<String, dynamic>>[];

  final cacheKey = "zh::$limit::$exactPhrase::$surahId::$normQuery";
  final cached = _quranSearchCache[cacheKey];
  if (cached != null) return cached;

  final index = await _loadChineseIndex();
  final tokens = normQuery
      .split(" ")
      .where((t) => t.trim().isNotEmpty)
      .toList(growable: false);
  final contiguousQuery = tokens.join("");

  final scored = <Map<String, dynamic>>[];
  for (final entry in index) {
    if (surahId != null && entry.surahNumber != surahId) continue;

    final hay = entry.normalizedTranslation;
    double score = 0;

    if (exactPhrase) {
      final idx = hay.indexOf(normQuery);
      final compactIdx = idx >= 0
          ? idx
          : hay.replaceAll(" ", "").indexOf(contiguousQuery);
      if (compactIdx < 0) continue;
      score = 5000.0 - compactIdx.clamp(0, 4000);
      if (entry.translation.length <= 120) score += 20;
    } else {
      bool allMatched = true;
      int firstPos = 99999;
      for (final token in tokens) {
        final pos = hay.indexOf(token);
        if (pos < 0) {
          allMatched = false;
          break;
        }
        if (pos < firstPos) firstPos = pos;
        score += token.length * 100;
      }
      if (!allMatched) continue;
      if (hay.contains(normQuery)) score += 3000;
      score += (2000 - firstPos.clamp(0, 2000)) * 0.25;
    }

    scored.add({
      "surah_number": entry.surahNumber,
      "verse_number": entry.verseNumber,
      "ayah_key": "${entry.surahNumber}:${entry.verseNumber}",
      "surah_name": qcf.getSurahNameArabic(entry.surahNumber),
      "content": entry.content,
      "translation": entry.translation,
      "snippet": _buildSnippet(entry.translation, 140),
      "match_type": "translation",
      "score": score,
    });
  }

  scored.sort((a, b) {
    final scoreCompare = ((b["score"] as num?) ?? 0).compareTo(
      (a["score"] as num?) ?? 0,
    );
    if (scoreCompare != 0) return scoreCompare;
    final surahCompare = ((a["surah_number"] as num?) ?? 0).compareTo(
      (b["surah_number"] as num?) ?? 0,
    );
    if (surahCompare != 0) return surahCompare;
    return ((a["verse_number"] as num?) ?? 0).compareTo(
      (b["verse_number"] as num?) ?? 0,
    );
  });

  final results = scored.take(limit).toList(growable: false);
  _quranSearchCache[cacheKey] = results;
  return results;
}

Future<List<Map<String, dynamic>>> searchQuranAyahs(
  String rawQuery, {
  int limit = 120,
  bool exactPhrase = true,
  int? surahId,
}) async {
  if (containsChineseQuery(rawQuery)) {
    return _searchChineseTranslation(
      rawQuery,
      limit: limit,
      exactPhrase: exactPhrase,
      surahId: surahId,
    );
  }

  final query = normalizeQuranSearchQuery(rawQuery);
  if (query.length < 2) return const <Map<String, dynamic>>[];

  final cacheKey = "ar::$limit::$exactPhrase::$surahId::$query";
  final cached = _quranSearchCache[cacheKey];
  if (cached != null) return cached;

  final queryTokens = query
      .split(" ")
      .where((token) => token.trim().isNotEmpty)
      .toList(growable: false);

  RegExp? exactRegex;
  if (exactPhrase) {
    exactRegex = RegExp(r"(^|\s)" + RegExp.escape(query) + r"($|\s)");
  }

  final scored = <Map<String, dynamic>>[];
  for (final ayah in _indexedAyahs) {
    if (surahId != null && ayah.surahNumber != surahId) continue;

    double score = 0;

    if (exactPhrase) {
      if (!exactRegex!.hasMatch(ayah.normalizedText)) continue;
      score = 5000.0 - ayah.normalizedText.indexOf(query);
    } else {
      score = _scoreAyahMatch(query, queryTokens, ayah);
      if (score <= 0) continue;
    }

    scored.add({
      "surah_number": ayah.surahNumber,
      "verse_number": ayah.verseNumber,
      "ayah_key": "${ayah.surahNumber}:${ayah.verseNumber}",
      "surah_name": qcf.getSurahNameArabic(ayah.surahNumber),
      "content": ayah.content,
      "snippet": _buildSnippet(ayah.content, 170),
      "match_type": "arabic",
      "score": score,
    });
  }

  scored.sort((a, b) {
    final scoreCompare = ((b["score"] as num?) ?? 0).compareTo(
      (a["score"] as num?) ?? 0,
    );
    if (scoreCompare != 0) return scoreCompare;

    final surahCompare = ((a["surah_number"] as num?) ?? 0).compareTo(
      (b["surah_number"] as num?) ?? 0,
    );
    if (surahCompare != 0) return surahCompare;

    return ((a["verse_number"] as num?) ?? 0).compareTo(
      (b["verse_number"] as num?) ?? 0,
    );
  });

  final results = scored.take(limit).toList(growable: false);
  _quranSearchCache[cacheKey] = results;
  return results;
}
