import "package:al_furkan/src/utils/get_tafsir_from_db.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  group("getStringFromTafsirFromDb", () {
    test("returns null for null input, missing text, or non-string text", () {
      expect(getStringFromTafsirFromDb(null), isNull);
      expect(getStringFromTafsirFromDb({}), isNull);
      expect(getStringFromTafsirFromDb({"text": null}), isNull);
      expect(getStringFromTafsirFromDb({"text": 123}), isNull);
    });

    test("returns plain tafsir text directly", () {
      const sample = "这是经注内容：说明本节的含义。";
      expect(getStringFromTafsirFromDb({"text": sample}), equals(sample));
      expect(
        getStringFromTafsirFromDb(
          {"text": sample},
          returnAyahKeyIfLinked: false,
        ),
        equals(sample),
      );
    });

    test("detects single-pass linked 's:a' ayah keys and respects returnAyahKeyIfLinked", () {
      expect(
        getStringFromTafsirFromDb({"text": "2:255"}),
        equals("2:255"),
      );
      expect(
        getStringFromTafsirFromDb(
          {"text": "2:255"},
          returnAyahKeyIfLinked: false,
        ),
        isNull,
      );
    });

    test("does not misclassify text with colons that is not an 's:a' key", () {
      expect(
        getStringFromTafsirFromDb(
          {"text": "2:255: details"},
          returnAyahKeyIfLinked: false,
        ),
        equals("2:255: details"),
      );
      expect(
        getStringFromTafsirFromDb(
          {"text": "Note: 1"},
          returnAyahKeyIfLinked: false,
        ),
        equals("Note: 1"),
      );
    });
  });
}
