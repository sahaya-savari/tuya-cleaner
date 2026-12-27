package com.siftix.siftix

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Environment
import android.os.StatFs
import android.widget.RemoteViews

/**
 * Lightweight home-screen widget showing live free storage and a quick Scan button.
 */
class TuyaHomeWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) {
            updateWidget(context, appWidgetManager, id)
        }
    }

    companion object {
        fun updateAll(context: Context) {
            val mgr = AppWidgetManager.getInstance(context)
            val ids = mgr.getAppWidgetIds(ComponentName(context, TuyaHomeWidgetProvider::class.java))
            for (id in ids) {
                updateWidget(context, mgr, id)
            }
        }

        private fun updateWidget(context: Context, mgr: AppWidgetManager, id: Int) {
            val freeLabel = try {
                val stat = StatFs(Environment.getExternalStorageDirectory().absolutePath)
                val freeGb = stat.availableBytes / (1024.0 * 1024.0 * 1024.0)
                val totalGb = stat.totalBytes / (1024.0 * 1024.0 * 1024.0)
                "%.1f GB free of %.0f GB".format(freeGb, totalGb)
            } catch (_: Exception) {
                "Tap to scan storage"
            }

            val scanIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra("shortcut_action", "onetap")
            }
            val scanPi = PendingIntent.getActivity(
                context,
                0,
                scanIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val reviewIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra("shortcut_action", "review")
            }
            val reviewPi = PendingIntent.getActivity(
                context,
                1,
                reviewIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val views = RemoteViews(context.packageName, R.layout.tuya_home_widget).apply {
                setTextViewText(R.id.tuya_widget_free, freeLabel)
                setOnClickPendingIntent(R.id.tuya_widget_root, scanPi)
                setOnClickPendingIntent(R.id.tuya_widget_action, scanPi)
                setOnClickPendingIntent(R.id.tuya_widget_review, reviewPi)
            }
            mgr.updateAppWidget(id, views)
        }
    }
}
