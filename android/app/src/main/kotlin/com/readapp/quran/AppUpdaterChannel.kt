package com.readapp.quran

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

object AppUpdaterChannel {
  const val CHANNEL_NAME = "com.readapp.quran/update"
  private const val SEVEN_DAYS_MS = 7L * 24L * 60L * 60L * 1000L

  private val executor = Executors.newSingleThreadExecutor()
  private val mainHandler = Handler(Looper.getMainLooper())
  private val apkVersionRegex = Regex("^update_(\\d+)\\.apk$")

  fun register(context: Context, flutterEngine: FlutterEngine) {
    val appContext = context.applicationContext
    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
      .setMethodCallHandler { call, result ->
        handleCall(appContext, call, result)
      }
  }

  private fun handleCall(context: Context, call: MethodCall, result: MethodChannel.Result) {
    when (call.method) {
      "getBaseApkInfo" -> runAsync(result) {
        val sourceDir = context.applicationInfo.sourceDir
        val baseFile = File(sourceDir)
        val cacheDir = File(context.cacheDir, "updates").apply { mkdirs() }
        mapOf(
          "sourceDir" to sourceDir,
          "baseSize" to baseFile.length(),
          "baseSha256" to AppPatcher.sha256Hex(baseFile),
          "supportedAbis" to Build.SUPPORTED_ABIS.toList(),
          "canRequestPackageInstalls" to canRequestInstalls(context),
          "updatesCacheDir" to cacheDir.absolutePath,
        )
      }

      "computeFileSha256" -> {
        val path = call.argument<String>("path")
        if (path.isNullOrBlank()) {
          result.error("INVALID_ARGS", "path is required", null)
          return
        }
        runAsync(result) {
          val file = File(path)
          if (!file.exists()) {
            throw IllegalArgumentException("File does not exist: $path")
          }
          AppPatcher.sha256Hex(file)
        }
      }

      "applyPatch" -> {
        val patchPath = call.argument<String>("patchPath")
        val outputApkPath = call.argument<String>("outputApkPath")
        val expectedTargetSha256 = call.argument<String>("expectedTargetSha256")
        if (patchPath.isNullOrBlank() || outputApkPath.isNullOrBlank()) {
          result.error("INVALID_ARGS", "patchPath and outputApkPath are required", null)
          return
        }
        runAsync(result) {
          val oldFile = File(context.applicationInfo.sourceDir)
          val patchFile = File(patchPath)
          val outputFile = File(outputApkPath)
          val actualSha = AppPatcher.applyPatch(oldFile, patchFile, outputFile)
          if (!expectedTargetSha256.isNullOrBlank() &&
            !actualSha.equals(expectedTargetSha256.trim(), ignoreCase = true)
          ) {
            outputFile.delete()
            throw IllegalStateException(
              "Patched APK SHA-256 does not match expected target: expected=$expectedTargetSha256 actual=$actualSha",
            )
          }
          actualSha
        }
      }

      "canRequestPackageInstalls" -> {
        result.success(canRequestInstalls(context))
      }

      "openInstallPermissionSettings" -> {
        try {
          if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val intent = Intent(
              Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
              Uri.parse("package:${context.packageName}"),
            ).apply {
              addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
          }
          result.success(true)
        } catch (e: Exception) {
          result.error("PERMISSION_SETTINGS_ERROR", e.message, null)
        }
      }

      "installApk" -> {
        val apkPath = call.argument<String>("apkPath")
        if (apkPath.isNullOrBlank()) {
          result.error("INVALID_ARGS", "apkPath is required", null)
          return
        }
        val apkFile = File(apkPath)
        if (!apkFile.exists()) {
          result.error("APK_NOT_FOUND", "APK file not found: $apkPath", null)
          return
        }
        if (!canRequestInstalls(context)) {
          result.success("NEED_PERMISSION")
          return
        }
        try {
          val uri = FileProvider.getUriForFile(
            context,
            "${context.packageName}.update_fileprovider",
            apkFile,
          )
          val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
          }
          context.startActivity(intent)
          result.success("LAUNCHED")
        } catch (e: Exception) {
          result.error("INSTALL_ERROR", e.message, null)
        }
      }

      "cleanupOldUpdates" -> {
        val currentVersionCode = call.argument<Int>("currentVersionCode") ?: 0
        runAsync(result) {
          val updatesDir = File(context.cacheDir, "updates")
          if (updatesDir.exists() && updatesDir.isDirectory) {
            val now = System.currentTimeMillis()
            updatesDir.listFiles()?.forEach { file ->
              if (!file.isFile) return@forEach
              val name = file.name
              val isStaleAge = (now - file.lastModified()) > SEVEN_DAYS_MS
              val match = apkVersionRegex.matchEntire(name)
              val shouldDelete = when {
                name.endsWith(".part") || name.endsWith(".patch") || name.endsWith(".download") -> true
                match != null -> {
                  val code = match.groupValues[1].toIntOrNull() ?: 0
                  code <= currentVersionCode || isStaleAge
                }
                isStaleAge -> true
                else -> false
              }
              if (shouldDelete) {
                file.delete()
              }
            }
          }
          true
        }
      }

      else -> result.notImplemented()
    }
  }

  private fun canRequestInstalls(context: Context): Boolean {
    return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
      context.packageManager.canRequestPackageInstalls()
    } else {
      true
    }
  }

  private fun runAsync(result: MethodChannel.Result, block: () -> Any?) {
    executor.execute {
      try {
        val value = block()
        mainHandler.post { result.success(value) }
      } catch (e: Exception) {
        mainHandler.post {
          result.error("UPDATE_NATIVE_ERROR", e.message ?: e.javaClass.simpleName, null)
        }
      }
    }
  }
}
