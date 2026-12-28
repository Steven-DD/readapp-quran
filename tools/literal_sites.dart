// Emits ui_l10n_sites.json: per-file occurrences of every hardcoded literal
// (excluding generated l10n), to drive the UiL10n codemod.
// Usage: dart run tools/literal_sites.dart
import "dart:convert";
import "dart:io";

final RegExp digitsOnly = RegExp(r"^[\u0660-\u0669\u06F0-\u06F9\s.,:٪\-]+$");

void main() {
  final Map<String, List<Map<String, dynamic>>> sites = {};

  for (final entity in Directory("lib").listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith(".dart")) continue;
    final String p = entity.path.replaceAll("\\", "/");
    if (p.contains("/l10n/")) continue;
    if (p.endsWith("ui_l10n.dart")) continue;

    final List<String> lines = entity.readAsLinesSync();
    final RegExp lit = RegExp(r"""['"]([^'"\n]*[\u0600-\u06FF][^'"\n]*)['"]""");
    for (int i = 0; i < lines.length; i++) {
      for (final RegExpMatch m in lit.allMatches(lines[i])) {
        final String s = m.group(1)!;
        if (s.trim().isEmpty) continue;
        if (digitsOnly.hasMatch(s.trim())) continue;
        sites.putIfAbsent(p, () => []).add({
          "line": i + 1,
          "col": m.start + 1,
          "literal": s,
        });
      }
    }
  }

  final File out = File("ui_l10n_sites.json");
  out.writeAsStringSync(
    const JsonEncoder.withIndent("  ").convert(sites),
  );
  final int total = sites.values.fold(0, (a, b) => a + b.length);
  stderr.writeln("files: ${sites.length}, sites: $total");
}
