// Repairs double-wraps from a non-idempotent codemod re-run, with a precise
// single-argument regex (the inner arg is a simple quoted string):
//   UiL10n.tStatic(UiL10n.t(context, 'X'))  -> UiL10n.tStatic('X')
//   UiL10n.t(UiL10n.t(context, 'X'))        -> UiL10n.t(context, 'X')
// Usage: dart run tools/ui_l10n_dedouble.dart
import "dart:io";

void main() {
  int fixed = 0;
  final RegExp p1 = RegExp(r"""UiL10n\.tStatic\(UiL10n\.t\(context, ('(?:[^'\n\\]|\\.)*')\)\)""");
  final RegExp p2 = RegExp(r"""UiL10n\.t\(UiL10n\.t\(context, ('(?:[^'\n\\]|\\.)*')\)\)""");

  for (final entity in Directory("lib").listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith(".dart")) continue;
    final String p = entity.path.replaceAll("\\", "/");
    if (p.contains("/l10n/") || p.endsWith("ui_l10n.dart")) continue;
    final String src = entity.readAsStringSync();
    String out = src;
    out = out.replaceAllMapped(p1, (m) {
      fixed++;
      return "UiL10n.tStatic(${m.group(1)})";
    });
    out = out.replaceAllMapped(p2, (m) {
      fixed++;
      return "UiL10n.t(context, ${m.group(1)})";
    });
    if (out != src) entity.writeAsStringSync(out);
  }
  stderr.writeln("double-wrap repairs: $fixed");
}
