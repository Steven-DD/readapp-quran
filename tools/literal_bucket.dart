// Buckets literals: UI chrome vs content vs digits/names.
// Usage: dart run tools/literal_bucket.dart
import "dart:convert";
import "dart:io";

final RegExp digitsOnly = RegExp(r"^[\u0660-\u0669\u06F0-\u06F9\s.,:٪\-]+$");

void main() {
  final List<String> lines = File("literals_distinct.txt").readAsLinesSync();
  final List<Map<String, dynamic>> chrome = [];
  final List<Map<String, dynamic>> content = [];
  final List<Map<String, dynamic>> skipped = [];

  for (final line in lines) {
    final parts = line.split("\t");
    if (parts.length < 2) continue;
    final int count = int.parse(parts[0]);
    final String s = jsonDecode(parts[1]) as String;
    if (digitsOnly.hasMatch(s.trim())) {
      skipped.add({"s": s, "c": count});
      continue;
    }
    if (s.length > 45) {
      content.add({"s": s, "c": count});
      continue;
    }
    chrome.add({"s": s, "c": count});
  }

  int sum(List<Map<String, dynamic>> l) => l.fold(0, (a, b) => a + b["c"] as int);

  stderr.writeln("chrome strings: ${chrome.length} (occurrences ${sum(chrome)})");
  stderr.writeln("content>45c: ${content.length} (occurrences ${sum(content)})");
  stderr.writeln("digits-only skipped: ${skipped.length}");

  final StringBuffer out = StringBuffer();
  out.writeln("=== CHROME (${chrome.length}) ===");
  for (final e in chrome) {
    out.writeln("${e["c"]}\t${jsonEncode(e["s"])}");
  }
  out.writeln("=== CONTENT (${content.length}) ===");
  for (final e in content) {
    out.writeln("${e["c"]}\t${jsonEncode(e["s"])}");
  }
  File("literals_bucketed.txt").writeAsStringSync(out.toString());
  stderr.writeln("-> literals_bucketed.txt");
}
