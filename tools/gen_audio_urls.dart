// Generates the download URL list for all 6236 ayah audio files
// (quran.foundation, AbdulBaset Murattal — the exact master the app's
// segment timings were built against).
// Usage: dart run tools/gen_audio_urls.dart > ../audio_urls.txt
import "dart:io";

void main() {
  final String src = File(
    "lib/src/resources/quran_resources/quran_ayah_count.dart",
  ).readAsStringSync();
  final RegExp numRe = RegExp(r"(\d+)");
  final List<int> counts = numRe
      .allMatches(src)
      .map((m) => int.parse(m.group(1)!))
      .where((n) => n >= 3 && n <= 286)
      .toList();

  if (counts.length != 114 || counts.first != 7 || counts.last != 6) {
    stderr.writeln(
      "WARNING: parsed ${counts.length} surah counts; first=${counts.isNotEmpty ? counts.first : '-'}, last=${counts.isNotEmpty ? counts.last : '-'}",
    );
  }

  final StringBuffer out = StringBuffer();
  int total = 0;
  for (int s = 1; s <= 114 && s <= counts.length; s++) {
    final int count = counts[s - 1];
    for (int a = 1; a <= count; a++) {
      final String id =
          "${s.toString().padLeft(3, '0')}${a.toString().padLeft(3, '0')}";
      out.writeln(
        "https://verses.quran.foundation/AbdulBaset/Murattal/mp3/$id.mp3\tdownloads/audio/$s/${a.toString().padLeft(3, '0')}.mp3",
      );
      total++;
    }
  }
  stdout.write(out.toString());
  stderr.writeln("total files: $total");
}
