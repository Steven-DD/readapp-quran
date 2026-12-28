// Pass 2: wrap Arabic text segments around interpolations.
// For 'text1 $x text2 ${y} text3' -> '${UiL10n.t(context, 'text1 ')}$x${UiL10n.t(context, ' text2 ')}$y...'
// Also emits needed segment keys that are missing from the table.
// Usage: dart run tools/ui_l10n_apply2.dart
import "dart:io";

final RegExp arabicRe = RegExp(r"[\u0600-\u06FF]");
final RegExp singleRe = RegExp(r"""'((?:[^'\n\\]|\\.)*)'""");
final RegExp doubleRe = RegExp(r'''"((?:[^"\n\\]|\\.)*)"''');
final RegExp segRe = RegExp(r"(\$\{[^}]*\}|\$[A-Za-z_]\w*)");

bool hasArabic(String s) => arabicRe.hasMatch(s);

String quoteChar(RegExp re) => re == doubleRe ? '"' : "'";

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
  final Set<String> missingSegments = {};
  int filesChanged = 0;
  int sites = 0;

  for (final entity in Directory("lib").listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith(".dart")) continue;
    final String p = entity.path.replaceAll("\\", "/");
    if (p.contains("/l10n/") || p.endsWith("ui_l10n.dart")) continue;

    final List<String> lines = entity.readAsLinesSync();
    bool touched = false;

    for (int i = 0; i < lines.length; i++) {
      String line = lines[i];
      if (!hasArabic(line)) continue;

      bool lineChanged = false;
      // Single-quoted strings only: their content regex is exact (no
      // confusion with inner double quotes). Double-quoted Arabic strings
      // are handled manually afterwards.
      for (final RegExpMatch m in singleRe.allMatches(line).toList().reversed) {
        final String content = m.group(1)!;
        if (!hasArabic(content)) continue;
        if (!content.contains(RegExp(r"(?<!\\)\$"))) continue;
        if (line
            .substring((m.start - 15).clamp(0, line.length), m.start)
            .contains("UiL10n.")) {
          continue;
        }

        // Split into constant text / interpolation segments. Inner segment
        // strings use double quotes; escape raw double quotes in pieces.
        final List<String> pieces = content.split(segRe);
        final StringBuffer out = StringBuffer()..write("'");
        for (int k = 0; k < pieces.length; k++) {
          final String piece = pieces[k];
          if (piece.isEmpty) continue;
          final bool isInterp = piece.startsWith("\$");
          if (isInterp) {
            out.write(piece);
          } else if (hasArabic(piece)) {
            final String escapedPiece = piece.replaceAll('"', '\\"');
            out.write("\${UiL10n.t(context, \"$escapedPiece\")}");
            if (!table.containsKey(piece)) missingSegments.add(piece);
          } else {
            out.write(piece);
          }
        }
        out.write("'");
        final String rebuilt = out.toString();
        line = line.substring(0, m.start) + rebuilt + line.substring(m.end);
        lineChanged = true;
        sites++;
      }

      if (lineChanged) {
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
    "ui_l10n_missing_segments.txt",
  ).writeAsStringSync(missingSegments.map((s) => "$s\n").join());
  stderr.writeln("files changed: $filesChanged");
  stderr.writeln("sites rebuilt: $sites");
  stderr.writeln("missing segments: ${missingSegments.length}");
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
