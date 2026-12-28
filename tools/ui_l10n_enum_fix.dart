// Unwraps UiL10n calls inside enum value declarations (const context):
//   all(UiL10n.tStatic('X')),   ->  all('X'),
//   elegant(UiL10n.t(context, 'X')), -> elegant('X'),
// Usage: dart run tools/ui_l10n_enum_fix.dart
import "dart:io";

final RegExp enumValueRe = RegExp(
  r"^(\s*[A-Za-z_]\w*\()UiL10n\.t(?:Static)?\(\s*('(?:[^'\n\\]|\\.)*')\s*\)(\)?\s*;?\s*)$",
);

void main() {
  int fixed = 0;
  for (final entity in Directory("lib").listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith(".dart")) continue;
    final String p = entity.path.replaceAll("\\", "/");
    if (p.contains("/l10n/") || p.endsWith("ui_l10n.dart")) continue;
    final List<String> lines = entity.readAsLinesSync();
    bool changed = false;
    for (int i = 0; i < lines.length; i++) {
      final RegExpMatch? m = enumValueRe.firstMatch(lines[i]);
      if (m != null) {
        lines[i] = "${m.group(1)}${m.group(2)}${m.group(3)}";
        changed = true;
        fixed++;
      }
    }
    if (changed) entity.writeAsStringSync(lines.join("\n"));
  }
  stderr.writeln("enum value unwraps: $fixed");
}
