import "package:flutter/foundation.dart";

@immutable
class AppUpdateFullPackage {
  final String url;
  final int size;
  final String sha256;
  final List<String> fallbackUrls;

  const AppUpdateFullPackage({
    required this.url,
    required this.size,
    required this.sha256,
    this.fallbackUrls = const <String>[],
  });

  factory AppUpdateFullPackage.fromJson(Map<String, dynamic> json) {
    final rawFallbacks = json["fallbackUrls"];
    return AppUpdateFullPackage(
      url: (json["url"] as String? ?? "").trim(),
      size: _asInt(json["size"]),
      sha256: (json["sha256"] as String? ?? "").trim().toLowerCase(),
      fallbackUrls: rawFallbacks is List
          ? rawFallbacks
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList(growable: false)
          : const <String>[],
    );
  }

  bool get isValid => url.isNotEmpty && size > 0 && sha256.length == 64;
}

@immutable
class AppUpdatePatch {
  final String fromVersionName;
  final int fromVersionCode;
  final String baseSha256;
  final String patchUrl;
  final int patchSize;
  final String patchSha256;
  final String targetSha256;

  const AppUpdatePatch({
    required this.fromVersionName,
    required this.fromVersionCode,
    required this.baseSha256,
    required this.patchUrl,
    required this.patchSize,
    required this.patchSha256,
    required this.targetSha256,
  });

  factory AppUpdatePatch.fromJson(Map<String, dynamic> json) {
    return AppUpdatePatch(
      fromVersionName: (json["fromVersionName"] as String? ?? "").trim(),
      fromVersionCode: _asInt(json["fromVersionCode"]),
      baseSha256: (json["baseSha256"] as String? ?? "").trim().toLowerCase(),
      patchUrl: (json["patchUrl"] as String? ?? "").trim(),
      patchSize: _asInt(json["patchSize"]),
      patchSha256: (json["patchSha256"] as String? ?? "").trim().toLowerCase(),
      targetSha256:
          (json["targetSha256"] as String? ?? "").trim().toLowerCase(),
    );
  }

  bool get isValid =>
      baseSha256.length == 64 &&
      patchUrl.isNotEmpty &&
      patchSize > 0 &&
      patchSha256.length == 64 &&
      targetSha256.length == 64;
}

@immutable
class AppUpdateManifest {
  final String latestVersionName;
  final int latestVersionCode;
  final int minSupportedVersionCode;
  final bool forceUpdate;
  final String? publishedAt;
  final List<String> releaseNotes;
  final AppUpdateFullPackage fullApk;
  final List<AppUpdatePatch> patches;

  const AppUpdateManifest({
    required this.latestVersionName,
    required this.latestVersionCode,
    required this.minSupportedVersionCode,
    required this.forceUpdate,
    required this.publishedAt,
    required this.releaseNotes,
    required this.fullApk,
    required this.patches,
  });

  factory AppUpdateManifest.fromJson(Map<String, dynamic> json) {
    final fullRaw = json["fullApk"];
    if (fullRaw is! Map) {
      throw const FormatException("Manifest missing fullApk object");
    }
    final notesRaw = json["releaseNotes"];
    final patchesRaw = json["patches"];
    final manifest = AppUpdateManifest(
      latestVersionName: (json["latestVersionName"] as String? ?? "").trim(),
      latestVersionCode: _asInt(json["latestVersionCode"]),
      minSupportedVersionCode: _asInt(json["minSupportedVersionCode"]),
      forceUpdate: json["forceUpdate"] == true,
      publishedAt: (json["publishedAt"] as String?)?.trim(),
      releaseNotes: notesRaw is List
          ? notesRaw
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList(growable: false)
          : const <String>[],
      fullApk: AppUpdateFullPackage.fromJson(
        Map<String, dynamic>.from(fullRaw),
      ),
      patches: patchesRaw is List
          ? patchesRaw
              .whereType<Map>()
              .map(
                (m) => AppUpdatePatch.fromJson(Map<String, dynamic>.from(m)),
              )
              .where((p) => p.isValid)
              .toList(growable: false)
          : const <AppUpdatePatch>[],
    );
    if (manifest.latestVersionName.isEmpty ||
        manifest.latestVersionCode <= 0 ||
        !manifest.fullApk.isValid) {
      throw const FormatException("Manifest missing required release fields");
    }
    return manifest;
  }

  /// Returns the matching binary patch only when the installed APK's exact
  /// SHA-256 matches `baseSha256`, the target matches `fullApk.sha256`, and
  /// the patch is strictly smaller than the full APK.
  AppUpdatePatch? findMatchingPatch(String localBaseSha256) {
    final normalizedLocal = localBaseSha256.trim().toLowerCase();
    if (normalizedLocal.length != 64) return null;
    for (final patch in patches) {
      if (patch.baseSha256 == normalizedLocal &&
          patch.targetSha256 == fullApk.sha256 &&
          patch.patchSize > 0 &&
          patch.patchSize < fullApk.size) {
        return patch;
      }
    }
    return null;
  }
}

@immutable
class BaseApkInfo {
  final String sourceDir;
  final int baseSize;
  final String baseSha256;
  final List<String> supportedAbis;
  final bool canRequestPackageInstalls;
  final String updatesCacheDir;

  const BaseApkInfo({
    required this.sourceDir,
    required this.baseSize,
    required this.baseSha256,
    required this.supportedAbis,
    required this.canRequestPackageInstalls,
    required this.updatesCacheDir,
  });

  factory BaseApkInfo.fromMap(Map<Object?, Object?> map) {
    final rawAbis = map["supportedAbis"];
    return BaseApkInfo(
      sourceDir: (map["sourceDir"] as String? ?? "").trim(),
      baseSize: _asInt(map["baseSize"]),
      baseSha256: (map["baseSha256"] as String? ?? "").trim().toLowerCase(),
      supportedAbis: rawAbis is List
          ? rawAbis.map((e) => e.toString()).toList(growable: false)
          : const <String>[],
      canRequestPackageInstalls: map["canRequestPackageInstalls"] == true,
      updatesCacheDir: (map["updatesCacheDir"] as String? ?? "").trim(),
    );
  }
}

@immutable
class AppUpdateAvailableInfo {
  final String currentVersionName;
  final int currentVersionCode;
  final AppUpdateManifest manifest;
  final AppUpdatePatch? matchedPatch;
  final bool forceUpdate;
  final String updatesCacheDir;

  const AppUpdateAvailableInfo({
    required this.currentVersionName,
    required this.currentVersionCode,
    required this.manifest,
    required this.matchedPatch,
    required this.forceUpdate,
    required this.updatesCacheDir,
  });

  bool get isIncremental => matchedPatch != null;

  int get downloadSize => matchedPatch?.patchSize ?? manifest.fullApk.size;

  int get savedBytes {
    final patch = matchedPatch;
    if (patch == null) return 0;
    final diff = manifest.fullApk.size - patch.patchSize;
    return diff < 0 ? 0 : diff;
  }
}

enum AppUpdateStage {
  idle,
  checking,
  upToDate,
  available,
  downloading,
  patching,
  verifying,
  needPermission,
  readyToInstall,
  error,
}

enum UpdateCheckOutcome {
  available,
  upToDate,
  skipped,
  unsupportedPlatform,
  error,
}

@immutable
class AppUpdateState {
  final AppUpdateStage stage;
  final bool autoCheckEnabled;
  final String currentVersionName;
  final int currentVersionCode;
  final int ignoredVersionCode;
  final AppUpdateAvailableInfo? availableUpdate;
  final double? progress;
  final int downloadedBytes;
  final int totalBytes;
  final bool usingIncremental;
  final String? fallbackNotice;
  final String? readyApkPath;
  final String? errorMessage;
  final DateTime? lastCheckedAt;

  const AppUpdateState({
    this.stage = AppUpdateStage.idle,
    this.autoCheckEnabled = true,
    this.currentVersionName = "",
    this.currentVersionCode = 0,
    this.ignoredVersionCode = -1,
    this.availableUpdate,
    this.progress,
    this.downloadedBytes = 0,
    this.totalBytes = 0,
    this.usingIncremental = false,
    this.fallbackNotice,
    this.readyApkPath,
    this.errorMessage,
    this.lastCheckedAt,
  });

  bool get isIgnoredForBadge {
    final update = availableUpdate;
    if (update == null || update.forceUpdate) return false;
    return ignoredVersionCode == update.manifest.latestVersionCode;
  }

  bool get hasBadge => availableUpdate != null && !isIgnoredForBadge;

  AppUpdateState copyWith({
    AppUpdateStage? stage,
    bool? autoCheckEnabled,
    String? currentVersionName,
    int? currentVersionCode,
    int? ignoredVersionCode,
    AppUpdateAvailableInfo? availableUpdate,
    bool clearAvailableUpdate = false,
    double? progress,
    bool clearProgress = false,
    int? downloadedBytes,
    int? totalBytes,
    bool? usingIncremental,
    String? fallbackNotice,
    bool clearFallbackNotice = false,
    String? readyApkPath,
    bool clearReadyApkPath = false,
    String? errorMessage,
    bool clearErrorMessage = false,
    DateTime? lastCheckedAt,
  }) {
    return AppUpdateState(
      stage: stage ?? this.stage,
      autoCheckEnabled: autoCheckEnabled ?? this.autoCheckEnabled,
      currentVersionName: currentVersionName ?? this.currentVersionName,
      currentVersionCode: currentVersionCode ?? this.currentVersionCode,
      ignoredVersionCode: ignoredVersionCode ?? this.ignoredVersionCode,
      availableUpdate: clearAvailableUpdate
          ? null
          : (availableUpdate ?? this.availableUpdate),
      progress: clearProgress ? null : (progress ?? this.progress),
      downloadedBytes: downloadedBytes ?? this.downloadedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      usingIncremental: usingIncremental ?? this.usingIncremental,
      fallbackNotice: clearFallbackNotice
          ? null
          : (fallbackNotice ?? this.fallbackNotice),
      readyApkPath:
          clearReadyApkPath ? null : (readyApkPath ?? this.readyApkPath),
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      lastCheckedAt: lastCheckedAt ?? this.lastCheckedAt,
    );
  }
}

int _asInt(Object? raw) {
  if (raw is int) return raw;
  if (raw is num) return raw.toInt();
  if (raw is String) return int.tryParse(raw.trim()) ?? 0;
  return 0;
}

String formatUpdateBytes(int bytes) {
  if (bytes <= 0) return "0 B";
  if (bytes < 1024) return "$bytes B";
  if (bytes < 1024 * 1024) {
    return "${(bytes / 1024).toStringAsFixed(1)} KB";
  }
  return "${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB";
}
