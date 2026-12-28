// Scans lib/ for hardcoded user-visible strings (Arabic or likely-UI English)
// that bypass l10n. Usage: dart run tools/hardcoded_scan.dart
import "dart:io";

final RegExp arabicRe = RegExp(r"[\u0600-\u06FF]");
final RegExp arbImport = RegExp(r"app_localizations\.dart");

bool isLikelyUiLine(String line) {
  return line.contains("Text(") ||
      line.contains("Text.rich") ||
      line.contains("Fluttertoast") ||
      line.contains("SnackBar") ||
      line.contains("title:") ||
      line.contains("label:") ||
      line.contains("tooltip:") ||
      line.contains("hintText") ||
      line.contains("labelText") ||
      line.contains("content: Text");
}

void main(List<String> args) {
  final Map<String, List<String>> arabicHits = {};
  int scanned = 0;
  for (final entity in Directory("lib").listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith(".dart")) continue;
    if (entity.path.contains("l10n/app_localizations")) continue;
    scanned++;
    final List<String> lines = entity.readAsLinesSync();
    for (int i = 0; i < lines.length; i++) {
      final String line = lines[i];
      // Skip already-localized call sites and the generated table itself.
      if (entity.path.replaceAll("\\", "/").endsWith("ui_l10n.dart")) continue;
      if (line.contains("UiL10n.")) continue;
      // Only care about string literals: crude check — a quote followed by Arabic
      final RegExpMatch? m = RegExp(
        r"['\x22]([^\x22]*[\u0600-\u06FF][^\x22]*)['\x22]",
      ).firstMatch(line);
      if (m != null) {
        arabicHits
            .putIfAbsent(entity.path, () => <String>[])
            .add("${i + 1}: ${line.trim()}");
      }
    }
  }
  stderr.writeln("scanned files: $scanned");
  stderr.writeln("files with arabic literals: ${arabicHits.length}");

  final StringBuffer out = StringBuffer();
  final List<String> files = arabicHits.keys.toList()..sort();
  for (final f in files) {
    out.writeln("### $f");
    out.writeAll(arabicHits[f]!.map((l) => "  $l\n"));
  }
  File("hardcoded_arabic.txt").writeAsStringSync(out.toString());
  stderr.writeln("report -> hardcoded_arabic.txt");
}
