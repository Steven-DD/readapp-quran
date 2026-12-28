import "dart:convert";
import "dart:io";
import "package:archive/archive.dart";

void main() {
  final String raw = File(
    "../downloads/segments_abdulbasit.json.txt",
  ).readAsStringSync();
  final String json = utf8.decode(
    BZip2Decoder().decodeBytes(base64.decode(raw)),
  );
  final Map<String, dynamic> data = jsonDecode(json) as Map<String, dynamic>;
  for (final key in ["1:1", "2:255", "114:6", "36:1"]) {
    final Map<String, dynamic> v = data[key] as Map<String, dynamic>;
    final List segs = (v["segments"] as List).cast<List>();
    final int lastEnd = segs.last[2] as int;
    stdout.writeln("$key lastWordEndMs=$lastEnd words=${segs.length}");
  }
}
