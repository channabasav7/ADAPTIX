package com.example.contextos_flutter

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class AdaptixHomeWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val live = widgetData.getBoolean("liveMode", false)
        val contextName = widgetData.getString("context", "No live context")
            ?.replace('_', ' ')
            ?.replaceFirstChar { it.uppercase() }
            ?: "No live context"
        val battery = widgetData.getInt("battery", 0)
        val network = widgetData.getString("network", "Unknown") ?: "Unknown"
        val noise = widgetData.getString("noise", "Unavailable") ?: "Unavailable"
        val updatedAt = widgetData.getString("updatedAt", "Not updated") ?: "Not updated"

        val launchIntent = context.packageManager.getLaunchIntentForPackage(context.packageName)
        val pendingIntent = launchIntent?.let {
            it.flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            PendingIntent.getActivity(
                context,
                0,
                it,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.adaptix_home_widget).apply {
                setTextViewText(
                    R.id.widget_status,
                    if (live) "LIVE ANALYSIS" else "ANALYSIS OFF",
                )
                setTextViewText(R.id.widget_context, contextName)
                setTextViewText(
                    R.id.widget_readings,
                    if (live) "$battery% battery  |  $network  |  $noise"
                    else "Start analysis in Adaptix to see live readings.",
                )
                setTextViewText(R.id.widget_updated, "Updated $updatedAt")
                if (pendingIntent != null) {
                    setOnClickPendingIntent(R.id.widget_open, pendingIntent)
                    setOnClickPendingIntent(R.id.widget_root, pendingIntent)
                }
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
