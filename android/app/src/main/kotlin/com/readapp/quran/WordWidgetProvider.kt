package com.readapp.quran

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin

class WordWidgetProvider : AppWidgetProvider() {

  private companion object {
    const val ACTION_WIDGET_UPDATE = "es.antonborri.home_widget.action.WIDGET_UPDATE"
    const val MAX_BITMAP_DIMENSION = 1200
  }

  private fun decodeSampledBitmap(path: String): Bitmap? {
    val normalizedPath = path.removePrefix("file://")
    val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
    BitmapFactory.decodeFile(normalizedPath, bounds)
    if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null

    var sampleSize = 1
    while (bounds.outWidth / sampleSize > MAX_BITMAP_DIMENSION ||
      bounds.outHeight / sampleSize > MAX_BITMAP_DIMENSION
    ) {
      sampleSize *= 2
    }
    val opts = BitmapFactory.Options().apply { inSampleSize = sampleSize }
    return BitmapFactory.decodeFile(normalizedPath, opts)
  }

  override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
    val data = HomeWidgetPlugin.getData(context)
    val imagePath = data.getString("word_image", null)
    val bitmap = if (!imagePath.isNullOrBlank()) decodeSampledBitmap(imagePath) else null
    val wordUrl = data.getString("word_url", null)

    val launchIntent = Intent(context, MainActivity::class.java).apply {
      flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
      if (!wordUrl.isNullOrBlank()) {
        this.data = Uri.parse(wordUrl)
        action = Intent.ACTION_VIEW
      }
    }
    val pendingIntent = PendingIntent.getActivity(
      context,
      1,
      launchIntent,
      PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    for (widgetId in appWidgetIds) {
      val views = if (bitmap != null) {
        RemoteViews(context.packageName, R.layout.word_widget).apply {
          setImageViewBitmap(R.id.word_image, bitmap)
        }
      } else {
        RemoteViews(context.packageName, R.layout.word_widget_preview)
      }
      views.setOnClickPendingIntent(R.id.root_word, pendingIntent)
      appWidgetManager.updateAppWidget(widgetId, views)
    }
  }

  override fun onReceive(context: Context, intent: Intent) {
    super.onReceive(context, intent)
    if (ACTION_WIDGET_UPDATE == intent.action) {
      val ids = intent.getIntArrayExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS)
      if (ids != null) {
        onUpdate(context, AppWidgetManager.getInstance(context), ids)
      }
    }
  }
}
