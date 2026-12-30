package com.readapp.quran

import android.app.ActivityOptions
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.util.Log
import android.util.SizeF
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import kotlin.math.abs

internal object WidgetBitmapHelper {
  private const val TAG = "WidgetBitmapHelper"
  private const val MAX_BITMAP_DIMENSION_DEFAULT = 1280

  data class ResponsiveBucket(
    val sizeDp: SizeF,
    val keyBase: String,
    val maxDim: Int,
    val isDualAction: Boolean = false,
  )

  val prayerBuckets = listOf(
    ResponsiveBucket(SizeF(70f, 70f), "prayer_img_1x1", maxDim = 1280),
    ResponsiveBucket(SizeF(140f, 140f), "prayer_img_2x2", maxDim = 1280),
    ResponsiveBucket(SizeF(280f, 140f), "prayer_img_4x2", maxDim = 1280),
    ResponsiveBucket(SizeF(280f, 280f), "prayer_img_4x4", maxDim = 1280),
  )

  val ayahBuckets = listOf(
    ResponsiveBucket(SizeF(140f, 70f), "ayah_img_2x1", maxDim = 1280),
    ResponsiveBucket(SizeF(140f, 140f), "ayah_img_2x2", maxDim = 1280),
    ResponsiveBucket(SizeF(280f, 140f), "ayah_img_4x2", maxDim = 1280),
    ResponsiveBucket(SizeF(280f, 280f), "ayah_img_4x4", maxDim = 1280, isDualAction = true),
  )

  val zekrBuckets = listOf(
    ResponsiveBucket(SizeF(70f, 70f), "zekr_img_1x1", maxDim = 1280),
    ResponsiveBucket(SizeF(140f, 70f), "zekr_img_2x1", maxDim = 1280),
    ResponsiveBucket(SizeF(140f, 140f), "zekr_img_2x2", maxDim = 1280),
  )

  fun isSystemNightMode(context: Context): Boolean {
    val mask = context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK
    return mask == Configuration.UI_MODE_NIGHT_YES
  }

  fun resolveImagePath(
    data: SharedPreferences,
    keyBase: String,
    fallbackKey: String?,
    isAutoTheme: Boolean,
    isNight: Boolean,
  ): String? {
    if (isAutoTheme) {
      val suffix = if (isNight) "_dark" else "_light"
      val themed = data.getString(keyBase + suffix, null)
      if (!themed.isNullOrBlank()) return themed
      val altSuffix = if (isNight) "_light" else "_dark"
      val alt = data.getString(keyBase + altSuffix, null)
      if (!alt.isNullOrBlank()) return alt
    }
    val direct = data.getString(keyBase, null)
    if (!direct.isNullOrBlank()) return direct
    if (!fallbackKey.isNullOrBlank()) {
      return data.getString(fallbackKey, null)
    }
    return null
  }

  fun decodeSampledBitmap(
    path: String,
    maxDimension: Int = MAX_BITMAP_DIMENSION_DEFAULT,
  ): Bitmap? {
    val normalizedPath = path.removePrefix("file://")
    val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
    BitmapFactory.decodeFile(normalizedPath, bounds)
    if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null

    var sampleSize = 1
    while (
      bounds.outWidth / sampleSize > maxDimension ||
        bounds.outHeight / sampleSize > maxDimension
    ) {
      sampleSize *= 2
    }
    val opts = BitmapFactory.Options().apply {
      inSampleSize = sampleSize
      inScaled = false
      inPreferredConfig = Bitmap.Config.ARGB_8888
    }
    return BitmapFactory.decodeFile(normalizedPath, opts)
  }

  fun buildLaunchPendingIntent(
    context: Context,
    requestCode: Int,
    url: String?,
  ): PendingIntent {
    val launchIntent = Intent(context, MainActivity::class.java).apply {
      flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
      action = HomeWidgetLaunchIntent.HOME_WIDGET_LAUNCH_ACTION
      if (!url.isNullOrBlank()) {
        data = Uri.parse(url)
      }
    }
    val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    if (Build.VERSION.SDK_INT >= 35) {
      val options = ActivityOptions.makeBasic().apply {
        setPendingIntentCreatorBackgroundActivityStartMode(
          ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOWED,
        )
      }
      return PendingIntent.getActivity(context, requestCode, launchIntent, flags, options.toBundle())
    }
    if (Build.VERSION.SDK_INT >= 34) {
      val options = ActivityOptions.makeBasic().apply {
        pendingIntentBackgroundActivityStartMode =
          ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOWED
      }
      return PendingIntent.getActivity(context, requestCode, launchIntent, flags, options.toBundle())
    }
    return PendingIntent.getActivity(context, requestCode, launchIntent, flags)
  }

  private fun buildSingleBucketViews(
    context: Context,
    bucket: ResponsiveBucket,
    bitmap: Bitmap,
    launchIntent: PendingIntent,
    refreshIntent: PendingIntent?,
  ): RemoteViews {
    val layoutRes = if (bucket.isDualAction && refreshIntent != null) {
      R.layout.widget_image_dual_action
    } else {
      R.layout.widget_image_single
    }
    return RemoteViews(context.packageName, layoutRes).apply {
      setImageViewBitmap(R.id.widget_image, bitmap)
      setOnClickPendingIntent(android.R.id.background, launchIntent)
      if (bucket.isDualAction && refreshIntent != null) {
        setOnClickPendingIntent(R.id.action_left_refresh, refreshIntent)
        setOnClickPendingIntent(R.id.action_right_open, launchIntent)
      }
    }
  }

  private fun pickBestBucket(
    buckets: List<ResponsiveBucket>,
    widthDp: Float,
    heightDp: Float,
  ): ResponsiveBucket {
    val targetW = widthDp.coerceAtLeast(1f)
    val targetH = heightDp.coerceAtLeast(1f)
    return buckets.minByOrNull { bucket ->
      val ratioDiff = abs((bucket.sizeDp.width / bucket.sizeDp.height) - (targetW / targetH))
      val sizeDiff = (abs(bucket.sizeDp.width - targetW) + abs(bucket.sizeDp.height - targetH)) / 280f
      ratioDiff * 1.6f + sizeDiff
    } ?: buckets.first()
  }

  fun updateResponsiveWidget(
    context: Context,
    appWidgetManager: AppWidgetManager,
    appWidgetIds: IntArray,
    data: SharedPreferences,
    buckets: List<ResponsiveBucket>,
    legacyFallbackKey: String?,
    previewLayoutRes: Int,
    previewRootId: Int,
    requestCode: Int,
    launchUrl: String?,
    enableRefreshHotspot: Boolean = false,
    autoThemeKey: String = "widget_is_auto_theme",
  ) {
    val isAutoTheme = if (data.contains(autoThemeKey)) {
      data.getBoolean(autoThemeKey, false)
    } else {
      data.getBoolean("widget_is_auto_theme", false)
    }
    val isNight = isSystemNightMode(context)
    val launchIntent = buildLaunchPendingIntent(context, requestCode, launchUrl)
    val refreshIntent = if (enableRefreshHotspot) {
      HomeWidgetBackgroundIntent.getBroadcast(
        context,
        Uri.parse("alfurkan://widget?action=refresh_ayah"),
      )
    } else {
      null
    }

    val isLandscape =
      context.resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE

    // Send a single crisp, full-resolution bitmap matched to the widget's
    // actual orientation-aware dimensions (avoids multi-bitmap Binder limits
    // and keeps every size razor-sharp on high-DPI launchers).
    for (widgetId in appWidgetIds) {
      val options = appWidgetManager.getAppWidgetOptions(widgetId)
      val minW = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 140)
      val maxW = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH, minW)
      val minH = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 140)
      val maxH = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, minH)

      val widthDp = (if (isLandscape) (if (maxW > 0) maxW else minW) else minW).toFloat()
      val heightDp = (if (isLandscape) minH else (if (maxH > 0) maxH else minH)).toFloat()

      val preferred = pickBestBucket(buckets, widthDp, heightDp)
      val orderedCandidates = listOf(preferred) + buckets.filter { it != preferred }

      var selectedBucket: ResponsiveBucket? = null
      var selectedBitmap: Bitmap? = null
      for (candidate in orderedCandidates) {
        val path = resolveImagePath(data, candidate.keyBase, legacyFallbackKey, isAutoTheme, isNight)
        if (!path.isNullOrBlank()) {
          val bmp = decodeSampledBitmap(path, maxDimension = candidate.maxDim)
          if (bmp != null) {
            selectedBucket = candidate
            selectedBitmap = bmp
            break
          }
        }
      }

      if (selectedBucket == null || selectedBitmap == null) {
        val fallback = RemoteViews(context.packageName, previewLayoutRes).apply {
          setOnClickPendingIntent(previewRootId, launchIntent)
        }
        appWidgetManager.updateAppWidget(widgetId, fallback)
        continue
      }

      Log.d(
        TAG,
        "Updating widget $widgetId (${widthDp}x${heightDp}dp, land=$isLandscape) -> ${selectedBucket.keyBase} (${selectedBitmap.width}x${selectedBitmap.height}px)",
      )
      val views = buildSingleBucketViews(
        context = context,
        bucket = selectedBucket,
        bitmap = selectedBitmap,
        launchIntent = launchIntent,
        refreshIntent = refreshIntent,
      )
      appWidgetManager.updateAppWidget(widgetId, views)
    }
  }
}
