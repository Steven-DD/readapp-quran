// Dumps the FULL quoted content of lines matching a keyword, for translating
// long content strings. Usage: dart run tools/dump_lines.dart <keyword> [files...]
import "dart:io";

void main(List<String> args) {
  final String keyword = args[0];
  final List<String> paths = args.length > 1 ? args.sublist(1) : [];
  final List<FileSystemEntity> targets = paths.isNotEmpty
      ? paths.map((p) => File(p)).toList()
      : Directory("lib").listSync(recursive: true);
  for (final entity in targets) {
    if (entity is! File || !entity.path.endsWith(".dart")) continue;
    final List<String> lines = entity.readAsLinesSync();
    for (int i = 0; i < lines.length; i++) {
      if (!lines[i].contains(keyword)) continue;
      final RegExp re = RegExp(r"'((?:[^'\n\\]|\\.)*)'");
      for (final RegExpMatch m in re.allMatches(lines[i])) {
        final String c = m.group(1)!;
        if (c.length > 20) stdout.writeln(c);
      }
    }
  }
}
