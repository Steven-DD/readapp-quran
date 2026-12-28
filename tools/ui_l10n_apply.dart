// Applies UiL10n.t(context, '...') wrapping to mapped hardcoded literals.
// v2: quote-type-aware matching (handles inner quotes like hadith "..." text),
// content kept verbatim in its original quote type; interpolated literals are
// recorded for manual follow-up. Drops `const ` on modified lines.
// Usage: dart run tools/ui_l10n_apply.dart
import "dart:convert";
import "dart:io";

final RegExp arabicRe = RegExp(r"[\u0600-\u06FF]");
// Content: escaped pairs or chars that are not the closing quote.
final RegExp singleRe = RegExp(r"""'((?:[^'\n\\]|\\.)*)'""");
final RegExp doubleRe = RegExp(r'''"((?:[^"\n\\]|\\.)*)"''');
final RegExp unescapedDollar = RegExp(r"(?<!\\)\$");

bool hasArabic(String s) => arabicRe.hasMatch(s);

Map<String, String> loadTable() {
  final Map<String, String> table = {};
  final Directory dir = Directory("tools/ui_l10n_zh");
  final List<File> parts =
      dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith(".tsv"))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  for (final File part in parts) {
    for (final String line in part.readAsLinesSync()) {
      if (line.trim().isEmpty || line.startsWith("#")) continue;
      final int tab = line.indexOf("\t");
      if (tab <= 0) continue;
      // Normalize literal \n escapes in TSV keys to real newlines so they
      // match the runtime (compiled) string values.
      final String key = line.substring(0, tab).replaceAll("\\n", "\n");
      table[key] = line.substring(tab + 1);
    }
  }
  return table;
}

void main() {
  final Map<String, String> table = loadTable();
  final List<Map<String, dynamic>> manual = [];
  int filesChanged = 0;
  int replaced = 0;

  for (final entity in Directory("lib").listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith(".dart")) continue;
    final String p = entity.path.replaceAll("\\", "/");
    if (p.contains("/l10n/") || p.endsWith("ui_l10n.dart")) continue;

    final List<String> lines = entity.readAsLinesSync();
    bool touched = false;

    for (int i = 0; i < lines.length; i++) {
      String line = lines[i];
      if (!hasArabic(line)) continue;
      if (line.trimLeft().startsWith("import ")) continue;
      if (line.contains("UiL10n.") || line.contains("UiL10n.t(")) continue;
      // Manual opt-out marker: add // ui_l10n:skip to protect a line.
      if (line.contains("ui_l10n:skip")) continue;
      // Positions where wrapping is illegal or has already proven to break
      // the build: enum value declarations and constructor default values
      // must stay compile-time constants.
      if (RegExp(r"^\s*[a-z]\w*\(UiL10n\.").hasMatch(line)) continue;
      if (RegExp(r"this\.\w+\s*=\s*UiL10n").hasMatch(line)) continue;

      bool lineChanged = false;

      // Process double-quoted first, then single-quoted, each right-to-left.
      for (final RegExp re in [doubleRe, singleRe]) {
        final List<RegExpMatch> matches = re
            .allMatches(line)
            .toList()
            .reversed
            .toList();
        for (final RegExpMatch m in matches) {
          final String content = m.group(1)!;
          if (!hasArabic(content)) continue;
          final String plain = content.replaceAll(RegExp(r"\\."), "");
          if (!table.containsKey(plain)) continue;
          if (unescapedDollar.hasMatch(plain)) {
            manual.add({"file": p, "line": i + 1, "literal": content});
            continue;
          }
          final int start = m.start;
          final String before = line.substring(
            (start - 30).clamp(0, line.length),
            start,
          );
          if (before.contains("UiL10n.")) continue;

          final String quote = re == doubleRe ? '"' : "'";
          final String replacement = "UiL10n.t(context, $quote$content$quote)";
          line =
              line.substring(0, m.start) + replacement + line.substring(m.end);
          lineChanged = true;
          replaced++;
        }
      }

      if (lineChanged) {
        line = line.replaceAll("const ", "");
        lines[i] = line;
        touched = true;
      }
    }

    if (touched) {
      final String content = lines.join("\n");
      final String withImport = content.contains("src/utils/ui_l10n.dart")
          ? content
          : _insertImport(content);
      entity.writeAsStringSync("$withImport\n");
      filesChanged++;
    }
  }

  File(
    "ui_l10n_manual_todo.json",
  ).writeAsStringSync(const JsonEncoder.withIndent("  ").convert(manual));
  stderr.writeln("files changed: $filesChanged");
  stderr.writeln("sites replaced: $replaced");
  stderr.writeln("manual (interpolated): ${manual.length}");
}

String _insertImport(String content) {
  final List<String> lines = content.split("\n");
  int lastImport = -1;
  for (int i = 0; i < lines.length; i++) {
    if (lines[i].trimLeft().startsWith("import ")) lastImport = i;
  }
  final String imp = "import \"package:al_furkan/src/utils/ui_l10n.dart\";";
  lines.insert(lastImport + 1, imp);
  return lines.join("\n");
}
