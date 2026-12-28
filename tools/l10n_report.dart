// L10n coverage report: en vs zh arb files.
// Usage: dart run tools/l10n_report.dart
import "dart:convert";
import "dart:io";

void main() {
  final Map<String, dynamic> en = jsonDecode(
    File("lib/l10n/app_en.arb").readAsStringSync(),
  ) as Map<String, dynamic>;
  final Map<String, dynamic> zh = jsonDecode(
    File("lib/l10n/app_zh.arb").readAsStringSync(),
  ) as Map<String, dynamic>;

  final List<String> enKeys = en.keys
      .where((k) => !k.startsWith("@"))
      .toList()
    ..sort();
  final Set<String> zhKeys = zh.keys
      .where((k) => !k.startsWith("@"))
      .toSet();

  final List<String> missing = enKeys.where((k) => !zhKeys.contains(k)).toList();
  final List<String> extra = zhKeys
      .where((k) => !enKeys.contains(k))
      .toList()
    ..sort();

  final RegExp placeholderRe = RegExp(r"\{[^}]+\}");
  final List<String> issues = <String>[];
  for (final String key in enKeys) {
    if (!zhKeys.contains(key)) continue;
    final String enVal = en[key] as String;
    final String zhVal = zh[key] as String;
    final Set<String> enPh = placeholderRe
        .allMatches(enVal)
        .map((m) => m.group(0)!)
        .toSet();
    final Set<String> zhPh = placeholderRe
        .allMatches(zhVal)
        .map((m) => m.group(0)!)
        .toSet();
    if (enPh.length != zhPh.length ||
        !enPh.containsAll(zhPh) ||
        !zhPh.containsAll(enPh)) {
      issues.add("$key | en=$enVal | zh=$zhVal");
    }
  }

  stderr.writeln("en keys: ${enKeys.length}");
  stderr.writeln("zh keys: ${zhKeys.length}");
  stderr.writeln("missing in zh: ${missing.length}");
  stderr.writeln("extra in zh: ${extra.length}");
  stderr.writeln("placeholder mismatches: ${issues.length}");

  final StringBuffer out = StringBuffer()
    ..writeln("=== MISSING (${missing.length}) ===")
    ..writeAll(missing.map((k) => "$k\t${jsonEncode(en[k])}\n"))
    ..writeln("=== EXTRA (${extra.length}) ===")
    ..writeAll(extra.map((k) => "$k\t${jsonEncode(zh[k])}\n"))
    ..writeln("=== PLACEHOLDER MISMATCHES (${issues.length}) ===")
    ..writeAll(issues.map((s) => "$s\n"));
  File("l10n_report.txt").writeAsStringSync(out.toString());
  stderr.writeln("report -> lib/l10n/l10n_report.txt");
}
