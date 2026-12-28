import "dart:convert";
import "dart:io";

Map<String, String> loadTable() {
  final Map<String, String> table = {};
  final Directory dir = Directory("tools/ui_l10n_zh");
  final List<File> parts = dir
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
      final String key = line.substring(0, tab).replaceAll("\n", "\n");
      table[key] = line.substring(tab + 1);
    }
  }
  return table;
}

void main() {
  final table = loadTable();
  final RegExp re = RegExp(r'''['"]([^'"\n]*[\u0600-\u06FF][^'"\n]*)['"]''');
  int miss = 0;
  for (final entity in Directory("lib").listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith(".dart")) continue;
    final String p = entity.path.replaceAll("\\", "/");
    if (p.contains("/l10n/") || p.endsWith("ui_l10n.dart")) continue;
    final List<String> lines = entity.readAsLinesSync();
    for (int i = 0; i < lines.length; i++) {
      final String line = lines[i];
      if (line.contains("UiL10n.")) continue;
      for (final m in re.allMatches(line)) {
        final String content = m.group(1)!;
        final String plain = content.replaceAll(RegExp(r"\."), "");
        if (!table.containsKey(plain)) {
          miss++;
          stdout.writeln("$p:${i + 1}\t${jsonEncode(plain)}");
        }
      }
    }
  }
  stdout.writeln("// total misses: $miss");
}
