import "package:al_furkan/src/api/apis_urls.dart";
import "package:dio/dio.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("candidateResourceUrls orders HF mirror -> HF origin -> Vercel -> Render",
      () {
    final urls = ApisUrls.candidateResourceUrls(
      "/quranic_universal_library/compressed_tafsir/Chinese/Abridged_Explanation_of_the_Quran.json.txt",
    );
    expect(urls.length, 4);
    expect(
      urls[0],
      "https://hf-mirror.com/datasets/DingAI/readapp-quran-assets/resolve/main/resources/quranic_universal_library/compressed_tafsir/Chinese/Abridged_Explanation_of_the_Quran.json.txt",
    );
    expect(
      urls[1],
      "https://huggingface.co/datasets/DingAI/readapp-quran-assets/resolve/main/resources/quranic_universal_library/compressed_tafsir/Chinese/Abridged_Explanation_of_the_Quran.json.txt",
    );
    expect(
      urls[2],
      "https://quran-backend-delta.vercel.app/quranic_universal_library/compressed_tafsir/Chinese/Abridged_Explanation_of_the_Quran.json.txt",
    );
    expect(
      urls[3],
      "https://quran-backend-7hyd.onrender.com/quranic_universal_library/compressed_tafsir/Chinese/Abridged_Explanation_of_the_Quran.json.txt",
    );
  });

  test("fallback and word-info URL lists prioritize hf-mirror.com", () {
    expect(
      ApisUrls.candidateFallbackMutashabihatUrls.first,
      "https://hf-mirror.com/datasets/DingAI/readapp-quran-assets/resolve/main/resources/fallbacks/mutashabiha_data.json",
    );
    expect(
      ApisUrls.candidateFallbackTransliterationUrls.first,
      "https://hf-mirror.com/datasets/DingAI/readapp-quran-assets/resolve/main/resources/fallbacks/quran_transliteration.json",
    );
    expect(
      ApisUrls.wordInfoZipUrls(
        "word_eerab.zip",
        "https://github.com/example/word_eerab.zip",
      ),
      equals(<String>[
        "https://hf-mirror.com/datasets/DingAI/readapp-quran-assets/resolve/main/word_info/word_eerab.zip",
        "https://huggingface.co/datasets/DingAI/readapp-quran-assets/resolve/main/word_info/word_eerab.zip",
        "https://github.com/example/word_eerab.zip",
      ]),
    );
  });

  test("isHtmlResponse detects HTML error pages and ignores valid payloads", () {
    final htmlBody = Response<dynamic>(
      requestOptions: RequestOptions(path: "/test"),
      data: "  <!DOCTYPE html><html>404</html>",
    );
    final htmlHeader = Response<dynamic>(
      requestOptions: RequestOptions(path: "/test"),
      headers: Headers.fromMap({
        "content-type": ["text/html; charset=utf-8"],
      }),
      data: "ok",
    );
    final validBzip = Response<dynamic>(
      requestOptions: RequestOptions(path: "/test"),
      headers: Headers.fromMap({
        "content-type": ["text/plain"],
      }),
      data: "QlpoOTFBWSZTWQ==",
    );
    expect(ApisUrls.isHtmlResponse(htmlBody), isTrue);
    expect(ApisUrls.isHtmlResponse(htmlHeader), isTrue);
    expect(ApisUrls.isHtmlResponse(validBzip), isFalse);
  });
}
