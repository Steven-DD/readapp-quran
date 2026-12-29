import "package:al_furkan/src/core/audio/model/recitation_info_model.dart";
import "package:al_furkan/src/core/audio/player/audio_player_manager.dart";
import "package:al_furkan/src/core/audio/services/hf_audio_mirror.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  ReciterInfoModel makeReciter({
    required String name,
    String? style = "Murattal",
    required String link,
  }) =>
      ReciterInfoModel(
        name: name,
        style: style,
        link: link,
      );

  test("identifies default Abdul Basit Murattal reciter for ZIP fast path", () {
    expect(
      HfAudioMirror.isDefaultZipReciter(
        makeReciter(
          name: "Abdul Basit Abdus Samad",
          style: "Murattal",
          link: "https://everyayah.com/data/Abdul_Basit_Murattal_192kbps",
        ),
      ),
      isTrue,
    );
    expect(
      HfAudioMirror.isDefaultZipReciter(
        makeReciter(
          name: "Abdul Basit Abdus Samad",
          style: "Mujawwad",
          link: "https://verses.quran.foundation/AbdulBaset/Mujawwad/mp3",
        ),
      ),
      isFalse,
    );
    expect(
      HfAudioMirror.isDefaultZipReciter(
        makeReciter(
          name: "Mishari Rashid Alafasy",
          style: "Murattal",
          link: "https://everyayah.com/data/Alafasy_128kbps",
        ),
      ),
      isFalse,
    );
  });

  test("builds padded surah ZIP URLs with hf-mirror first", () {
    expect(
      HfAudioMirror.surahZipUrls(1),
      equals(<String>[
        "https://hf-mirror.com/datasets/DingAI/readapp-quran-assets/resolve/main/audio/abdul_basit_murattal/001.zip",
        "https://huggingface.co/datasets/DingAI/readapp-quran-assets/resolve/main/audio/abdul_basit_murattal/001.zip",
      ]),
    );
    expect(
      HfAudioMirror.surahZipUrls(114).first,
      endsWith("/114.zip"),
    );
  });

  test("contains verified 68 EveryAyah + 3 alternate host mappings", () {
    expect(HfAudioMirror.everyAyahFolderToMaqraSlug.length, 68);
    expect(HfAudioMirror.exactLinkToMaqraSlug.length, 3);
    for (final slug in [
      ...HfAudioMirror.everyAyahFolderToMaqraSlug.values,
      ...HfAudioMirror.exactLinkToMaqraSlug.values,
    ]) {
      expect(slug, matches(RegExp(r"^[a-z0-9-]+$")));
    }
  });

  test("routes EveryAyah and alternate host reciters through HF mirrors", () {
    final alafasy = makeReciter(
      name: "Mishari Rashid Alafasy",
      link: "https://everyayah.com/data/Alafasy_128kbps/",
    );
    expect(
      HfAudioMirror.candidateAyahUrls("2:255", alafasy),
      equals(<String>[
        "https://hf-mirror.com/datasets/maqra-project/mishari-alafasy-128kbps/resolve/main/002255.mp3",
        "https://huggingface.co/datasets/maqra-project/mishari-alafasy-128kbps/resolve/main/002255.mp3",
        "https://everyayah.com/data/Alafasy_128kbps/002255.mp3",
      ]),
    );
    expect(
      AudioPlayerManager.getUrlOfAudioFromAyahKey("2:255", alafasy),
      "https://hf-mirror.com/datasets/maqra-project/mishari-alafasy-128kbps/resolve/main/002255.mp3",
    );

    final mujawwad = makeReciter(
      name: "Abdul Basit Abdus Samad",
      style: "Mujawwad",
      link: "https://verses.quran.foundation/AbdulBaset/Mujawwad/mp3",
    );
    expect(
      HfAudioMirror.candidateAyahUrls("1:1", mujawwad).first,
      "https://hf-mirror.com/datasets/maqra-project/abdul-basit-mujawwad-128kbps/resolve/main/001001.mp3",
    );

    final tablawi = makeReciter(
      name: "Mohammad al-Tablawi",
      link:
          "https://mirrors.quranicaudio.com/everyayah/Mohammad_al_Tablaway_128kbps/",
    );
    expect(
      HfAudioMirror.candidateAyahUrls("1:1", tablawi).first,
      "https://hf-mirror.com/datasets/maqra-project/mohammad-al-tablawi-128kbps/resolve/main/001001.mp3",
    );
  });

  test("falls back cleanly to original URL for unmapped reciters", () {
    final unmapped = makeReciter(
      name: "Custom Reciter",
      link: "https://everyayah.com/data/Bandar_Baleela_128kbps",
    );
    expect(
      HfAudioMirror.candidateAyahUrls("1:7", unmapped),
      equals(<String>[
        "https://everyayah.com/data/Bandar_Baleela_128kbps/001007.mp3",
      ]),
    );
  });
}
