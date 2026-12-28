// Converts the authoritative Arabic-Chinese dataset into the app's
// preinstalled translation format: {"s:a": {"t": text}} per ayah.
//
// Usage: dart run tools/convert_translation.dart <input.json> <output.json>
import "dart:convert";
import "dart:io";

Future<void> main(List<String> args) async {
  final String inputPath = args.isNotEmpty ? args[0] : r"D:\quran_arabic_chinese_authoritative.json";
  final String outputPath = args.length > 1
      ? args[1]
      : "assets/preinstalled_translations/Chinese_Madinah_Reviewed_MaJian.simple.json";

  final dynamic source = jsonDecode(File(inputPath).readAsStringSync());
  final Map<String, dynamic> root = source as Map<String, dynamic>;
  final List<dynamic> surahs = root["surahs"] as List<dynamic>;

  final Map<String, Map<String, String>> out = <String, Map<String, String>>{};
  int ayahCount = 0;
  int minPage = 1 << 31, maxPage = 0;
  int lastSurah = 0, lastAyah = 0;

  for (final dynamic s in surahs) {
    final Map<String, dynamic> surah = s as Map<String, dynamic>;
    final int surahNumber = surah["number"] as int;
    for (final dynamic a in surah["ayahs"] as List<dynamic>) {
      final Map<String, dynamic> ayah = a as Map<String, dynamic>;
      final int ayahInSurah = ayah["ayah_in_surah"] as int;
      final String text = (ayah["chinese_translation"] as String?)?.trim() ?? "";
      if (text.isEmpty) {
        stderr.writeln("EMPTY translation at $surahNumber:$ayahInSurah");
      }
      final int page = ayah["page"] as int;
      if (page < minPage) minPage = page;
      if (page > maxPage) maxPage = page;
      lastSurah = surahNumber;
      lastAyah = ayahInSurah;
      out["$surahNumber:$ayahInSurah"] = <String, String>{"t": text};
      ayahCount++;
    }
  }

  final String expectedKey = "$lastSurah:$lastAyah";
  stderr.writeln("ayahs: $ayahCount");
  stderr.writeln("page range: $minPage-$maxPage");
  stderr.writeln("last ayah: $expectedKey");
  if (ayahCount != 6236) throw StateError("Expected 6236 ayahs, got $ayahCount");
  if (minPage < 1 || maxPage > 604) throw StateError("Page range out of bounds: $minPage-$maxPage");
  if (expectedKey != "114:6") throw StateError("Unexpected last ayah: $expectedKey");

  final File outputFile = File(outputPath);
  outputFile.parent.createSync(recursive: true);
  final JsonEncoder encoder = const JsonEncoder.withIndent("  ");
  outputFile.writeAsStringSync(encoder.convert(out));
  stderr.writeln("written: $outputPath (${outputFile.lengthSync()} bytes)");
}
