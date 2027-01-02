package com.readapp.quran

import android.content.pm.ActivityInfo
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.os.Bundle
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
  override fun onCreate(savedInstanceState: Bundle?) {
    super.onCreate(savedInstanceState)
    requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
  }

  override fun onConfigurationChanged(newConfig: Configuration) {
    super.onConfigurationChanged(newConfig)
    requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
  }

  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    AppUpdaterChannel.register(this, flutterEngine)
    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.readapp.quran/config")
      .setMethodCallHandler { call, result ->
        when (call.method) {
          "getAmapWebKey" -> {
            val appInfo = packageManager.getApplicationInfo(
              packageName,
              PackageManager.GET_META_DATA,
            )
            val key = appInfo.metaData?.getString("com.readapp.quran.AMAP_WEB_KEY") ?: ""
            result.success(key)
          }
          else -> result.notImplemented()
        }
      }
  }
}
