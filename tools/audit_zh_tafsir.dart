// Audits the bundled Chinese tafsir dataset: key format, coverage, value
// structure, punctuation quality.
// Usage: dart run tools/audit_zh_tafsir.dart
import "dart:convert";
import "dart:io";
import "package:archive/archive.dart";

void main(List<String> args) {
  final String path = args.isNotEmpty
      ? args[0]
      : "../downloads/tafsir_zh.json.txt";
  final String raw = File(path).readAsStringSync();
  final String json = utf8.decode(
    BZip2Decoder().decodeBytes(base64.decode(raw)),
  );
  final Map<String, dynamic> data = jsonDecode(json) as Map<String, dynamic>;

  stderr.writeln("total keys: ${data.length}");

  // Key format analysis
  final RegExp ayahKeyRe = RegExp(r"^\d+:\d+$");
  int ayahKeyFormat = 0;
  final Set<String> otherPatterns = {};
  for (final k in data.keys) {
    if (ayahKeyRe.hasMatch(k)) {
      ayahKeyFormat++;
    } else {
      otherPatterns.add(k.length > 30 ? k.substring(0, 30) : k);
    }
  }
  stderr.writeln("ayah-key format (d:d): $ayahKeyFormat");
  stderr.writeln("other key samples: ${otherPatterns.take(5).toList()}");

  // Coverage: count distinct surahs, missing ayahs in surah 1-3
  final Set<int> surahsSeen = {};
  int globalNums = 0;
  for (final k in data.keys) {
    final m = ayahKeyRe.firstMatch(k);
    if (m != null) {
      surahsSeen.add(int.parse(k.split(":")[0]));
    } else if (int.tryParse(k) != null) {
      globalNums++;
    }
  }
  stderr.writeln("distinct surahs: ${surahsSeen.length}");
  stderr.writeln("global-number keys: $globalNums");

  // Value structure samples
  for (final k in ["1:1", "1:2", "2:255", "114:6"]) {
    final v = data[k];
    if (v == null) {
      stderr.writeln("MISSING: $k");
      continue;
    }
    final String s = jsonEncode(v);
    stderr.writeln("$k => ${s.length > 200 ? s.substring(0, 200) : s}");
  }

  // Punctuation scan: look for suspicious sequences in text values
  final Set<String> suspicious = {};
  int scanned = 0;
  for (final v in data.values) {
    String text = "";
    if (v is Map) {
      text = (v["t"] ?? v["text"] ?? "").toString();
    } else if (v is String) {
      text = v;
    } else if (v is List) {
      text = v.join(" ");
    }
    scanned++;
    for (final m in RegExp(r"[×□�]|[\uFFFD]").allMatches(text)) {
      suspicious.add(m.group(0)!);
    }
    // Mixed width punctuation
    if (text.contains(",") || text.contains(";")) {
      suspicious.add("half-width ,/;");
    }
  }
  stderr.writeln("scanned values: $scanned");
  stderr.writeln("suspicious marks: ${suspicious.take(10).toList()}");

  // Print one full text sample
  const sampleKey = "2:255";
  final v = data[sampleKey];
  if (v != null) {
    String text = v is Map
        ? (v["t"] ?? v["text"] ?? "").toString()
        : v.toString();
    if (text.length > 400) text = text.substring(0, 400);
    stdout.writeln("SAMPLE 2:255 >>> $text");
  }
  const k1 = "1:1";
  final v1 = data[k1];
  if (v1 != null) {
    final String text = v1 is Map
        ? (v1["t"] ?? v1["text"] ?? "").toString()
        : v1.toString();
    stdout.writeln("SAMPLE 1:1 >>> $text");
  }
}
