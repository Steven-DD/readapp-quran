import "package:al_furkan/src/utils/ui_l10n.dart";
/// Metadata for Quranic Transliteration (النطق بالحروف اللاتينية) resources
/// All data is downloaded from the internet — nothing is bundled in the app.
Map<String, List<Map<String, dynamic>>> transliterationResources = {
  "ayah": [
    {
      "language": "Arabic",
      "name": UiL10n.tStatic("نطق الآيات باللاتيني"),
      "description": UiL10n.tStatic("نطق كامل لكل آية بالحروف اللاتينية"),
      "totalEntries": 6236,
      "score": 100,
      "full_path":
          "quranic_universal_library/transliteration/ayah_transliteration.json.txt",
    },
  ],
  "word": [
    {
      "language": "Arabic",
      "name": UiL10n.tStatic("نطق الكلمات باللاتيني"),
      "description": UiL10n.tStatic("نطق كلمة بكلمة بالحروف اللاتينية"),
      "totalEntries": 77429,
      "score": 100,
      "full_path":
          "quranic_universal_library/transliteration/word_transliteration.json.txt",
    },
  ],
};