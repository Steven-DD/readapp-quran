import "package:al_furkan/src/core/audio/model/recitation_info_model.dart";

/// Routes recitation downloads and streaming through China-accessible
/// Hugging Face mirrors (`hf-mirror.com` → `huggingface.co` → upstream).
///
/// - The default reciter (`Abdul Basit Abdus Samad` / `Murattal`) uses
///   single-request per-surah 64kbps ZIP archives hosted in
///   `DingAI/readapp-quran-assets`, aligned millisecond-for-millisecond with
///   the app's bundled word-by-word highlight segments.
/// - 71/88 reciters in `recitations.dart` (68 EveryAyah folders + 3 alternate
///   hosts) map directly to MD5-verified `maqra-project/*` HF datasets.
class HfAudioMirror {
  HfAudioMirror._();

  static const String mirrorHost = "https://hf-mirror.com";
  static const String originHost = "https://huggingface.co";
  static const String officialDatasetRepo = "DingAI/readapp-quran-assets";
  static const String defaultReciterZipBasePath = "audio/abdul_basit_murattal";

  static bool isDefaultZipReciter(ReciterInfoModel reciter) =>
      reciter.name == "Abdul Basit Abdus Samad" &&
      (reciter.style ?? "") == "Murattal";

  /// Candidate per-surah ZIP URLs for the default reciter (mirror first).
  static List<String> surahZipUrls(int surahNumber) {
    final padded = surahNumber.toString().padLeft(3, "0");
    return <String>[
      "$mirrorHost/datasets/$officialDatasetRepo/resolve/main/$defaultReciterZipBasePath/$padded.zip",
      "$originHost/datasets/$officialDatasetRepo/resolve/main/$defaultReciterZipBasePath/$padded.zip",
    ];
  }

  /// Verified mapping from EveryAyah folder paths to `maqra-project` HF slugs.
  static const Map<String, String> everyAyahFolderToMaqraSlug = {
    "AbdulSamad_64kbps_QuranExplorer.Com": "abdulsamad-quranexplorer-64kbps",
    "Abdul_Basit_Mujawwad_128kbps": "abdul-basit-mujawwad-128kbps",
    "Abdul_Basit_Murattal_192kbps": "abdul-basit-murattal-192kbps",
    "Abdul_Basit_Murattal_64kbps": "abdul-basit-murattal-64kbps",
    "Abdullaah_3awwaad_Al-Juhaynee_128kbps": "abdullah-awad-al-juhani-128kbps",
    "Abdullah_Basfar_192kbps": "abdullah-basfar-192kbps",
    "Abdullah_Basfar_64kbps": "abdullah-basfar-64kbps",
    "Abdullah_Matroud_128kbps": "abdullah-matroud-128kbps",
    "Abdurrahmaan_As-Sudais_192kbps": "abdurrahman-as-sudais-192kbps",
    "Abdurrahmaan_As-Sudais_64kbps": "abdurrahman-as-sudais-64kbps",
    "Abu_Bakr_Ash-Shaatree_128kbps": "abu-bakr-ash-shatri-128kbps",
    "Abu_Bakr_Ash-Shaatree_64kbps": "abu-bakr-ash-shatri-64kbps",
    "Ahmed_Neana_128kbps": "ahmed-neana-128kbps",
    "Ahmed_ibn_Ali_al-Ajamy_128kbps_ketaballah.net":
        "ahmed-al-ajmi-128kbps-ketaballah",
    "Ahmed_ibn_Ali_al-Ajamy_64kbps_QuranExplorer.Com":
        "ahmed-al-ajmi-64kbps-quranexplorer",
    "Akram_AlAlaqimy_128kbps": "akram-al-alaqimi-128kbps",
    "Alafasy_128kbps": "mishari-alafasy-128kbps",
    "Alafasy_64kbps": "mishari-alafasy-64kbps",
    "Ali_Hajjaj_AlSuesy_128kbps": "ali-hajjaj-al-suwaisi-128kbps",
    "Ali_Jaber_64kbps": "ali-jaber-64kbps",
    "Ayman_Sowaid_64kbps": "ayman-swaid-64kbps",
    "Fares_Abbad_64kbps": "fares-abbad-64kbps",
    "Ghamadi_40kbps": "saad-al-ghamdi-40kbps",
    "Hani_Rifai_192kbps": "hani-ar-rifai-192kbps",
    "Hani_Rifai_64kbps": "hani-ar-rifai-64kbps",
    "Hudhaify_128kbps": "ali-al-hudhaifi-128kbps",
    "Hudhaify_64kbps": "ali-al-hudhaifi-64kbps",
    "Husary_128kbps": "mahmoud-al-husary-murattal-128kbps",
    "Husary_128kbps_Mujawwad": "mahmoud-al-husary-mujawwad-128kbps",
    "Husary_64kbps": "mahmoud-al-husary-murattal-64kbps",
    "Husary_Muallim_128kbps": "mahmoud-al-husary-muallim-128kbps",
    "Husary_Mujawwad_64kbps": "mahmoud-al-husary-mujawwad-64kbps",
    "Ibrahim_Akhdar_32kbps": "ibrahim-al-akhdar-32kbps",
    "Karim_Mansoori_40kbps": "karim-mansouri-40kbps",
    "Khaalid_Abdullaah_al-Qahtaanee_192kbps": "khalid-al-qahtani-192kbps",
    "MaherAlMuaiqly128kbps": "maher-al-muaiqly-128kbps",
    "Maher_AlMuaiqly_64kbps": "maher-al-muaiqly-64kbps",
    "Menshawi_32kbps": "mohamed-siddiq-al-minshawi-32kbps",
    "Minshawy_Mujawwad_192kbps": "mohamed-siddiq-al-minshawi-mujawwad-192kbps",
    "Minshawy_Mujawwad_64kbps": "mohamed-siddiq-al-minshawi-mujawwad-64kbps",
    "Minshawy_Murattal_128kbps": "mohamed-siddiq-al-minshawi-murattal-128kbps",
    "Minshawy_Teacher_128kbps": "mohamed-siddiq-al-minshawi-muallim-128kbps",
    "Mohammad_al_Tablaway_128kbps": "mohammad-al-tablawi-128kbps",
    "Mohammad_al_Tablaway_64kbps": "mohammad-al-tablawi-64kbps",
    "Muhammad_AbdulKareem_128kbps": "muhammad-abdul-kareem-128kbps",
    "Muhammad_Ayyoub_128kbps": "muhammad-ayyub-128kbps",
    "Muhammad_Ayyoub_64kbps": "muhammad-ayyub-64kbps",
    "Muhammad_Jibreel_128kbps": "muhammad-jibril-128kbps",
    "Muhammad_Jibreel_64kbps": "muhammad-jibril-64kbps",
    "Muhsin_Al_Qasim_192kbps": "muhsin-al-qasim-192kbps",
    "Mustafa_Ismail_48kbps": "mustafa-ismail-48kbps",
    "Nabil_Rifa3i_48kbps": "nabil-ar-rifai-48kbps",
    "Nasser_Alqatami_128kbps": "nasser-al-qatami-128kbps",
    "Parhizgar_48kbps": "parhizgar-48kbps",
    "Sahl_Yassin_128kbps": "sahl-yassin-128kbps",
    "Salaah_AbdulRahman_Bukhatir_128kbps": "salah-bukhatir-128kbps",
    "Salah_Al_Budair_128kbps": "salah-al-budair-128kbps",
    "Saood_ash-Shuraym_128kbps": "saud-ash-shuraim-128kbps",
    "Saood_ash-Shuraym_64kbps": "saud-ash-shuraim-64kbps",
    "Yaser_Salamah_128kbps": "yasser-salamah-128kbps",
    "Yasser_Ad-Dussary_128kbps": "yasser-ad-dossari-128kbps",
    "ahmed_ibn_ali_al_ajamy_128kbps": "ahmed-al-ajmi-128kbps",
    "aziz_alili_128kbps": "aziz-alili-128kbps",
    "khalefa_al_tunaiji_64kbps": "khalifa-al-tunaiji-64kbps",
    "mahmoud_ali_al_banna_32kbps": "mahmoud-ali-al-banna-32kbps",
    "warsh/warsh_Abdul_Basit_128kbps": "warsh-abdul-basit-128kbps",
    "warsh/warsh_ibrahim_aldosary_128kbps": "warsh-ibrahim-al-dosari-128kbps",
    "warsh/warsh_yassin_al_jazaery_64kbps": "warsh-yassin-al-jazairi-64kbps",
  };

  /// Mapping for non-EveryAyah host links in `recitations.dart`.
  static const Map<String, String> exactLinkToMaqraSlug = {
    "https://verses.quran.foundation/AbdulBaset/Mujawwad/mp3":
        "abdul-basit-mujawwad-128kbps",
    "https://verses.quran.foundation/Minshawi/Mujawwad/mp3":
        "mohamed-siddiq-al-minshawi-mujawwad-192kbps",
    "https://mirrors.quranicaudio.com/everyayah/Mohammad_al_Tablaway_128kbps":
        "mohammad-al-tablawi-128kbps",
  };

  static String? resolveMaqraSlug(String reciterLink) {
    final normalized = reciterLink.trim().replaceFirst(RegExp(r"/+$"), "");
    final exact = exactLinkToMaqraSlug[normalized];
    if (exact != null) return exact;

    const marker = "everyayah.com/data/";
    final idx = normalized.indexOf(marker);
    if (idx == -1) return null;
    final folder = normalized.substring(idx + marker.length);
    return everyAyahFolderToMaqraSlug[folder];
  }

  /// Ordered candidate URLs for streaming or downloading a single ayah:
  /// `[hf-mirror, huggingface, original]` when mapped, otherwise `[original]`.
  static List<String> candidateAyahUrls(
    String ayahKey,
    ReciterInfoModel reciter,
  ) {
    final sections = ayahKey.split(":");
    final ayahId =
        "${sections[0].padLeft(3, '0')}${sections[1].padLeft(3, '0')}";
    final baseLink = reciter.link.trim().replaceFirst(RegExp(r"/+$"), "");
    final originalUrl = "$baseLink/$ayahId.mp3";

    final slug = resolveMaqraSlug(baseLink);
    if (slug == null) {
      return <String>[originalUrl];
    }

    return <String>[
      "$mirrorHost/datasets/maqra-project/$slug/resolve/main/$ayahId.mp3",
      "$originHost/datasets/maqra-project/$slug/resolve/main/$ayahId.mp3",
      originalUrl,
    ];
  }

  /// Preferred single URL for streaming playback (`hf-mirror.com` when mapped).
  static String preferredAyahUrl(String ayahKey, ReciterInfoModel reciter) =>
      candidateAyahUrls(ayahKey, reciter).first;
}
