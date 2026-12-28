// Cleans the bundled Chinese tafsir dataset and converts it to the dual-key
// format {"t": text, "text": text} so BOTH readers work:
//   - tafsir_view (full screen)  reads data["text"]
//   - library sheet (in-mushaf)  reads data["t"]
// Cleaning rules:
//   1. strip leading sentence-split artifacts (、 ， 。 ；
//   2. drop orphan trailing 」” quotes without a matching opener
//   3. half-width , ; : ? ! -> full-width when adjacent to CJK (digit guard)
// Usage: dart run tools/clean_zh_tafsir.dart <in> <out>
import "dart:convert";
import "dart:io";
import "package:archive/archive.dart";

final RegExp leadingJunk = RegExp(r"^[、，。；\s]+");
final RegExp cjk = RegExp(r"[\u4e00-\u9fff\u3000-\u303f\uff01-\uff5e]");

String cleanText(String text) {
  String t = text.trim();
  // 1) leading sentence-split leftovers
  t = t.replaceFirst(leadingJunk, "");
  // 2) orphan trailing quote
  if (t.endsWith("”") && !t.contains("“")) {
    t = t.substring(0, t.length - 1);
  }
  if (t.endsWith("」") && !t.contains("「")) {
    t = t.substring(0, t.length - 1);
  }
  // 3) half-width -> full-width when beside CJK (digit guard for ,)
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < t.length; i++) {
    final String c = t[i];
    final String prev = i > 0 ? t[i - 1] : "";
    final String next = i < t.length - 1 ? t[i + 1] : "";
    final bool prevCjk = cjk.hasMatch(prev);
    final bool nextCjk = cjk.hasMatch(next);
    String mapped = c;
    if (c == "," && !RegExp(r"\d").hasMatch(prev) && !RegExp(r"\d").hasMatch(next)) {
      mapped = "，";
    } else if (c == ";" && (prevCjk || nextCjk)) {
      mapped = "；";
    } else if (c == "?" && (prevCjk || nextCjk)) {
      mapped = "？";
    } else if (c == "!" && (prevCjk || nextCjk)) {
      mapped = "！";
    } else if (c == ":" && (prevCjk || nextCjk)) {
      mapped = "：";
    }
    out.write(mapped);
  }
  return out.toString().trim();
}

void main(List<String> args) {
  final String input = args[0];
  final String output = args[1];

  final String raw = File(input).readAsStringSync();
  final String json = utf8.decode(BZip2Decoder().decodeBytes(base64.decode(raw)));
  final Map<String, dynamic> data = jsonDecode(json) as Map<String, dynamic>;

  final Map<String, Map<String, String>> cleaned = {};
  int emptyAfterClean = 0;
  for (final entry in data.entries) {
    final dynamic v = entry.value;
    String text = "";
    if (v is Map) {
      text = (v["t"] ?? v["text"] ?? "").toString();
    } else if (v is String) {
      text = v;
    }
    text = cleanText(text);
    if (text.isEmpty) {
      emptyAfterClean++;
      continue;
    }
    cleaned[entry.key] = {"t": text, "text": text};
  }

  stderr.writeln("in: ${data.length}, out: ${cleaned.length}, empty: $emptyAfterClean");

  final String payload = jsonEncode(cleaned);
  final String encoded = base64.encode(BZip2Encoder().encode(utf8.encode(payload)));
  File(output).writeAsStringSync(encoded);
  stderr.writeln("written: $output (${encoded.length} bytes)");
}
