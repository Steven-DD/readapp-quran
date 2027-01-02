import "dart:io";

import "package:al_furkan/src/resources/quran_resources/models/mutashabihat_book_model.dart";
import "package:al_furkan/src/resources/quran_resources/models/tafsir_book_model.dart";
import "package:al_furkan/src/resources/quran_resources/models/translation_book_model.dart";
import "package:al_furkan/src/resources/quran_resources/mutashabihat_resources.dart";
import "package:al_furkan/src/utils/quran_resources/quran_mutashabihat_function.dart";
import "package:al_furkan/src/utils/quran_resources/quran_tafsir_function.dart";
import "package:al_furkan/src/utils/quran_resources/quran_translation_function.dart";
import "package:flutter_test/flutter_test.dart";
import "package:hive_ce/hive.dart";

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp("single_sel_test_");
    Hive.init(tempDir.path);
    await Hive.openBox<dynamic>("user");
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  test("QuranTranslationFunction enforces strict single selection and migrates legacy multi-list",
      () async {
    final t1 = TranslationBookModel(
      language: "Chinese",
      name: "译本 A",
      fileName: "a.json",
      score: 100,
      type: TranslationResourcesType.simple,
      fullPath: "test/trans/a.json",
    );
    final t2 = TranslationBookModel(
      language: "English",
      name: "Translation B",
      fileName: "b.json",
      score: 90,
      type: TranslationResourcesType.simple,
      fullPath: "test/trans/b.json",
    );

    // Simulate legacy multi-selection stored in Hive
    await Hive.box("user").put(
      QuranTranslationFunction.selectedTranslationListKey,
      [t1.toMap(), t2.toMap()],
    );
    final migrated = await QuranTranslationFunction.getTranslationSelections();
    expect(migrated, isNotNull);
    expect(migrated!.length, 1);
    expect(migrated.first.fullPath, t1.fullPath);

    // Selecting t2 replaces t1 instead of appending
    await QuranTranslationFunction.setTranslationSelection(t2);
    final afterSwitch = await QuranTranslationFunction.getTranslationSelections();
    expect(afterSwitch!.length, 1);
    expect(afterSwitch.first.fullPath, t2.fullPath);

    // replaceTranslationSelections caps to 1
    await QuranTranslationFunction.replaceTranslationSelections([t1, t2]);
    final afterReplace = await QuranTranslationFunction.getTranslationSelections();
    expect(afterReplace!.length, 1);
    expect(afterReplace.first.fullPath, t1.fullPath);
  });

  test("QuranTafsirFunction enforces strict single selection and migrates legacy multi-list",
      () async {
    final b1 = TafsirBookModel(
      language: "Chinese",
      name: "经注 A",
      totalAyahs: 6236,
      hasTafsir: 6236,
      score: 100,
      fullPath: "test/tafsir/a.json",
    );
    final b2 = TafsirBookModel(
      language: "Arabic",
      name: "تفسير ب",
      totalAyahs: 6236,
      hasTafsir: 6236,
      score: 95,
      fullPath: "test/tafsir/b.json",
    );

    await Hive.box("user").put(
      QuranTafsirFunction.selectedTafsirListKey,
      [b1.toMap(), b2.toMap()],
    );
    final migrated = await QuranTafsirFunction.getTafsirSelections();
    expect(migrated, isNotNull);
    expect(migrated!.length, 1);
    expect(migrated.first.fullPath, b1.fullPath);

    await QuranTafsirFunction.setTafsirSelection(b2);
    final afterSwitch = await QuranTafsirFunction.getTafsirSelections();
    expect(afterSwitch!.length, 1);
    expect(afterSwitch.first.fullPath, b2.fullPath);

    await QuranTafsirFunction.replaceTafsirSelections([b1, b2]);
    final afterReplace = await QuranTafsirFunction.getTafsirSelections();
    expect(afterReplace!.length, 1);
    expect(afterReplace.first.fullPath, b1.fullPath);
  });

  test("mutashabihatResources keeps only the complete 3185-ayah similar_ayah dataset and collapses legacy dual selection",
      () async {
    final allEntries = mutashabihatResources.values.expand((e) => e).toList();
    expect(allEntries.length, 1);
    expect(allEntries.first["totalEntries"], 3185);
    expect(
      allEntries.first["full_path"],
      "quranic_universal_library/mutashabihat/similar_ayah.json.txt",
    );

    final oldSubset = MutashabihatBookModel(
      language: "Arabic",
      name: "旧子集",
      description: "",
      totalEntries: 1497,
      score: 100,
      fullPath:
          "quranic_universal_library/mutashabihat/mutashabihat_ul_quran.json.txt",
    );
    final fullSet = MutashabihatBookModel(
      language: "Arabic",
      name: "完整集",
      description: "",
      totalEntries: 3185,
      score: 100,
      fullPath: "quranic_universal_library/mutashabihat/similar_ayah.json.txt",
    );

    await Hive.box("user").put(
      QuranMutashabihatFunction.selectedMutashabihatListKey,
      [oldSubset.toMap(), fullSet.toMap()],
    );
    final migrated =
        await QuranMutashabihatFunction.getMutashabihatSelections();
    expect(migrated, isNotNull);
    expect(migrated!.length, 1);
    expect(migrated.first.fullPath, fullSet.fullPath);
  });
}
