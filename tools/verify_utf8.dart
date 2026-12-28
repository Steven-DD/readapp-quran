import "dart:io";

void main(List<String> args) {
  final String src = File(args[0]).readAsStringSync();
  final RegExp lit = RegExp(r'"((?:[^"\n]|\.)*)"');
  int arabic = 0;
  for (final m in lit.allMatches(src)) {
    if (RegExp(r"[\u0600-\u06FF]").hasMatch(m.group(1)!)) {
      arabic++;
      if (arabic <= 5) stdout.writeln("OK: ${m.group(1)}");
    }
  }
  stdout.writeln("arabic literals: $arabic");
  stdout.writeln(
    "has GBK-style CJK garbage: ${RegExp(r'[丨匕賮丕]').hasMatch(src)}",
  );
}
