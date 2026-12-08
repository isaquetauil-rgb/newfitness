package com.newfitness.newfitness

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/** Widget da tela inicial: treinos da semana, meta e sequência. */
class TreinoWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.treino_widget).apply {
                setTextViewText(
                    R.id.widget_title,
                    widgetData.getString("nf_title", null) ?: "NewFitness",
                )
                setTextViewText(
                    R.id.widget_detail,
                    widgetData.getString("nf_detail", null) ?: "Toque para abrir e treinar",
                )
                setProgressBar(R.id.widget_progress, 100, widgetData.getInt("nf_progress", 0), false)
                setOnClickPendingIntent(
                    R.id.widget_root,
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java),
                )
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
