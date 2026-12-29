package com.readapp.quran

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri

internal object WidgetBitmapHelper {
  private const val MAX_BITMAP_DIMENSION = 1200

  fun decodeSampledBitmap(path: String): Bitmap? {
    val normalizedPath = path.removePrefix("file://")
    val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
    BitmapFactory.decodeFile(normalizedPath, bounds)
    if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null

    var sampleSize = 1
    while (
      bounds.outWidth / sampleSize > MAX_BITMAP_DIMENSION ||
        bounds.outHeight / sampleSize > MAX_BITMAP_DIMENSION
    ) {
      sampleSize *= 2
    }
    val opts = BitmapFactory.Options().apply { inSampleSize = sampleSize }
    return BitmapFactory.decodeFile(normalizedPath, opts)
  }

  fun buildLaunchPendingIntent(
    context: Context,
    requestCode: Int,
    url: String?,
  ): PendingIntent {
    val launchIntent = Intent(context, MainActivity::class.java).apply {
      flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
      if (!url.isNullOrBlank()) {
        data = Uri.parse(url)
        action = Intent.ACTION_VIEW
      }
    }
    return PendingIntent.getActivity(
      context,
      requestCode,
      launchIntent,
      PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
  }
}
