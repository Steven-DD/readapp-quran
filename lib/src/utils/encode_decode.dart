import "package:archive/archive.dart";
import "dart:convert";

String decodeBZip2String(String compressedText) {
  final compressedBytes = base64.decode(compressedText);
  final decompressedBytes = BZip2Decoder().decodeBytes(compressedBytes);
  return utf8.decode(decompressedBytes);
}
