import "dart:convert";
import "dart:io";

import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("bundled azkar.json has 100% clean text, Uthmani verses, Zh coverage, and audio", () {
    final file = File("assets/wahy/json/azkar.json");
    expect(file.existsSync(), isTrue);

    final decoded = json.decode(file.readAsStringSync()) as Map<String, dynamic>;
    final entries = (decoded["data"] as List<dynamic>)
        .cast<Map<String, dynamic>>();

    expect(entries.length, 293);

    final badZhChar = RegExp(r"[\u0600-\u06FF\u2460-\u2473※ﷺ•]");
    final arChar = RegExp(r"[\u0600-\u06FF]");
    final footnoteMarker = RegExp(r"\(\s*\d+\s*\)");
    final excessiveTatweel = RegExp(r"\u0640{2,}");
    final quranBlock = RegExp(r"﴿([^﴾]*)﴾");
    final audioPathPattern = RegExp(r"^azkar/audio/[A-Za-z0-9_.-]+\.mp3$");

    final byId = <int, Map<String, dynamic>>{};
    for (final entry in entries) {
      final id = entry["id"] as int;
      byId[id] = entry;

      final zekr = (entry["zekr"] as String? ?? "").trim();
      expect(zekr, isNotEmpty, reason: "Entry id=$id missing zekr");
      expect(
        footnoteMarker.hasMatch(zekr),
        isFalse,
        reason: "Entry id=$id contains footnote marker: $zekr",
      );
      expect(
        excessiveTatweel.hasMatch(zekr),
        isFalse,
        reason: "Entry id=$id contains excessive tatweel: $zekr",
      );
      expect(
        zekr.contains("\u06ED"),
        isFalse,
        reason: "Entry id=$id contains QPC-V1 private U+06ED mark: $zekr",
      );

      for (final pair in const [("(", ")"), ("[", "]"), ("﴿", "﴾")]) {
        final openCount = pair.$1.allMatches(zekr).length;
        final closeCount = pair.$2.allMatches(zekr).length;
        expect(
          openCount,
          closeCount,
          reason: "Entry id=$id has unbalanced ${pair.$1}${pair.$2}",
        );
      }

      for (final match in quranBlock.allMatches(zekr)) {
        expect(
          match.group(1)!.contains("*"),
          isFalse,
          reason: "Entry id=$id contains asterisk inside Quran block",
        );
      }

      final audio = (entry["audio"] as String? ?? "").trim();
      expect(
        audioPathPattern.hasMatch(audio),
        isTrue,
        reason: "Entry id=$id has invalid audio path: $audio",
      );

      final translationZh = (entry["translation_zh"] as String? ?? "").trim();
      expect(
        translationZh,
        isNotEmpty,
        reason: "Entry id=$id missing translation_zh",
      );
      expect(
        badZhChar.hasMatch(translationZh),
        isFalse,
        reason: "Entry id=$id translation_zh contains bad char: $translationZh",
      );

      final rawDesc = (entry["description"] as String? ?? "").trim();
      final descZh = (entry["description_zh"] as String? ?? "").trim();
      if (rawDesc.isNotEmpty) {
        expect(
          descZh,
          isNotEmpty,
          reason: "Entry id=$id missing description_zh",
        );
        expect(
          arChar.hasMatch(descZh),
          isFalse,
          reason: "Entry id=$id description_zh contains Arabic: $descZh",
        );
      }

      final rawRef = (entry["reference"] as String? ?? "").trim();
      final refZh = (entry["reference_zh"] as String? ?? "").trim();
      if (rawRef.isNotEmpty) {
        expect(
          refZh,
          isNotEmpty,
          reason: "Entry id=$id missing reference_zh",
        );
        expect(
          arChar.hasMatch(refZh),
          isFalse,
          reason: "Entry id=$id reference_zh contains Arabic: $refZh",
        );
      }
    }

    // Key semantic & count spot checks
    expect(
      byId[1]!["translation_zh"] as String,
      contains("安拉，除他外绝无应受崇拜的"),
    );
    expect(byId[1]!["zekr"] as String, contains("ٱللَّهُ لَآ إِلَٰهَ"));
    expect(byId[1]!["zekr"] as String, contains("سِنَةٞ"));
    expect(byId[5]!["translation_zh"] as String, contains("清晨"));
    expect(byId[29]!["translation_zh"] as String, contains("傍晚"));
    expect(byId[113]!["translation_zh"] as String, contains("宽恕"));
    expect(byId[113]!["audio"] as String, "azkar/audio/66.mp3");

    // Corrected counts where Arabic explicitly says 3x
    for (final id in const [80, 88, 138, 156, 164]) {
      expect(byId[id]!["count"], "3", reason: "Entry id=$id should be count=3");
    }

    // Composite dhikr items keep count=1
    expect(byId[117]!["count"], "1");
    expect(byId[130]!["count"], "1");

    // Chinese terminology fixes
    expect(byId[79]!["translation_zh"] as String, contains("乐园、火狱"));
    expect(byId[79]!["translation_zh"] as String, isNot(contains("天堂、火狱")));
    expect(byId[83]!["translation_zh"] as String, isNot(contains("（穆、3）")));
    expect(byId[83]!["reference_zh"] as String, contains("穆斯林圣训实录"));
    expect(byId[235]!["translation_zh"] as String, contains("此城之善"));
    expect(byId[235]!["translation_zh"] as String, contains("恶魔"));
    expect(byId[235]!["translation_zh"] as String, isNot(contains("恶魔鬼怪")));

    // Sharia/fiqh terminology regression guard across all 293 items
    for (final entry in entries) {
      final id = entry["id"];
      for (final f in const ["translation_zh", "description_zh", "reference_zh"]) {
        final v = entry[f] as String? ?? "";
        for (final bad in const ["祈福", "与以物配主", "天堂", "地狱", "魔鬼", "佛像", "耶稣"]) {
          expect(
            v.contains(bad),
            isFalse,
            reason: "Azkar id=$id.$f contains non-standard term '$bad': $v",
          );
        }
      }
    }

    // All 133 category labels must be unified as 赞词 (no 祷词)
    final originalZh = UiL10n.zhEnabled;
    UiL10n.zhEnabled = true;
    try {
      final categories = entries
          .map((e) => e["category"] as String)
          .toSet()
          .toList();
      expect(categories.length, 133);
      for (final cat in categories) {
        final label = UiL10n.tStatic(cat);
        expect(
          label.contains("祷词"),
          isFalse,
          reason: "Azkar category '$cat' translated to '$label' still contains '祷词'",
        );
      }
      expect(UiL10n.tStatic("دعاء لبس الثوب"), "穿衣赞词");
      expect(UiL10n.tStatic("دعاء لبس الثوب الجديد"), "穿新衣赞词");
    } finally {
      UiL10n.zhEnabled = originalZh;
    }
  });
}
