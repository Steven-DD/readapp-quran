package com.readapp.quran

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin

class NextPrayerWidgetProvider : AppWidgetProvider() {

  private companion object {
    const val ACTION_WIDGET_UPDATE = "es.antonborri.home_widget.action.WIDGET_UPDATE"
  }

  override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
    val data = HomeWidgetPlugin.getData(context)
    val imagePath = data.getString("next_prayer_image", null)
    val bitmap = if (!imagePath.isNullOrBlank()) WidgetBitmapHelper.decodeSampledBitmap(imagePath) else null
    val pendingIntent = WidgetBitmapHelper.buildLaunchPendingIntent(
      context,
      4,
      data.getString("next_prayer_url", null),
    )

    for (widgetId in appWidgetIds) {
      val views = if (bitmap != null) {
        RemoteViews(context.packageName, R.layout.next_prayer_widget).apply {
          setImageViewBitmap(R.id.next_prayer_image, bitmap)
        }
      } else {
        RemoteViews(context.packageName, R.layout.next_prayer_widget_preview)
      }
      views.setOnClickPendingIntent(R.id.root_next_prayer, pendingIntent)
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
