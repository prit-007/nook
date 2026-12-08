package com.devparadise.nook

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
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
            // Sketch and Voice need the full editor (the doodle canvas and the
            // voice-memo sheet live there), so they open the app directly. The
            // remaining modes use the floating quick-write card, which creates
            // the note without pulling the whole editor into view.
            if (type == NookWidgetContract.CAPTURE_TYPE_DOODLE ||
                type == NookWidgetContract.CAPTURE_TYPE_VOICE
            ) {
                val intent = Intent(context, MainActivity::class.java).apply {
                    data = Uri.parse(NookWidgetContract.captureUri(type))
                    action = "es.antonborri.home_widget.action.LAUNCH"
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
                }
                var flags = PendingIntent.FLAG_UPDATE_CURRENT
                if (Build.VERSION.SDK_INT >= 23) {
                    flags = flags or PendingIntent.FLAG_IMMUTABLE
                }
                views.setOnClickPendingIntent(
                    viewId,
                    PendingIntent.getActivity(
                        context,
                        REQUEST_CAPTURE_BASE + viewId,
                        intent,
                        flags,
                    ),
                )
                return
            }

            val overlay = HomeWidgetLaunchIntent.getActivity(
                context,
                QuickCaptureActivity::class.java,
                Uri.parse(NookWidgetContract.captureUri(type)),
            )
            views.setOnClickPendingIntent(viewId, overlay)
        }

        private const val REQUEST_CAPTURE_BASE = 16000
    }
}
