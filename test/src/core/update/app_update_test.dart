import "dart:io";

import "package:al_furkan/src/core/update/app_update_channel.dart";
import "package:al_furkan/src/core/update/app_update_models.dart";
import "package:al_furkan/src/core/update/app_update_service.dart";
import "package:al_furkan/src/screen/about/about_the_app.dart";
import "package:al_furkan/src/screen/settings/settings_hub_screen.dart";
import "package:al_furkan/src/theme/controller/theme_cubit.dart";
import "package:al_furkan/src/theme/functions/theme_functions.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:flutter_test/flutter_test.dart";
import "package:package_info_plus/package_info_plus.dart";
import "package:path/path.dart" as p;
import "package:shared_preferences/shared_preferences.dart";

class _FakeUpdatePlatform implements AppUpdatePlatform {
  @override
  bool isSupported;

  BaseApkInfo baseInfo;
  Map<String, String> fileHashes = <String, String>{};
  bool applyPatchShouldThrow = false;
  int applyPatchCalls = 0;
  List<String> installedPaths = <String>[];
  String installResult = "LAUNCHED";
  bool openedSettings = false;
  int? cleanedUpVersionCode;

  _FakeUpdatePlatform({
    required this.baseInfo,
  }) : isSupported = true;

  @override
  Future<String> applyPatch({
    required String patchPath,
    required String outputApkPath,
    required String expectedTargetSha256,
  }) async {
    applyPatchCalls++;
    if (applyPatchShouldThrow) {
      throw StateError("Patch apply failed");
    }
    final out = File(outputApkPath);
    await out.parent.create(recursive: true);
    await out.writeAsString("patched-apk");
    fileHashes[outputApkPath] = expectedTargetSha256;
    return expectedTargetSha256;
  }

  @override
  Future<bool> canRequestPackageInstalls() async =>
      installResult != "NEED_PERMISSION";

  @override
  Future<void> cleanupOldUpdates(int currentVersionCode) async {
    cleanedUpVersionCode = currentVersionCode;
  }

  @override
  Future<String> computeFileSha256(String path) async {
    return fileHashes[path] ?? "unknown_sha";
  }

  @override
  Future<BaseApkInfo> getBaseApkInfo() async => baseInfo;

  @override
  Future<String> installApk(String apkPath) async {
    installedPaths.add(apkPath);
    return installResult;
  }

  @override
  Future<bool> openInstallPermissionSettings() async {
    openedSettings = true;
    return true;
  }
}

String _hex(String ch) => List<String>.filled(64, ch).join();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final oldSha = _hex("a");
  final newSha = _hex("b");
  final patchSha = _hex("c");

  AppUpdateManifest buildManifest({
    int latestCode = 8060,
    String latestName = "0.6.0",
    int minSupported = 0,
    bool force = false,
    String? patchBaseSha,
    int patchSize = 8 * 1024 * 1024,
    int fullSize = 93 * 1024 * 1024,
  }) {
    return AppUpdateManifest.fromJson(<String, dynamic>{
      "latestVersionName": latestName,
      "latestVersionCode": latestCode,
      "minSupportedVersionCode": minSupported,
      "forceUpdate": force,
      "releaseNotes": <String>["新增增量更新功能", "优化定位等待体验"],
      "fullApk": <String, dynamic>{
        "url": "readapp-quran-v$latestName-arm64-v8a.apk",
        "size": fullSize,
        "sha256": newSha,
      },
      "patches": patchBaseSha == null
          ? <dynamic>[]
          : <dynamic>[
              <String, dynamic>{
                "fromVersionName": "0.5.0",
                "fromVersionCode": 8050,
                "baseSha256": patchBaseSha,
                "patchUrl": "patches/8050-to-$latestCode.patch",
                "patchSize": patchSize,
                "patchSha256": patchSha,
                "targetSha256": newSha,
              },
            ],
    });
  }

  group("AppUpdateManifest & patch matching", () {
    test("matches exact baseSha256 and rejects mismatched or oversized patches",
        () {
      final manifest = buildManifest(patchBaseSha: oldSha);
      expect(manifest.findMatchingPatch(oldSha.toUpperCase()), isNotNull);
      expect(manifest.findMatchingPatch(_hex("d")), isNull);

      final oversized = buildManifest(
        patchBaseSha: oldSha,
        patchSize: 95 * 1024 * 1024,
        fullSize: 93 * 1024 * 1024,
      );
      expect(oversized.findMatchingPatch(oldSha), isNull);
    });

    test("version comparison prefers versionCode and falls back to semver", () {
      expect(
        AppUpdateService.isNewerVersion(
          latestCode: 8060,
          latestName: "0.5.0",
          currentCode: 8050,
          currentName: "0.5.0",
        ),
        isTrue,
      );
      expect(
        AppUpdateService.isNewerVersion(
          latestCode: 8050,
          latestName: "0.5.1",
          currentCode: 8050,
          currentName: "0.5.0",
        ),
        isTrue,
      );
      expect(
        AppUpdateService.isNewerVersion(
          latestCode: 8040,
          latestName: "0.9.0",
          currentCode: 8050,
          currentName: "0.5.0",
        ),
        isFalse,
      );
    });
  });

  group("AppUpdateService behavior", () {
    late Directory tempDir;

    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      tempDir = Directory.systemTemp.createTempSync("readapp_update_test_");
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    BaseApkInfo baseInfo() => BaseApkInfo(
          sourceDir: "${tempDir.path}/base.apk",
          baseSize: 93 * 1024 * 1024,
          baseSha256: oldSha,
          supportedAbis: const <String>["arm64-v8a"],
          canRequestPackageInstalls: true,
          updatesCacheDir: p.join(tempDir.path, "updates"),
        );

    PackageInfo pkgInfo() => PackageInfo(
          appName: "古兰经诵读",
          packageName: "com.readapp.quran",
          version: "0.5.0",
          buildNumber: "8050",
        );

    test("respects auto-check toggle, 24h throttle, and ignored version",
        () async {
      var fetchCalls = 0;
      var currentNow = DateTime(2027, 1, 2, 12, 0);
      final platform = _FakeUpdatePlatform(baseInfo: baseInfo());
      final service = AppUpdateService(
        platform: platform,
        packageInfoLoader: () async => pkgInfo(),
        nowProvider: () => currentNow,
        manifestFetcher: ({required manual, required now}) async {
          fetchCalls++;
          return buildManifest(patchBaseSha: oldSha);
        },
      );

      await service.init();
      expect(platform.cleanedUpVersionCode, 8050);

      // Disable auto-check -> skipped.
      await service.setAutoCheckEnabled(false);
      expect(
        await service.checkForUpdate(manual: false),
        UpdateCheckOutcome.skipped,
      );
      expect(fetchCalls, 0);

      // Enable auto-check -> first call succeeds.
      await service.setAutoCheckEnabled(true);
      expect(
        await service.checkForUpdate(manual: false),
        UpdateCheckOutcome.available,
      );
      expect(fetchCalls, 1);

      // Within 24h -> auto skipped, manual still runs.
      currentNow = currentNow.add(const Duration(hours: 6));
      expect(
        await service.checkForUpdate(manual: false),
        UpdateCheckOutcome.skipped,
      );
      expect(fetchCalls, 1);
      expect(
        await service.checkForUpdate(manual: true),
        UpdateCheckOutcome.available,
      );
      expect(fetchCalls, 2);

      // Ignore version -> badge hidden and auto skipped after 24h, manual still works.
      await service.ignoreVersion(8060);
      expect(service.state.hasBadge, isFalse);
      currentNow = currentNow.add(const Duration(hours: 25));
      expect(
        await service.checkForUpdate(manual: false),
        UpdateCheckOutcome.skipped,
      );
      expect(fetchCalls, 3);
      expect(
        await service.checkForUpdate(manual: true),
        UpdateCheckOutcome.available,
      );
    });

    test("incremental happy path downloads patch, verifies, patches, installs",
        () async {
      final platform = _FakeUpdatePlatform(baseInfo: baseInfo());
      final downloadedUrls = <List<String>>[];

      final service = AppUpdateService(
        platform: platform,
        packageInfoLoader: () async => pkgInfo(),
        manifestFetcher: ({required manual, required now}) async =>
            buildManifest(patchBaseSha: oldSha),
        fileDownloader: ({
          required candidateUrls,
          required savePath,
          required cancelToken,
          required onProgress,
        }) async {
          downloadedUrls.add(candidateUrls);
          final file = File(savePath);
          await file.parent.create(recursive: true);
          await file.writeAsString("patch-content");
          platform.fileHashes[savePath] = patchSha;
          onProgress(100, 100);
        },
      );

      final outcome = await service.checkForUpdate(manual: true);
      expect(outcome, UpdateCheckOutcome.available);
      final info = service.state.availableUpdate!;
      expect(info.isIncremental, isTrue);

      await service.startUpdate(info);

      expect(downloadedUrls.length, 1);
      expect(downloadedUrls.first.first, contains("hf-mirror.com"));
      expect(downloadedUrls.first.first, contains("patches/8050-to-8060.patch"));
      expect(platform.applyPatchCalls, 1);
      expect(platform.installedPaths.length, 1);
      expect(service.state.stage, AppUpdateStage.readyToInstall);
    });

    test("falls back to full APK seamlessly when patch apply fails", () async {
      final platform = _FakeUpdatePlatform(baseInfo: baseInfo())
        ..applyPatchShouldThrow = true;
      final downloadTargets = <String>[];

      final service = AppUpdateService(
        platform: platform,
        packageInfoLoader: () async => pkgInfo(),
        manifestFetcher: ({required manual, required now}) async =>
            buildManifest(patchBaseSha: oldSha),
        fileDownloader: ({
          required candidateUrls,
          required savePath,
          required cancelToken,
          required onProgress,
        }) async {
          downloadTargets.add(candidateUrls.first);
          final file = File(savePath);
          await file.parent.create(recursive: true);
          if (savePath.endsWith(".patch")) {
            await file.writeAsString("patch-data");
            platform.fileHashes[savePath] = patchSha;
          } else {
            await file.writeAsString("full-apk-data");
            platform.fileHashes[savePath] = newSha;
          }
          onProgress(100, 100);
        },
      );

      await service.checkForUpdate(manual: true);
      await service.startUpdate(service.state.availableUpdate!);

      expect(downloadTargets.length, 2);
      expect(downloadTargets[0], contains("patches/8050-to-8060.patch"));
      expect(downloadTargets[1], contains("readapp-quran-v0.6.0-arm64-v8a.apk"));
      expect(service.state.fallbackNotice, isNotNull);
      expect(platform.installedPaths.length, 1);
      expect(service.state.stage, AppUpdateStage.readyToInstall);
    });

    test("reuses valid cached APK without re-downloading", () async {
      final platform = _FakeUpdatePlatform(baseInfo: baseInfo());
      final cachedApk = File(p.join(tempDir.path, "updates", "update_8060.apk"));
      await cachedApk.parent.create(recursive: true);
      await cachedApk.writeAsString("already-downloaded");
      platform.fileHashes[cachedApk.path] = newSha;
      var downloads = 0;

      final service = AppUpdateService(
        platform: platform,
        packageInfoLoader: () async => pkgInfo(),
        manifestFetcher: ({required manual, required now}) async =>
            buildManifest(patchBaseSha: oldSha),
        fileDownloader: ({
          required candidateUrls,
          required savePath,
          required cancelToken,
          required onProgress,
        }) async {
          downloads++;
        },
      );

      await service.checkForUpdate(manual: true);
      await service.startUpdate(service.state.availableUpdate!);

      expect(downloads, 0);
      expect(platform.installedPaths, <String>[cachedApk.path]);
    });

    test("handles NEED_PERMISSION then installs after retry", () async {
      final platform = _FakeUpdatePlatform(baseInfo: baseInfo())
        ..installResult = "NEED_PERMISSION";

      final service = AppUpdateService(
        platform: platform,
        packageInfoLoader: () async => pkgInfo(),
        manifestFetcher: ({required manual, required now}) async =>
            buildManifest(),
        fileDownloader: ({
          required candidateUrls,
          required savePath,
          required cancelToken,
          required onProgress,
        }) async {
          final file = File(savePath);
          await file.parent.create(recursive: true);
          await file.writeAsString("full-apk-data");
          platform.fileHashes[savePath] = newSha;
        },
      );

      await service.checkForUpdate(manual: true);
      await service.startUpdate(service.state.availableUpdate!);
      expect(service.state.stage, AppUpdateStage.needPermission);
      expect(service.state.readyApkPath, isNotNull);

      platform.installResult = "LAUNCHED";
      await service.retryInstallReadyApk();
      expect(service.state.stage, AppUpdateStage.readyToInstall);
    });
  });

  group("Update UI integration", () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      UiL10n.zhEnabled = true;
      AppUpdateService.instance.setStateForTesting(const AppUpdateState());
    });

    tearDown(() {
      AppUpdateService.instance.setStateForTesting(const AppUpdateState());
    });

    testWidgets("SettingsHubScreen shows badge when update available",
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2200);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: SettingsHubScreen(embeddedInShell: false),
        ),
      );
      await tester.pump();
      expect(find.text("新版本"), findsNothing);

      final manifest = buildManifest(patchBaseSha: oldSha);
      AppUpdateService.instance.setStateForTesting(
        AppUpdateState(
          stage: AppUpdateStage.available,
          currentVersionName: "0.5.0",
          currentVersionCode: 8050,
          availableUpdate: AppUpdateAvailableInfo(
            currentVersionName: "0.5.0",
            currentVersionCode: 8050,
            manifest: manifest,
            matchedPatch: manifest.findMatchingPatch(oldSha),
            forceUpdate: false,
            updatesCacheDir: "/tmp/updates",
          ),
        ),
      );
      await tester.pump();
      expect(find.text("新版本"), findsOneWidget);
    });

    testWidgets("AboutAppPage renders update check row and auto-check switch",
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await ThemeFunctions.initThemeFunction();
      final themeCubit = ThemeCubit();
      addTearDown(themeCubit.close);

      await tester.pumpWidget(
        BlocProvider<ThemeCubit>.value(
          value: themeCubit,
          child: const MaterialApp(home: AboutAppPage()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 900));

      expect(find.text("检查更新"), findsOneWidget);
      expect(find.text("启动时自动检查更新"), findsOneWidget);

      final switchFinder = find.byType(Switch);
      expect(switchFinder, findsOneWidget);
      expect(tester.widget<Switch>(switchFinder).value, isTrue);

      await tester.tap(switchFinder);
      await tester.pump();
      expect(AppUpdateService.instance.state.autoCheckEnabled, isFalse);
      expect(tester.widget<Switch>(switchFinder).value, isFalse);
    });
  });
}
