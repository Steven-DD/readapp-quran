import "package:al_furkan/src/screen/search/search_screen.dart";
import "package:al_furkan/src/utils/quran_search_engine.dart";
import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  setUp(() {
    setChineseSearchIndexForTest({
      "2:153": "信道的人们啊！你们当借坚忍和拜功，而求佑助。真主确是与坚忍者同在的。",
      "2:83": "你们当只崇拜真主，当孝敬父母，当优待亲戚、孤儿和贫民。",
      "17:23": "你的主曾下令说：你们应当只崇拜他，应当孝敬父母。",
      "24:35": "真主是天地的光明。",
    });
  });

  tearDown(() {
    setChineseSearchIndexForTest(null);
  });

  group("Chinese & Arabic query helpers", () {
    test("detects and normalizes Chinese queries accurately", () {
      expect(containsChineseQuery("孝敬父母"), isTrue);
      expect(containsChineseQuery("忍"), isTrue);
      expect(containsChineseQuery("الرحمن"), isFalse);

      expect(normalizeChineseSearchQuery(" 孝敬，父母！ "), equals("孝敬 父母"));
      expect(normalizeChineseSearchQuery("忍耐 拜功"), equals("忍耐 拜功"));
    });

    test("isSearchableQuranQuery allows 1-char Chinese and requires 2-char Arabic", () {
      expect(isSearchableQuranQuery(""), isFalse);
      expect(isSearchableQuranQuery("忍"), isTrue);
      expect(isSearchableQuranQuery("孝敬"), isTrue);
      expect(isSearchableQuranQuery("ا"), isFalse);
      expect(isSearchableQuranQuery("الله"), isTrue);
    });
  });

  group("searchQuranAyahs offline Chinese full-text search", () {
    test("exact Chinese phrase matches relevant ayahs with Arabic text", () async {
      final results = await searchQuranAyahs("孝敬父母", exactPhrase: true);
      expect(results.length, equals(2));
      expect(results.map((r) => r["ayah_key"]).toSet(), equals({"2:83", "17:23"}));
      expect(results.first["match_type"], equals("translation"));
      expect((results.first["translation"] as String).contains("孝敬父母"), isTrue);
      expect((results.first["content"] as String).isNotEmpty, isTrue);
    });

    test("multi-keyword fuzzy Chinese search matches non-adjacent tokens", () async {
      final results = await searchQuranAyahs("坚忍 拜功", exactPhrase: false);
      expect(results.length, equals(1));
      expect(results.first["ayah_key"], equals("2:153"));
    });

    test("surahId filter restricts Chinese matches", () async {
      final results = await searchQuranAyahs("孝敬父母", exactPhrase: true, surahId: 17);
      expect(results.length, equals(1));
      expect(results.first["ayah_key"], equals("17:23"));
    });

    test("Arabic search regression continues to work", () async {
      final results = await searchQuranAyahs("الرحمن", exactPhrase: true, limit: 20);
      expect(results, isNotEmpty);
      expect(results.first["match_type"], equals("arabic"));
    });
  });

  testWidgets("ChineseSearchHighlightedText highlights matches without error",
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ChineseSearchHighlightedText(
            text: "你们当借坚忍和拜功，而求佑助。",
            searchQuery: "坚忍 拜功",
            textStyle: TextStyle(fontSize: 16, color: Colors.black),
            highlightColor: Color(0xFF2D7A5F),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    final rich = tester.widget<RichText>(find.byType(RichText));
    final highlighted = <String>[];
    void visit(InlineSpan node) {
      if (node is TextSpan) {
        if (node.text != null &&
            node.style?.color == const Color(0xFF2D7A5F)) {
          highlighted.add(node.text!);
        }
        node.children?.forEach(visit);
      }
    }
    visit(rich.text);
    expect(highlighted, equals(["坚忍", "拜功"]));
  });
}
