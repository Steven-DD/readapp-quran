// Extracts distinct hardcoded literals (Arabic/likely-UI English) with counts
// and file lists, to drive the l10n migration.
// Usage: dart run tools/literal_extract.dart
import "dart:convert";
import "dart:io";

void main() {
  final Map<String, int> counts = {};
  final Map<String, Set<String>> files = {};

  for (final entity in Directory("lib").listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith(".dart")) continue;
    final String normPath = entity.path.replaceAll("\\", "/");
    if (normPath.contains("/l10n/")) continue; // skip generated l10n
    if (normPath.endsWith("ui_l10n.dart")) continue;
    final List<String> lines = entity.readAsLinesSync();
    final RegExp lit = RegExp(r"""['"]([^'"\n]*[\u0600-\u06FF][^'"\n]*)['"]""");
    for (int i = 0; i < lines.length; i++) {
      if (lines[i].contains("UiL10n.")) continue;
      for (final RegExpMatch m in lit.allMatches(lines[i])) {
        final String s = m.group(1)!;
        if (s.trim().isEmpty) continue;
        counts[s] = (counts[s] ?? 0) + 1;
        files.putIfAbsent(s, () => {}).add(normPath);
      }
    }
  }

  final List<String> keys = counts.keys.toList()
    ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
  final StringBuffer out = StringBuffer();
  for (final k in keys) {
    out.writeln(
      "${counts[k]}\t${jsonEncode(k)}\t${files[k]!.length}files",
    );
  }
  File("literals_distinct.txt").writeAsStringSync(out.toString());
  stderr.writeln("distinct literals: ${keys.length}");
  stderr.writeln("total occurrences: ${counts.values.fold(0, (a, b) => a + b)}");
}
