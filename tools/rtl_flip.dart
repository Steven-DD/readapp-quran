// Flips hardcoded layout direction to locale-aware in UI chrome files.
// textDirection: TextDirection.rtl  ->  textDirection: UiL10n.rtl(context)
// Excluded: Quran content rendering (mushaf/scripts/ayah cards), share-image
// generators (Arabic content), and the UiL10n table itself — those keep RTL.
// Usage: dart run tools/rtl_flip.dart
import "dart:io";

const List<String> excludedFragments = [
  "/widget/quran_script/",
  "/screen/mushaf/widgets/image_share/",
  "/widget/ayah_by_ayah/",
  "/widget/ayah_paragraph/",
  "sunnah_share_service.dart",
  "azkar_share_design.dart",
  "ayah_image_generator.dart",
  "mushaf_pronunciation_extension.dart",
  "ui_l10n.dart",
  "/l10n/",
];

void main() {
  int filesChanged = 0;
  int sites = 0;

  for (final entity in Directory("lib").listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith(".dart")) continue;
    final String p = entity.path.replaceAll("\\", "/");
    if (excludedFragments.any((f) => p.contains(f))) continue;

    final List<String> lines = entity.readAsLinesSync();
    bool touched = false;

    for (int i = 0; i < lines.length; i++) {
      String line = lines[i];
      if (!line.contains("textDirection: TextDirection.rtl")) continue;
      line = line.replaceAll(
        "textDirection: TextDirection.rtl",
        "textDirection: UiL10n.rtl(context)",
      );
      // Drop const on modified lines; const cascades handled by analyzer loop.
      line = line.replaceAll("const ", "");
      lines[i] = line;
      touched = true;
      sites++;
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

  stderr.writeln("files changed: $filesChanged, sites flipped: $sites");
}

String _insertImport(String content) {
  final List<String> lines = content.split("\n");
  int lastImport = -1;
  for (int i = 0; i < lines.length; i++) {
    if (lines[i].trimLeft().startsWith("import ")) lastImport = i;
  }
  lines.insert(
    lastImport + 1,
    "import \"package:al_furkan/src/utils/ui_l10n.dart\";",
  );
  return lines.join("\n");
}
