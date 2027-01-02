import "dart:io";

import "package:al_furkan/src/core/update/app_update_models.dart";
import "package:flutter/foundation.dart";
import "package:flutter/services.dart";

abstract class AppUpdatePlatform {
  bool get isSupported;

  Future<BaseApkInfo> getBaseApkInfo();

  Future<String> computeFileSha256(String path);

  Future<String> applyPatch({
    required String patchPath,
    required String outputApkPath,
    required String expectedTargetSha256,
  });

  Future<bool> canRequestPackageInstalls();

  Future<bool> openInstallPermissionSettings();

  /// Returns `"LAUNCHED"` when the Android installer intent started,
  /// or `"NEED_PERMISSION"` when the unknown-sources toggle is disabled.
  Future<String> installApk(String apkPath);

  Future<void> cleanupOldUpdates(int currentVersionCode);
}

class MethodChannelAppUpdatePlatform implements AppUpdatePlatform {
  static const MethodChannel _channel =
      MethodChannel("com.readapp.quran/update");

  const MethodChannelAppUpdatePlatform();

  @override
  bool get isSupported => !kIsWeb && Platform.isAndroid;

  @override
  Future<BaseApkInfo> getBaseApkInfo() async {
    final map = await _channel.invokeMethod<Map<Object?, Object?>>(
      "getBaseApkInfo",
    );
    if (map == null) {
      throw StateError("Native getBaseApkInfo returned null");
    }
    return BaseApkInfo.fromMap(map);
  }

  @override
  Future<String> computeFileSha256(String path) async {
    final digest = await _channel.invokeMethod<String>(
      "computeFileSha256",
      <String, Object?>{"path": path},
    );
    if (digest == null || digest.isEmpty) {
      throw StateError("Native computeFileSha256 returned empty digest");
    }
    return digest.toLowerCase();
  }

  @override
  Future<String> applyPatch({
    required String patchPath,
    required String outputApkPath,
    required String expectedTargetSha256,
  }) async {
    final digest = await _channel.invokeMethod<String>(
      "applyPatch",
      <String, Object?>{
        "patchPath": patchPath,
        "outputApkPath": outputApkPath,
        "expectedTargetSha256": expectedTargetSha256,
      },
    );
    if (digest == null || digest.isEmpty) {
      throw StateError("Native applyPatch returned empty digest");
    }
    return digest.toLowerCase();
  }

  @override
  Future<bool> canRequestPackageInstalls() async {
    return await _channel.invokeMethod<bool>("canRequestPackageInstalls") ??
        false;
  }

  @override
  Future<bool> openInstallPermissionSettings() async {
    return await _channel.invokeMethod<bool>("openInstallPermissionSettings") ??
        false;
  }

  @override
  Future<String> installApk(String apkPath) async {
    final status = await _channel.invokeMethod<String>(
      "installApk",
      <String, Object?>{"apkPath": apkPath},
    );
    return status ?? "ERROR";
  }

  @override
  Future<void> cleanupOldUpdates(int currentVersionCode) async {
    await _channel.invokeMethod<bool>(
      "cleanupOldUpdates",
      <String, Object?>{"currentVersionCode": currentVersionCode},
    );
  }
}
