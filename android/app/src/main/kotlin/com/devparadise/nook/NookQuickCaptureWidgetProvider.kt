package com.devparadise.nook

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent

/**
 * Compact 4×1 Quick Capture Strip widget.
 *
 * Gives one-tap access to all 5 capture modes (Note, Task, Sketch, Voice,
 * Reminder) in a sleek pill dock without occupying vertical space for note
 * content.
 */
class NookQuickCaptureWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (appWidgetId in appWidgetIds) {
            render(context, appWidgetManager, appWidgetId)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: android.os.Bundle?,
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        render(context, appWidgetManager, appWidgetId)
    }

    companion object {
        fun render(context: Context, manager: AppWidgetManager, appWidgetId: Int) {
            val views = RemoteViews(context.packageName, R.layout.nook_quick_capture_widget)

            val options = manager.getAppWidgetOptions(appWidgetId)
            val minWidthDp = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 250) ?: 250
            val showLabels = minWidthDp >= 240
            val labelVis = if (showLabels) View.VISIBLE else View.GONE
            views.setViewVisibility(R.id.nook_qc_lbl_note, labelVis)
            views.setViewVisibility(R.id.nook_qc_lbl_task, labelVis)
            views.setViewVisibility(R.id.nook_qc_lbl_doodle, labelVis)
            views.setViewVisibility(R.id.nook_qc_lbl_voice, labelVis)
            views.setViewVisibility(R.id.nook_qc_lbl_reminder, labelVis)

            bindCapture(context, views, R.id.nook_qc_btn_note, NookWidgetContract.CAPTURE_TYPE_TEXT)
            bindCapture(context, views, R.id.nook_qc_btn_task, NookWidgetContract.CAPTURE_TYPE_CHECKLIST)
            bindCapture(context, views, R.id.nook_qc_btn_doodle, NookWidgetContract.CAPTURE_TYPE_DOODLE)
            bindCapture(context, views, R.id.nook_qc_btn_voice, NookWidgetContract.CAPTURE_TYPE_VOICE)
            bindCapture(context, views, R.id.nook_qc_btn_reminder, NookWidgetContract.CAPTURE_TYPE_REMINDER)

            manager.updateAppWidget(appWidgetId, views)
        }

        private fun bindCapture(
            context: Context,
            views: RemoteViews,
            viewId: Int,
            type: String,
        ) {
            val intent = HomeWidgetLaunchIntent.getActivity(
                context,
                QuickCaptureActivity::class.java,
                Uri.parse(NookWidgetContract.captureUri(type)),
            )
            views.setOnClickPendingIntent(viewId, intent)
        }
    }
}
