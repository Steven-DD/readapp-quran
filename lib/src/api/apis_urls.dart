import "package:al_furkan/src/platform_services.dart" as platform_services;
import "package:dio/dio.dart" as dio;

class ApisUrls {
  static String baseRender = "https://quran-backend-7hyd.onrender.com/";
  static String baseVercel = "https://quran-backend-delta.vercel.app/";
  static String basePrayerTime = "https://api.aladhan.com/v1/";

  /// Hugging Face dataset mirrors (China-accessible first, then HF origin).
  static const String hfMirrorResourcesBase =
      "https://hf-mirror.com/datasets/DingAI/readapp-quran-assets/resolve/main/resources/";
  static const String hfOriginResourcesBase =
      "https://huggingface.co/datasets/DingAI/readapp-quran-assets/resolve/main/resources/";
  static const String hfMirrorWordInfoBase =
      "https://hf-mirror.com/datasets/DingAI/readapp-quran-assets/resolve/main/word_info/";
  static const String hfOriginWordInfoBase =
      "https://huggingface.co/datasets/DingAI/readapp-quran-assets/resolve/main/word_info/";

  static int _preferredMirrorIndex = 0;

  static final dio.Dio _client = dio.Dio(
    dio.BaseOptions(
      connectTimeout: const Duration(seconds: 12),
      receiveTimeout: const Duration(seconds: 45),
    ),
  );

  /// Deterministic server selection — try Vercel first (more reliable),
  /// then Render as fallback. Random selection caused intermittent failures.
  static String get base {
    if (platform_services.getPlatform() ==
            platform_services.PlatformOwn.isWasm ||
        platform_services.getPlatform() ==
            platform_services.PlatformOwn.isWeb) {
      return baseVercel;
    }
    return baseVercel;
  }

  /// Fallback CDN URLs for resources not available on the primary backend.
  /// These are served from GitHub raw content (plain JSON, not BZip2).
  static const String cdnGitHub = "https://raw.githubusercontent.com/";

  /// Mutashabihat fallback (Waqar144/Quran_Mutashabihat_Data)
  static const String fallbackMutashabihat =
      "${cdnGitHub}Waqar144/Quran_Mutashabihat_Data/master/mutashabiha_data.json";

  /// Transliteration fallback (risan/quran-json)
  static const String fallbackTransliteration =
      "${cdnGitHub}risan/quran-json/main/dist/quran_transliteration.json";

  /// Candidate URLs for any relative catalog resource path:
  /// `[hf-mirror, huggingface, vercel, render]`.
  static List<String> candidateResourceUrls(String relativePath) {
    final clean = relativePath.trim().replaceFirst(RegExp(r"^/+"), "");
    return <String>[
      "$hfMirrorResourcesBase$clean",
      "$hfOriginResourcesBase$clean",
      "$baseVercel$clean",
      "$baseRender$clean",
    ];
  }

  /// Candidate URLs for Mutashabihat plain-JSON fallback.
  static List<String> get candidateFallbackMutashabihatUrls => <String>[
        "${hfMirrorResourcesBase}fallbacks/mutashabiha_data.json",
        "${hfOriginResourcesBase}fallbacks/mutashabiha_data.json",
        fallbackMutashabihat,
      ];

  /// Candidate URLs for Transliteration plain-JSON fallback.
  static List<String> get candidateFallbackTransliterationUrls => <String>[
        "${hfMirrorResourcesBase}fallbacks/quran_transliteration.json",
        "${hfOriginResourcesBase}fallbacks/quran_transliteration.json",
        fallbackTransliteration,
      ];

  /// Candidate URLs for WordInfo zip archives (`word_qeraat.zip`, etc.).
  static List<String> wordInfoZipUrls(String zipName, String upstreamUrl) =>
      <String>[
        "$hfMirrorWordInfoBase$zipName",
        "$hfOriginWordInfoBase$zipName",
        upstreamUrl,
      ];

  /// Returns true when a server responded with an HTML error/fallback page.
  static bool isHtmlResponse(dio.Response<dynamic> response) {
    final ctype = (response.headers.value("content-type") ?? "").toLowerCase();
    if (ctype.contains("text/html")) return true;
    final data = response.data;
    if (data is String) {
      return data.trimLeft().startsWith("<");
    }
    return false;
  }

  /// Fetches a relative catalog resource with sticky multi-mirror fallback,
  /// automatically skipping non-200 or HTML error responses.
  static Future<dio.Response<dynamic>> getResourceWithFallback(
    String relativePath, {
    dio.ProgressCallback? onReceiveProgress,
    dio.ResponseType? responseType,
  }) async {
    final urls = candidateResourceUrls(relativePath);
    final startIdx = _preferredMirrorIndex.clamp(0, urls.length - 1);
    final order = <int>[
      startIdx,
      for (int i = 0; i < urls.length; i++)
        if (i != startIdx) i,
    ];

    Object? lastError;
    for (final idx in order) {
      try {
        final response = await _client.get<dynamic>(
          urls[idx],
          options: responseType != null
              ? dio.Options(responseType: responseType)
              : null,
          onReceiveProgress: onReceiveProgress,
        );
        if (response.statusCode == 200 && !isHtmlResponse(response)) {
          _preferredMirrorIndex = idx;
          return response;
        }
        lastError = Exception(
          "Invalid response (status=${response.statusCode}, html=${isHtmlResponse(response)}) from ${urls[idx]}",
        );
      } catch (e) {
        lastError = e;
      }
    }
    throw lastError ?? Exception("Failed to fetch $relativePath");
  }

  /// Fetches from an explicit ordered list of candidate URLs.
  static Future<dio.Response<dynamic>> getFromUrlsWithFallback(
    List<String> urls, {
    dio.ProgressCallback? onReceiveProgress,
    dio.ResponseType? responseType,
  }) async {
    Object? lastError;
    for (final url in urls) {
      try {
        final response = await _client.get<dynamic>(
          url,
          options: responseType != null
              ? dio.Options(responseType: responseType)
              : null,
          onReceiveProgress: onReceiveProgress,
        );
        if (response.statusCode == 200 && !isHtmlResponse(response)) {
          return response;
        }
        lastError = Exception(
          "Invalid response (status=${response.statusCode}) from $url",
        );
      } catch (e) {
        lastError = e;
      }
    }
    throw lastError ?? Exception("All mirror URLs failed");
  }

  /// Sends HEAD requests across candidate URLs and returns the first valid content-length.
  static Future<int?> headContentLengthWithFallback(List<String> urls) async {
    for (final url in urls) {
      try {
        final response = await _client.head<dynamic>(url);
        if (response.statusCode == 200) {
          final raw = response.headers.value("content-length");
          final bytes = raw == null ? null : int.tryParse(raw);
          if (bytes != null && bytes > 0) return bytes;
        }
      } catch (_) {}
    }
    return null;
  }
}
