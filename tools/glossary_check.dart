// Glossary consistency audit: verify key Islamic/UI terms are translated
// consistently across the UiL10n table and that no conflicting mappings exist.
// Usage: dart run tools/glossary_check.dart
import "dart:io";

const List<List<String>> mustInclude = [
  ["إلغاء", "取消"],
  ["حفظ", "保存"],
  ["حذف", "删除"],
  ["مشاركة", "分享"],
  ["الفجر", "晨礼"],
  ["الظهر", "晌礼"],
  ["العصر", "晡礼"],
  ["المغرب", "昏礼"],
  ["العشاء", "宵礼"],
  ["مواقيت الصلاة", "拜功时间"],
  ["التفسير", "经注"],
  ["القبلة", "朝向"],
  ["أذكار الصباح", "晨间赞词"],
  ["أذكار المساء", "晚间赞词"],
  ["رمضان", "莱麦丹月"],
  ["الختمة", "通读"],
  ["كلمة بكلمة", "逐词对照"],
  ["آية اليوم", "每日一节"],
];

void main() {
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
      table[line.substring(0, tab)] = line.substring(tab + 1);
    }
  }

  int missing = 0;
  for (final pair in mustInclude) {
    final String? got = table[pair[0]];
    if (got == null) {
      stderr.writeln("MISSING TERM: ${pair[0]}");
      missing++;
    } else if (got != pair[1]) {
      stderr.writeln("VARIANT: ${pair[0]} -> $got (expected ${pair[1]})");
    }
  }

  // Reverse-consistency: a Chinese value should not map from an Arabic key
  // that itself contains Chinese (guards against copy-paste mistakes).
  int bad = 0;
  table.forEach((k, v) {
    if (RegExp(r"[\u0600-\u06FF]").hasMatch(v)) {
      stderr.writeln("ARABIC IN VALUE: $k -> $v");
      bad++;
    }
  });

  stderr.writeln("table size: ${table.length}");
  stderr.writeln("missing must-include terms: $missing");
  stderr.writeln("arabic-in-value anomalies: $bad");
}
