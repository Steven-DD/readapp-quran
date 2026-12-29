import "dart:convert";
import "dart:io";

import "package:flutter_test/flutter_test.dart";

void main() {
  test("bundled azkar.json has 100% clean Simplified Chinese coverage", () {
    final file = File("assets/wahy/json/azkar.json");
    expect(file.existsSync(), isTrue);

    final decoded = json.decode(file.readAsStringSync()) as Map<String, dynamic>;
    final entries = (decoded["data"] as List<dynamic>)
        .cast<Map<String, dynamic>>();

    expect(entries.length, 293);

    final badZhChar = RegExp(r"[\u0600-\u06FF\u2460-\u2473※ﷺ•]");
    final arChar = RegExp(r"[\u0600-\u06FF]");

    final byId = <int, Map<String, dynamic>>{};
    for (final entry in entries) {
      final id = entry["id"] as int;
      byId[id] = entry;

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

    // Key semantic spot checks
    expect(
      byId[1]!["translation_zh"] as String,
      contains("安拉，除他外绝无应受崇拜的"),
    );
    expect(byId[5]!["translation_zh"] as String, contains("清晨"));
    expect(byId[29]!["translation_zh"] as String, contains("傍晚"));
    expect(byId[113]!["translation_zh"] as String, contains("宽恕"));
  });
}
