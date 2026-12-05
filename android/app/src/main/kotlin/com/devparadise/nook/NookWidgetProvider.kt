package com.devparadise.nook

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent

/**
 * Nook home-screen widget.
 *
 * Layout:
 *  - a row of five one-tap capture buttons (note / task / sketch / voice /
 *    reminder) that open the floating quick-write card,
 *  - the title of the note the user selected for this widget plus an "Open"
 *    button that jumps straight into that note,
 *  - a scrollable, read-only list of that note's blocks (headings, paragraphs,
 *    checklist items, images and doodles) rendered by [NookWidgetService].
 */
class NookWidgetProvider : AppWidgetProvider() {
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

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_REFRESH) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                android.content.ComponentName(context, NookWidgetProvider::class.java),
            )
            for (id in ids) render(context, manager, id)
        }
    }

    companion object {
        const val ACTION_REFRESH = "com.nook.action.REFRESH_WIDGET"

        /** Extra used by the configuration activity to return the selection. */
        const val EXTRA_NOTE_ID = "nook_widget_note_id"

        fun render(context: Context, manager: AppWidgetManager, appWidgetId: Int) {
            val views = RemoteViews(context.packageName, R.layout.nook_widget)

            val selectedId = NookWidgetContract.selectedNoteId(context)
            val selectedTitle = NookWidgetContract.selectedNoteTitle(context)

            views.setTextViewText(
                R.id.nook_widget_note_title,
                selectedTitle?.takeIf { it.isNotBlank() }
                    ?: context.getString(R.string.nook_widget_no_note),
            )
            views.setViewVisibility(
                R.id.nook_widget_open_btn,
                if (selectedId != null) android.view.View.VISIBLE else android.view.View.GONE,
            )

            // One-tap capture buttons.
            bindCapture(context, views, R.id.nook_widget_btn_note, NookWidgetContract.CAPTURE_TYPE_TEXT)
            bindCapture(context, views, R.id.nook_widget_btn_task, NookWidgetContract.CAPTURE_TYPE_CHECKLIST)
            bindCapture(context, views, R.id.nook_widget_btn_doodle, NookWidgetContract.CAPTURE_TYPE_DOODLE)
            bindCapture(context, views, R.id.nook_widget_btn_voice, NookWidgetContract.CAPTURE_TYPE_VOICE)
            bindCapture(context, views, R.id.nook_widget_btn_reminder, NookWidgetContract.CAPTURE_TYPE_REMINDER)

            // Open the selected note in the app.
            if (selectedId != null) {
                views.setOnClickPendingIntent(
                    R.id.nook_widget_open_btn,
                    launchIntent(context, NookWidgetContract.noteUri(selectedId), REQUEST_OPEN_NOTE),
                )
                views.setOnClickPendingIntent(
                    R.id.nook_widget_note_title,
                    launchIntent(context, NookWidgetContract.noteUri(selectedId), REQUEST_OPEN_TITLE),
                )
            }

            // Scrollable read-only body.
            views.setRemoteAdapter(
                R.id.nook_widget_list,
                Intent(context, NookWidgetService::class.java).apply {
                    putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
                    data = Uri.parse(toUri(Intent.URI_INTENT_SCHEME))
                },
            )
            views.setEmptyView(R.id.nook_widget_list, R.id.nook_widget_empty)

            manager.updateAppWidget(appWidgetId, views)
        }

        private const val REQUEST_OPEN_NOTE = 9101
        private const val REQUEST_OPEN_TITLE = 9102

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

        private fun launchIntent(context: Context, uri: String, requestCode: Int): PendingIntent {
            val intent = Intent(context, MainActivity::class.java).apply {
                data = Uri.parse(uri)
                action = "es.antonborri.home_widget.action.LAUNCH"
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
            var flags = PendingIntent.FLAG_UPDATE_CURRENT
            if (Build.VERSION.SDK_INT >= 23) {
                flags = flags or PendingIntent.FLAG_IMMUTABLE
            }
            return PendingIntent.getActivity(context, requestCode, intent, flags)
        }
    }
}
