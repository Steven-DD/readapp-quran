package com.readapp.quran

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin

class AyahStudyWidgetProvider : AppWidgetProvider() {

  private companion object {
    const val ACTION_WIDGET_UPDATE = "es.antonborri.home_widget.action.WIDGET_UPDATE"
  }

  override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
    val data = HomeWidgetPlugin.getData(context)
    val imagePath = data.getString("ayah_study_image", null)
    val bitmap = if (!imagePath.isNullOrBlank()) WidgetBitmapHelper.decodeSampledBitmap(imagePath) else null
    val pendingIntent = WidgetBitmapHelper.buildLaunchPendingIntent(
      context,
      3,
      data.getString("ayah_study_url", null),
    )

    for (widgetId in appWidgetIds) {
      val views = if (bitmap != null) {
        RemoteViews(context.packageName, R.layout.ayah_study_widget).apply {
          setImageViewBitmap(R.id.ayah_study_image, bitmap)
        }
      } else {
        RemoteViews(context.packageName, R.layout.ayah_study_widget_preview)
      }
      views.setOnClickPendingIntent(R.id.root_ayah_study, pendingIntent)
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
