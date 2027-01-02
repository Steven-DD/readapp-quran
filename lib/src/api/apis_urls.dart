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
  static const String hfMirrorReleasesBase =
      "https://hf-mirror.com/datasets/DingAI/readapp-quran-assets/resolve/main/releases/android/";
  static const String hfOriginReleasesBase =
      "https://huggingface.co/datasets/DingAI/readapp-quran-assets/resolve/main/releases/android/";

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

  /// Candidate URLs for WordInfo zip archives (`word_qeraat.zip`, etc.).
  static List<String> wordInfoZipUrls(String zipName, String upstreamUrl) =>
      <String>[
        "$hfMirrorWordInfoBase$zipName",
        "$hfOriginWordInfoBase$zipName",
        upstreamUrl,
      ];

  /// Candidate URLs for Android release artifacts under `releases/android/`.
  /// Accepts either a relative path (e.g. `patches/8050-to-8060.patch`) or a
  /// full `http(s)` URL.
  static List<String> candidateReleaseUrls(
    String pathOrUrl, {
    List<String> extraFallbacks = const <String>[],
  }) {
    final trimmed = pathOrUrl.trim();
    if (trimmed.startsWith("http://") || trimmed.startsWith("https://")) {
      return <String>[trimmed, ...extraFallbacks];
    }
    final clean = trimmed.replaceFirst(RegExp(r"^/+"), "");
    return <String>[
      "$hfMirrorReleasesBase$clean",
      "$hfOriginReleasesBase$clean",
      ...extraFallbacks,
    ];
  }

  /// Candidate URLs for the Android update manifest JSON.
  static List<String> candidateUpdateManifestUrls({int? cacheBuster}) {
    final suffix = cacheBuster != null ? "?_t=$cacheBuster" : "";
    return candidateReleaseUrls("manifest.json")
        .map((url) => "$url$suffix")
        .toList(growable: false);
  }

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
