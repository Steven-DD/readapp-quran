import "dart:convert";
import "dart:io";

import "package:al_furkan/src/screen/hadith/hadith_detail_screen.dart";
import "package:al_furkan/src/screen/hadith/models/hadith_models.dart";
import "package:al_furkan/src/screen/hadith/services/hadith_repository.dart";
import "package:al_furkan/src/theme/app_theme.dart";
import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("bundled hadith_starter_zh.json has 40 clean bilingual Hadiths", () {
    final file = File("assets/wahy/json/hadith_starter_zh.json");
    expect(file.existsSync(), isTrue);

    final decoded = json.decode(file.readAsStringSync()) as Map<String, dynamic>;
    final entries = (decoded["data"] as List<dynamic>)
        .cast<Map<String, dynamic>>();

    expect(entries.length, greaterThanOrEqualTo(40));
    final cats = (decoded["categories"] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    expect(cats.length, 7);
    expect(
      cats.firstWhere((c) => c["id"] == "6")["title"],
      "宣教与劝善戒恶",
    );

    final badProphetHonorific = RegExp(r"(真主的使者|安拉的使者|先知|穆圣)[^。，\n]{0,6}愿主喜悦");
    const forbiddenTerms = [
      "佛像",
      "耶稣",
      "天堂",
      "地狱",
      "魔鬼",
      "阿尔山洞",
      "祈福",
      "祷告",
      "上帝",
      "神父",
      "牧师",
      "圣母",
    ];

    for (final raw in entries) {
      final h = HadithEntry.fromJson(raw);
      expect(h.id, isNotEmpty);
      expect(h.title, isNotEmpty, reason: "id=${h.id} missing title");
      expect(h.hadeeth, isNotEmpty, reason: "id=${h.id} missing hadeeth");
      expect(h.hadeethAr, isNotEmpty, reason: "id=${h.id} missing hadeeth_ar");
      expect(h.attribution, isNotEmpty, reason: "id=${h.id} missing attribution");
      expect(h.grade, isNotEmpty, reason: "id=${h.id} missing grade");
      expect(h.hadeeth.contains("\r"), isFalse);
      expect(h.hadeethAr.contains("\r"), isFalse);

      final blob = [h.title, h.hadeeth, h.explanation, ...h.hints].join("\n");
      expect(
        badProphetHonorific.hasMatch(blob),
        isFalse,
        reason: "id=${h.id} has wrong Prophet honorific",
      );
      for (final bad in forbiddenTerms) {
        expect(
          blob.contains(bad),
          isFalse,
          reason: "id=${h.id} contains non-standard term '$bad'",
        );
      }
    }
  });

  test("HadithRepository.candidateUrls prioritizes hf-mirror.com", () {
    final urls = HadithRepository.candidateUrls("hadith/zh/cat_1.json.gz");
    expect(urls, <String>[
      "https://hf-mirror.com/datasets/DingAI/readapp-quran-assets/resolve/main/hadith/zh/cat_1.json.gz",
      "https://huggingface.co/datasets/DingAI/readapp-quran-assets/resolve/main/hadith/zh/cat_1.json.gz",
    ]);
  });

  testWidgets("HadithDetailScreen renders bilingual content, grade, and hints",
      (tester) async {
    const sample = HadithEntry(
      id: "2962",
      categoryId: "6",
      title: "复生日首先裁决的事情是人们之间的血债",
      hadeeth: "阿卜杜拉·伊本·麦斯欧德说：安拉的使者说：复生日首先裁决的事情是人们之间的血债。",
      hadeethAr:
          "عَنْ عَبْدِ اللهِ بنِ مَسْعُودٍ قَالَ: «أَوَّلُ مَا يُقْضَى بَيْنَ النَّاسِ يَوْمَ الْقِيَامَةِ فِي الدِّمَاءِ».",
      attribution: "布哈里和穆斯林共同辑录",
      grade: "健全",
      gradeAr: "صحيح",
      explanation: "先知提到在复生日最先被裁决的是血债问题。",
      hints: ["血债之事极为重大。"],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme(),
        home: const HadithDetailScreen(
          categoryTitle: "精选圣训",
          hadiths: [sample],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text("健全 · صحيح"), findsOneWidget);
    expect(find.text("布哈里和穆斯林共同辑录"), findsOneWidget);
    expect(find.text("经学释义"), findsOneWidget);
    expect(find.text("圣训教益"), findsOneWidget);
    expect(find.text("血债之事极为重大。"), findsOneWidget);

    final arText = tester.widget<Text>(find.text(sample.hadeethAr));
    expect(arText.style?.fontFamily, "Amiri-Regular");
    expect(arText.style?.fontFamilyFallback, contains("AlQuranNeov5x1"));
  });
}
