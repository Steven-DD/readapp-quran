// Repairs upstream double-encoded (UTF-8 read as Latin-1) Arabic string
// literals, e.g. "Ã˜Â­Ã˜Â°Ã™Â" -> "حذف". Only touches literals whose whole
// content is Latin-1 range chars containing the mojibake signature.
// Usage: dart run tools/fix_mojibake.dart [file...]
import "dart:convert";
import "dart:io";

final RegExp litRe = RegExp(r'"((?:[^"\n\\]|\\.)*)"');

// CP1252 high-byte reverse table (0x80-0x9F map to special chars).
const Map<int, int> cp1252Reverse = {
  0x20AC: 0x80,
  0x201A: 0x82,
  0x0192: 0x83,
  0x201E: 0x84,
  0x2026: 0x85,
  0x2020: 0x86,
  0x2021: 0x87,
  0x02C6: 0x88,
  0x2030: 0x89,
  0x0160: 0x8A,
  0x2039: 0x8B,
  0x0152: 0x8C,
  0x017D: 0x8E,
  0x2018: 0x91,
  0x2019: 0x92,
  0x201C: 0x93,
  0x201D: 0x94,
  0x2022: 0x95,
  0x2013: 0x96,
  0x2014: 0x97,
  0x02DC: 0x98,
  0x2122: 0x99,
  0x0161: 0x9A,
  0x203A: 0x9B,
  0x0153: 0x9C,
  0x017E: 0x9E,
  0x0178: 0x9F,
};

bool isMojibake(String s) {
  if (!s.contains("Ã") && !s.contains("Ø") && !s.contains("Ù")) return false;
  for (final int c in s.codeUnits) {
    if (c > 0xFF && !cp1252Reverse.containsKey(c)) return false;
  }
  return s.contains(RegExp(r"[\u00C2-\u00C3\u00C5]"));
}

String? recover(String s) {
  if (!isMojibake(s)) return null;
  String current = s;
  // The corruption may be applied more than once; keep folding CP1252 ->
  // UTF-8 until real Arabic appears or the text stops changing.
  for (int pass = 0; pass < 4; pass++) {
    try {
      final List<int> bytes = current.codeUnits
          .map((c) => cp1252Reverse[c] ?? c)
          .toList();
      final String decoded = utf8.decode(bytes, allowMalformed: false);
      if (RegExp(r"[\u0600-\u06FF]").hasMatch(decoded)) return decoded;
      if (decoded == current) return null;
      current = decoded;
    } catch (_) {
      return null;
    }
  }
  return null;
}

void main(List<String> args) {
  final List<String> paths = args.isNotEmpty
      ? args
      : Directory("lib")
            .listSync(recursive: true)
            .whereType<File>()
            .map((f) => f.path.replaceAll("\\", "/"))
            .where((p) => p.endsWith(".dart"))
            .toList();

  int filesFixed = 0;
  int stringsFixed = 0;

  for (final String path in paths) {
    final File f = File(path);
    if (!f.existsSync()) continue;
    final List<String> lines = f.readAsLinesSync();
    bool changed = false;
    for (int i = 0; i < lines.length; i++) {
      String line = lines[i];
      if (!line.contains("Ã") && !line.contains("Ø") && !line.contains("Ù")) {
        continue;
      }
      // Process double-quoted literals right-to-left.
      for (final RegExpMatch m in litRe.allMatches(line).toList().reversed) {
        final String? fixed = recover(m.group(1)!);
        if (fixed == null) continue;
        final String escaped = fixed
            .replaceAll("\\", "\\\\")
            .replaceAll('"', '\\"')
            .replaceAll("\$", "\\\$");
        line =
            '${line.substring(0, m.start)}"$escaped"${line.substring(m.end)}';
        stringsFixed++;
      }
      lines[i] = line;
      changed = true;
    }
    if (changed) {
      f.writeAsStringSync(lines.join("\n"));
      filesFixed++;
      stderr.writeln("repaired: $path");
    }
  }
  stderr.writeln("files repaired: $filesFixed, strings: $stringsFixed");
}
