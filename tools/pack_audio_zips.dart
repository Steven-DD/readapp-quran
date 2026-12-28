// Packs the 64kbps re-encoded corpus into per-surah zips for APK bundling.
// Zip entries use CompressionType.none (mp3 is incompressible; keeps packing
// fast and extraction cheap).
// Usage: dart run tools/pack_audio_zips.dart
import "dart:io";
import "package:archive/archive.dart";

void main() {
  final String srcBase = "../downloads/audio64";
  final String outBase = "assets/audio_bundled";
  Directory(outBase).createSync(recursive: true);

  int totalFiles = 0;
  int totalBytes = 0;

  for (int s = 1; s <= 114; s++) {
    final Directory dir = Directory("$srcBase/$s"); // source dirs are unpadded
    if (!dir.existsSync()) {
      stderr.writeln("MISSING surah dir $s");
      continue;
    }
    final Archive archive = Archive();
    for (final FileSystemEntity entity in dir.listSync()) {
      if (entity is! File || !entity.path.endsWith(".mp3")) continue;
      final List<int> bytes = entity.readAsBytesSync();
      final ArchiveFile f = ArchiveFile.bytes(
        entity.path.split(Platform.pathSeparator).last,
        bytes,
      )..compression = CompressionType.none;
      archive.add(f);
      totalFiles++;
      totalBytes += bytes.length;
    }
    final List<int> zipBytes = ZipEncoder().encode(archive);
    final String zipName = "${s.toString().padLeft(3, "0")}.zip";
    File("$outBase/$zipName").writeAsBytesSync(zipBytes);
    stderr.writeln("$zipName: ${archive.length} files, ${zipBytes.length ~/ 1024} KB");
  }

  stderr.writeln("TOTAL: $totalFiles files, $totalBytes bytes (~${totalBytes ~/ (1024 * 1024)} MB)");
}
