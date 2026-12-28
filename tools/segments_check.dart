// One-off check: decode the bundled segments dataset (base64+bz2) and print
// timing of a few ayahs to compare against mp3 durations.
// Usage: dart run tools/segments_check.dart
import "dart:convert";
import "dart:io";
import "package:archive/archive.dart";

void main() {
  final String raw = File("../downloads/segments_abdulbasit.json.txt").readAsStringSync();
  final String json = utf8.decode(BZip2Decoder().decodeBytes(base64.decode(raw)));
  final Map<String, dynamic> data = jsonDecode(json) as Map<String, dynamic>;
  stderr.writeln("ayahs in segments: ${data.length}");

  for (final key in ["1:1", "2:255", "114:6"]) {
    final dynamic v = data[key];
    if (v == null) {
      stderr.writeln("$key: MISSING");
      continue;
    }
    // Structure unknown: print compactly.
    final String preview = jsonEncode(v);
    stderr.writeln("$key: ${preview.length > 220 ? preview.substring(0, 220) : preview}");
    // Try to find the last timing value if list of [start,end,...]
    if (v is List && v.isNotEmpty) {
      final dynamic last = v.last;
      stderr.writeln("$key lastWord: ${jsonEncode(last)}");
    }
  }
}
