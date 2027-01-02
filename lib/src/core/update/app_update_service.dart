import "dart:convert";
import "dart:io";

import "package:al_furkan/src/api/apis_urls.dart";
import "package:al_furkan/src/core/update/app_update_channel.dart";
import "package:al_furkan/src/core/update/app_update_models.dart";
import "package:dio/dio.dart";
import "package:flutter/foundation.dart";
import "package:package_info_plus/package_info_plus.dart";
import "package:path/path.dart" as p;
import "package:shared_preferences/shared_preferences.dart";

typedef ManifestFetcher = Future<AppUpdateManifest> Function({
  required bool manual,
  required DateTime now,
});

typedef ReleaseFileDownloader = Future<void> Function({
  required List<String> candidateUrls,
  required String savePath,
  required CancelToken cancelToken,
  required void Function(int received, int total) onProgress,
});

typedef AppPackageInfoLoader = Future<PackageInfo> Function();
typedef AppPrefsLoader = Future<SharedPreferences> Function();

class AppUpdateService extends ChangeNotifier {
  static const String prefAutoCheckEnabled = "app_update_auto_check_enabled";
  static const String prefLastAutoCheckMs = "app_update_last_auto_check_ms";
  static const String prefIgnoredVersionCode = "app_update_ignored_version_code";
  static const Duration autoCheckThrottle = Duration(hours: 24);

  static final AppUpdateService instance = AppUpdateService();

  final AppUpdatePlatform _platform;
  final ManifestFetcher? _manifestFetcher;
  final ReleaseFileDownloader? _fileDownloader;
  final AppPackageInfoLoader _packageInfoLoader;
  final AppPrefsLoader _prefsLoader;
  final DateTime Function() _nowProvider;

  AppUpdateState _state = const AppUpdateState();
  bool _initialized = false;
  bool _checking = false;
  bool _updating = false;
  CancelToken? _activeCancelToken;

  AppUpdateService({
    AppUpdatePlatform? platform,
    ManifestFetcher? manifestFetcher,
    ReleaseFileDownloader? fileDownloader,
    AppPackageInfoLoader? packageInfoLoader,
    AppPrefsLoader? prefsLoader,
    DateTime Function()? nowProvider,
  })  : _platform = platform ?? const MethodChannelAppUpdatePlatform(),
        _manifestFetcher = manifestFetcher,
        _fileDownloader = fileDownloader,
        _packageInfoLoader = packageInfoLoader ?? PackageInfo.fromPlatform,
        _prefsLoader = prefsLoader ?? SharedPreferences.getInstance,
        _nowProvider = nowProvider ?? DateTime.now;

  AppUpdateState get state => _state;

  bool get isPlatformSupported => _platform.isSupported;

  @visibleForTesting
  void setStateForTesting(AppUpdateState next) {
    _state = next;
    notifyListeners();
  }

  Future<void> init({bool force = false}) async {
    if (_initialized && !force) return;
    final prefs = await _prefsLoader();
    final autoEnabled = prefs.getBool(prefAutoCheckEnabled) ?? true;
    final ignoredCode = prefs.getInt(prefIgnoredVersionCode) ?? -1;

    String versionName = _state.currentVersionName;
    int versionCode = _state.currentVersionCode;
    try {
      final info = await _packageInfoLoader();
      versionName = info.version.trim();
      versionCode = int.tryParse(info.buildNumber.trim()) ?? 0;
    } catch (_) {
      // Safe fallback in environments where package_info is unavailable.
    }

    _state = _state.copyWith(
      autoCheckEnabled: autoEnabled,
      ignoredVersionCode: ignoredCode,
      currentVersionName: versionName,
      currentVersionCode: versionCode,
    );
    _initialized = true;
    notifyListeners();

    if (_platform.isSupported && versionCode > 0) {
      try {
        await _platform.cleanupOldUpdates(versionCode);
      } catch (_) {
        // Non-blocking cleanup failure.
      }
    }
  }

  Future<void> setAutoCheckEnabled(bool enabled) async {
    final prefs = await _prefsLoader();
    await prefs.setBool(prefAutoCheckEnabled, enabled);
    _state = _state.copyWith(autoCheckEnabled: enabled);
    notifyListeners();
  }

  Future<void> ignoreVersion(int versionCode) async {
    final prefs = await _prefsLoader();
    await prefs.setInt(prefIgnoredVersionCode, versionCode);
    _state = _state.copyWith(ignoredVersionCode: versionCode);
    notifyListeners();
  }

  Future<UpdateCheckOutcome> checkForUpdate({bool manual = false}) async {
    if (_checking || _updating) {
      return _state.availableUpdate != null
          ? UpdateCheckOutcome.available
          : UpdateCheckOutcome.skipped;
    }
    await init();

    if (!_platform.isSupported) {
      if (manual) {
        _state = _state.copyWith(
          stage: AppUpdateStage.idle,
          clearErrorMessage: true,
        );
        notifyListeners();
      }
      return UpdateCheckOutcome.unsupportedPlatform;
    }

    final prefs = await _prefsLoader();
    final now = _nowProvider();
    if (!manual) {
      if (!_state.autoCheckEnabled) {
        return UpdateCheckOutcome.skipped;
      }
      final lastMs = prefs.getInt(prefLastAutoCheckMs);
      if (lastMs != null) {
        final elapsed = now.difference(
          DateTime.fromMillisecondsSinceEpoch(lastMs),
        );
        if (!elapsed.isNegative && elapsed < autoCheckThrottle) {
          return UpdateCheckOutcome.skipped;
        }
      }
    }

    _checking = true;
    if (manual) {
      _state = _state.copyWith(
        stage: AppUpdateStage.checking,
        clearErrorMessage: true,
      );
      notifyListeners();
    }

    try {
      final manifest = await (_manifestFetcher != null
          ? _manifestFetcher(manual: manual, now: now)
          : _defaultFetchManifest(manual: manual, now: now));

      if (!manual) {
        await prefs.setInt(prefLastAutoCheckMs, now.millisecondsSinceEpoch);
      }

      final currentCode = _state.currentVersionCode;
      final currentName = _state.currentVersionName;
      final hasNewer = isNewerVersion(
        latestCode: manifest.latestVersionCode,
        latestName: manifest.latestVersionName,
        currentCode: currentCode,
        currentName: currentName,
      );

      if (!hasNewer) {
        _state = _state.copyWith(
          stage: AppUpdateStage.upToDate,
          clearAvailableUpdate: true,
          clearFallbackNotice: true,
          clearErrorMessage: true,
          lastCheckedAt: now,
        );
        notifyListeners();
        return UpdateCheckOutcome.upToDate;
      }

      final baseInfo = await _platform.getBaseApkInfo();
      final matchedPatch = manifest.findMatchingPatch(baseInfo.baseSha256);
      final force = manifest.forceUpdate ||
          (manifest.minSupportedVersionCode > 0 &&
              currentCode < manifest.minSupportedVersionCode);

      final info = AppUpdateAvailableInfo(
        currentVersionName: currentName,
        currentVersionCode: currentCode,
        manifest: manifest,
        matchedPatch: matchedPatch,
        forceUpdate: force,
        updatesCacheDir: baseInfo.updatesCacheDir,
      );

      _state = _state.copyWith(
        stage: AppUpdateStage.available,
        availableUpdate: info,
        usingIncremental: info.isIncremental,
        clearFallbackNotice: true,
        clearErrorMessage: true,
        lastCheckedAt: now,
      );
      notifyListeners();

      if (!manual &&
          !force &&
          _state.ignoredVersionCode == manifest.latestVersionCode) {
        return UpdateCheckOutcome.skipped;
      }
      return UpdateCheckOutcome.available;
    } catch (_) {
      if (manual) {
        _state = _state.copyWith(
          stage: AppUpdateStage.error,
          errorMessage: "检查更新失败，请检查网络连接",
          lastCheckedAt: now,
        );
        notifyListeners();
      }
      return UpdateCheckOutcome.error;
    } finally {
      _checking = false;
    }
  }

  Future<void> startUpdate(AppUpdateAvailableInfo info) async {
    if (_updating) return;
    _updating = true;
    final cancelToken = CancelToken();
    _activeCancelToken = cancelToken;

    final updatesDir = info.updatesCacheDir;
    final targetCode = info.manifest.latestVersionCode;
    final targetApkPath = p.join(updatesDir, "update_$targetCode.apk");
    final patchPath = p.join(updatesDir, "update_$targetCode.patch");
    final downloadTempPath = "$targetApkPath.download";

    _state = _state.copyWith(
      stage: AppUpdateStage.verifying,
      clearProgress: true,
      downloadedBytes: 0,
      totalBytes: info.downloadSize,
      usingIncremental: info.isIncremental,
      clearFallbackNotice: true,
      clearErrorMessage: true,
      clearReadyApkPath: true,
    );
    notifyListeners();

    try {
      // Fast path: reuse an already downloaded & verified APK for this version.
      final targetFile = File(targetApkPath);
      if (await targetFile.exists()) {
        try {
          final existingSha = await _platform.computeFileSha256(targetApkPath);
          if (existingSha.toLowerCase() ==
              info.manifest.fullApk.sha256.toLowerCase()) {
            await _triggerInstall(targetApkPath);
            return;
          }
          await targetFile.delete();
        } catch (_) {
          await _safeDelete(targetFile);
        }
      }

      // Incremental path first when a matching patch exists.
      final patch = info.matchedPatch;
      if (patch != null) {
        try {
          _state = _state.copyWith(
            stage: AppUpdateStage.downloading,
            usingIncremental: true,
            progress: 0,
            downloadedBytes: 0,
            totalBytes: patch.patchSize,
            clearErrorMessage: true,
          );
          notifyListeners();

          await _downloadWithFallback(
            candidateUrls: ApisUrls.candidateReleaseUrls(patch.patchUrl),
            savePath: patchPath,
            cancelToken: cancelToken,
            expectedTotal: patch.patchSize,
          );

          _state = _state.copyWith(
            stage: AppUpdateStage.verifying,
            clearProgress: true,
          );
          notifyListeners();

          final actualPatchSha = await _platform.computeFileSha256(patchPath);
          if (actualPatchSha.toLowerCase() != patch.patchSha256.toLowerCase()) {
            throw StateError("Patch SHA-256 mismatch");
          }

          _state = _state.copyWith(
            stage: AppUpdateStage.patching,
            clearProgress: true,
          );
          notifyListeners();

          await _platform.applyPatch(
            patchPath: patchPath,
            outputApkPath: targetApkPath,
            expectedTargetSha256: patch.targetSha256,
          );

          await _safeDelete(File(patchPath));
          await _triggerInstall(targetApkPath);
          return;
        } catch (e) {
          await _safeDelete(File(patchPath));
          await _safeDelete(File("$targetApkPath.part"));
          if (_isCancelled(e, cancelToken)) {
            _resetToAvailable();
            return;
          }
          // Seamless fallback to full APK on any patch download/apply error.
          _state = _state.copyWith(
            usingIncremental: false,
            fallbackNotice: "增量补丁未命中，已自动切换为完整安装包下载",
          );
          notifyListeners();
        }
      }

      // Full APK path (primary or automatic fallback).
      final fullApk = info.manifest.fullApk;
      _state = _state.copyWith(
        stage: AppUpdateStage.downloading,
        usingIncremental: false,
        progress: 0,
        downloadedBytes: 0,
        totalBytes: fullApk.size,
        clearErrorMessage: true,
      );
      notifyListeners();

      await _downloadWithFallback(
        candidateUrls: ApisUrls.candidateReleaseUrls(
          fullApk.url,
          extraFallbacks: fullApk.fallbackUrls,
        ),
        savePath: downloadTempPath,
        cancelToken: cancelToken,
        expectedTotal: fullApk.size,
      );

      _state = _state.copyWith(
        stage: AppUpdateStage.verifying,
        clearProgress: true,
      );
      notifyListeners();

      final actualApkSha = await _platform.computeFileSha256(downloadTempPath);
      if (actualApkSha.toLowerCase() != fullApk.sha256.toLowerCase()) {
        await _safeDelete(File(downloadTempPath));
        throw StateError("完整安装包校验失败，请重试");
      }

      final tempFile = File(downloadTempPath);
      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      await tempFile.rename(targetApkPath);

      await _triggerInstall(targetApkPath);
    } catch (e) {
      await _safeDelete(File(downloadTempPath));
      if (_isCancelled(e, cancelToken)) {
        _resetToAvailable();
        return;
      }
      _state = _state.copyWith(
        stage: AppUpdateStage.error,
        clearProgress: true,
        errorMessage: e is StateError ? e.message : "下载或安装准备失败，请稍后重试",
      );
      notifyListeners();
    } finally {
      if (identical(_activeCancelToken, cancelToken)) {
        _activeCancelToken = null;
      }
      _updating = false;
    }
  }

  Future<void> openInstallPermissionSettings() async {
    try {
      await _platform.openInstallPermissionSettings();
    } catch (_) {
      // Ignore launcher failures gracefully.
    }
  }

  Future<void> retryInstallReadyApk() async {
    final apkPath = _state.readyApkPath;
    if (apkPath == null || apkPath.isEmpty) return;
    try {
      await _triggerInstall(apkPath);
    } catch (_) {
      _state = _state.copyWith(
        stage: AppUpdateStage.error,
        errorMessage: "无法拉起系统安装器，请稍后重试",
      );
      notifyListeners();
    }
  }

  void cancelActiveDownload() {
    _activeCancelToken?.cancel("user_cancelled");
  }

  Future<void> _triggerInstall(String apkPath) async {
    final status = await _platform.installApk(apkPath);
    if (status == "NEED_PERMISSION") {
      _state = _state.copyWith(
        stage: AppUpdateStage.needPermission,
        readyApkPath: apkPath,
        clearProgress: true,
        clearErrorMessage: true,
      );
    } else if (status == "LAUNCHED") {
      _state = _state.copyWith(
        stage: AppUpdateStage.readyToInstall,
        readyApkPath: apkPath,
        clearProgress: true,
        clearErrorMessage: true,
      );
    } else {
      throw StateError("无法拉起系统安装器");
    }
    notifyListeners();
  }

  void _resetToAvailable() {
    _state = _state.copyWith(
      stage: AppUpdateStage.available,
      clearProgress: true,
      downloadedBytes: 0,
      clearErrorMessage: true,
    );
    notifyListeners();
  }

  Future<void> _downloadWithFallback({
    required List<String> candidateUrls,
    required String savePath,
    required CancelToken cancelToken,
    required int expectedTotal,
  }) async {
    void handleProgress(int received, int total) {
      final effectiveTotal = total > 0 ? total : expectedTotal;
      final ratio = effectiveTotal > 0
          ? (received / effectiveTotal).clamp(0.0, 1.0)
          : null;
      _state = _state.copyWith(
        stage: AppUpdateStage.downloading,
        progress: ratio,
        downloadedBytes: received,
        totalBytes: effectiveTotal,
      );
      notifyListeners();
    }

    final customDownloader = _fileDownloader;
    if (customDownloader != null) {
      await customDownloader(
        candidateUrls: candidateUrls,
        savePath: savePath,
        cancelToken: cancelToken,
        onProgress: handleProgress,
      );
      return;
    }

    final parent = File(savePath).parent;
    if (!await parent.exists()) {
      await parent.create(recursive: true);
    }

    final client = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 12),
        receiveTimeout: const Duration(minutes: 5),
      ),
    );
    Object? lastError;
    for (final url in candidateUrls) {
      if (cancelToken.isCancelled) {
        throw DioException.requestCancelled(
          requestOptions: RequestOptions(path: url),
          reason: "user_cancelled",
        );
      }
      try {
        await _safeDelete(File(savePath));
        final response = await client.download(
          url,
          savePath,
          cancelToken: cancelToken,
          onReceiveProgress: handleProgress,
        );
        final status = response.statusCode ?? 0;
        if (status >= 200 && status < 300) {
          return;
        }
        lastError = StateError("Download failed (HTTP $status) from $url");
      } catch (e) {
        if (_isCancelled(e, cancelToken)) rethrow;
        lastError = e;
      }
    }
    throw lastError ?? StateError("所有下载镜像均不可用");
  }

  Future<AppUpdateManifest> _defaultFetchManifest({
    required bool manual,
    required DateTime now,
  }) async {
    final client = Dio(
      BaseOptions(
        connectTimeout: Duration(seconds: manual ? 10 : 5),
        receiveTimeout: Duration(seconds: manual ? 15 : 8),
      ),
    );
    final urls = ApisUrls.candidateUpdateManifestUrls(
      cacheBuster: now.millisecondsSinceEpoch,
    );
    Object? lastError;
    for (final url in urls) {
      try {
        final response = await client.get<dynamic>(
          url,
          options: Options(responseType: ResponseType.plain),
        );
        if (response.statusCode == 200 && !ApisUrls.isHtmlResponse(response)) {
          final body = response.data;
          final decoded = body is String ? jsonDecode(body) : body;
          if (decoded is Map<String, dynamic>) {
            return AppUpdateManifest.fromJson(decoded);
          }
          if (decoded is Map) {
            return AppUpdateManifest.fromJson(
              Map<String, dynamic>.from(decoded),
            );
          }
        }
        lastError = FormatException("Invalid manifest response from $url");
      } catch (e) {
        lastError = e;
      }
    }
    throw lastError ?? StateError("无法获取更新信息");
  }

  bool _isCancelled(Object error, CancelToken cancelToken) {
    if (cancelToken.isCancelled) return true;
    return error is DioException && error.type == DioExceptionType.cancel;
  }

  Future<void> _safeDelete(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Ignore temp cleanup errors.
    }
  }

  static bool isNewerVersion({
    required int latestCode,
    required String latestName,
    required int currentCode,
    required String currentName,
  }) {
    if (latestCode > currentCode) return true;
    if (latestCode < currentCode) return false;
    return compareSemver(latestName, currentName) > 0;
  }

  static int compareSemver(String a, String b) {
    List<int> parseParts(String version) {
      final clean = version.trim().replaceFirst(RegExp(r"^[vV]"), "");
      final core = clean.split(RegExp(r"[-+]")).first;
      return core
          .split(".")
          .map((part) => int.tryParse(part.trim()) ?? 0)
          .toList(growable: false);
    }

    final pa = parseParts(a);
    final pb = parseParts(b);
    final maxLen = pa.length > pb.length ? pa.length : pb.length;
    for (int i = 0; i < maxLen; i++) {
      final va = i < pa.length ? pa[i] : 0;
      final vb = i < pb.length ? pb[i] : 0;
      if (va != vb) return va.compareTo(vb);
    }
    return 0;
  }
}
