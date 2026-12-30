import "package:al_furkan/src/screen/azkar/services/azkar_audio_service.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  group("AzkarAudioService", () {
    test("candidateUrls prioritizes hf-mirror.com then huggingface.co", () {
      final urls = AzkarAudioService.candidateUrls("azkar/audio/75.mp3");
      expect(urls, <String>[
        "https://hf-mirror.com/datasets/DingAI/readapp-quran-assets/resolve/main/azkar/audio/75.mp3",
        "https://huggingface.co/datasets/DingAI/readapp-quran-assets/resolve/main/azkar/audio/75.mp3",
      ]);
    });

    test("candidateUrls strips leading slashes and rejects empty input", () {
      expect(AzkarAudioService.candidateUrls("   "), isEmpty);
      expect(
        AzkarAudioService.candidateUrls("/azkar/audio/1.mp3").first,
        "https://hf-mirror.com/datasets/DingAI/readapp-quran-assets/resolve/main/azkar/audio/1.mp3",
      );
    });

    test("cacheFileName normalizes path separators and unsafe characters", () {
      expect(AzkarAudioService.cacheFileName("azkar/audio/75.mp3"), "75.mp3");
      expect(
        AzkarAudioService.cacheFileName(r"azkar\audio\track 1?.mp3"),
        "track_1_.mp3",
      );
    });

    test("lazy AudioPlayer allows create and dispose without platform plugins", () async {
      final service = AzkarAudioService();
      expect(service.state.value.status, AzkarAudioStatus.idle);
      await service.stop();
      await service.dispose();
    });
  });
}
