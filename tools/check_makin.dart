import "dart:convert";
import "dart:io";
import "package:archive/archive.dart";

void main(List<String> args) {
  final String raw = File(args[0]).readAsStringSync();
  stderr.writeln("raw length: ${raw.length}, head: ${raw.substring(0, raw.length > 40 ? 40 : raw.length)}");
  try {
    final String json = utf8.decode(BZip2Decoder().decodeBytes(base64.decode(raw)));
    final Map<String, dynamic> data = jsonDecode(json) as Map<String, dynamic>;
    stderr.writeln("decoded ayah keys: ${data.length}");
    final keys = data.keys.take(3).toList();
    for (final k in keys) {
      stderr.writeln("$k => ${jsonEncode(data[k]).length > 120 ? jsonEncode(data[k]).substring(0, 120) : jsonEncode(data[k])}");
    }
    stderr.writeln("has 1:1: ${data.containsKey('1:1')} | has 114:6: ${data.containsKey('114:6')} | has 2:255: ${data.containsKey('2:255')}");
  } catch (e) {
    stderr.writeln("decode failed: $e");
    stderr.writeln("as text: ${raw.substring(0, raw.length > 200 ? 200 : raw.length)}");
  }
}
