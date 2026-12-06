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
 * Nook home-screen widget.
 *
 * Layout:
 *  - header with note-type badge, selected note title, "Switch" / "Open" pills,
 *  - a scrollable, read-only list of that note's blocks (headings, paragraphs,
 *    checklist items, images and doodles) rendered by [NookWidgetService]
 *    (hidden automatically when resized into a compact 1-row capture bar),
 *  - a row of five one-tap capture buttons (note / task / sketch / voice /
 *    reminder) that open the floating quick-write card.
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

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        super.onDeleted(context, appWidgetIds)
        for (appWidgetId in appWidgetIds) {
            NookWidgetContract.clearSelection(context, appWidgetId)
        }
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

        private const val COMPACT_HEIGHT_THRESHOLD_DP = 130

        fun render(context: Context, manager: AppWidgetManager, appWidgetId: Int) {
            val views = RemoteViews(context.packageName, R.layout.nook_widget)

            val selectedId = NookWidgetContract.selectedNoteId(context, appWidgetId)
            val selectedTitle = NookWidgetContract.selectedNoteTitle(context, appWidgetId)

            views.setTextViewText(
                R.id.nook_widget_note_title,
                selectedTitle?.takeIf { it.isNotBlank() }
                    ?: context.getString(R.string.nook_widget_no_note),
            )
            views.setViewVisibility(
                R.id.nook_widget_open_btn,
                if (selectedId != null) View.VISIBLE else View.GONE,
            )

            // Note-type badge in the header.
            val type = NookWidgetContract.selectedNoteType(context, appWidgetId)
            views.setImageViewResource(R.id.nook_widget_type_icon, iconForType(type))
            views.setInt(
                R.id.nook_widget_type_icon,
                "setColorFilter",
                context.getColor(tintForType(type)),
            )

            // Responsive compact mode when resized short.
            val options = manager.getAppWidgetOptions(appWidgetId)
            val minHeightDp = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 180) ?: 180
            val showBody = minHeightDp >= COMPACT_HEIGHT_THRESHOLD_DP
            views.setViewVisibility(R.id.nook_widget_body_container, if (showBody) View.VISIBLE else View.GONE)
            views.setViewVisibility(R.id.nook_widget_top_divider, if (showBody) View.VISIBLE else View.GONE)

            // One-tap capture buttons.
            bindCapture(context, views, R.id.nook_widget_btn_note, NookWidgetContract.CAPTURE_TYPE_TEXT)
            bindCapture(context, views, R.id.nook_widget_btn_task, NookWidgetContract.CAPTURE_TYPE_CHECKLIST)
            bindCapture(context, views, R.id.nook_widget_btn_doodle, NookWidgetContract.CAPTURE_TYPE_DOODLE)
            bindCapture(context, views, R.id.nook_widget_btn_voice, NookWidgetContract.CAPTURE_TYPE_VOICE)
            bindCapture(context, views, R.id.nook_widget_btn_reminder, NookWidgetContract.CAPTURE_TYPE_REMINDER)

            // Open the selected note in the app, or open the note picker if none is pinned yet.
            if (selectedId != null) {
                val openCode = REQUEST_OPEN_BASE + (appWidgetId and 0x0fff) * 4
                views.setOnClickPendingIntent(
                    R.id.nook_widget_open_btn,
                    launchIntent(context, NookWidgetContract.noteUri(selectedId), openCode),
                )
                views.setOnClickPendingIntent(
                    R.id.nook_widget_note_title,
                    launchIntent(context, NookWidgetContract.noteUri(selectedId), openCode + 1),
                )
                views.setPendingIntentTemplate(
                    R.id.nook_widget_list,
                    launchTemplateIntent(context, openCode + 2),
                )
            } else {
                views.setOnClickPendingIntent(
                    R.id.nook_widget_note_title,
                    reconfigureIntent(context, appWidgetId),
                )
            }

            views.setOnClickPendingIntent(
                R.id.nook_widget_type_icon,
                reconfigureIntent(context, appWidgetId),
            )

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
            manager.notifyAppWidgetViewDataChanged(appWidgetId, R.id.nook_widget_list)
        }

        private const val REQUEST_OPEN_BASE = 9100
        private const val REQUEST_CONFIG_BASE = 14000

        /** Drawable that represents a note type in the widget header. */
        private fun iconForType(type: String?): Int = when (type) {
            NookWidgetContract.CAPTURE_TYPE_CHECKLIST -> R.drawable.ic_widget_task
            NookWidgetContract.CAPTURE_TYPE_DOODLE -> R.drawable.ic_widget_doodle
            NookWidgetContract.CAPTURE_TYPE_VOICE -> R.drawable.ic_widget_voice
            NookWidgetContract.CAPTURE_TYPE_REMINDER -> R.drawable.ic_widget_reminder
            else -> R.drawable.ic_widget_note
        }

        /** Tint that matches the note type. */
        private fun tintForType(type: String?): Int = when (type) {
            NookWidgetContract.CAPTURE_TYPE_CHECKLIST -> R.color.nook_widget_icon_task
            NookWidgetContract.CAPTURE_TYPE_DOODLE -> R.color.nook_widget_icon_doodle
            NookWidgetContract.CAPTURE_TYPE_VOICE -> R.color.nook_widget_icon_voice
            NookWidgetContract.CAPTURE_TYPE_REMINDER -> R.color.nook_widget_icon_reminder
            NookWidgetContract.CAPTURE_TYPE_TEXT -> R.color.nook_widget_icon_text
            else -> R.color.nook_widget_accent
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

        private fun reconfigureIntent(context: Context, appWidgetId: Int): PendingIntent {
            val intent = Intent(context, NookWidgetConfigActivity::class.java).apply {
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            var flags = PendingIntent.FLAG_UPDATE_CURRENT
            if (Build.VERSION.SDK_INT >= 23) {
                flags = flags or PendingIntent.FLAG_IMMUTABLE
            }
            return PendingIntent.getActivity(
                context,
                REQUEST_CONFIG_BASE + appWidgetId,
                intent,
                flags,
            )
        }

        private fun launchTemplateIntent(context: Context, requestCode: Int): PendingIntent {
            val intent = Intent(context, MainActivity::class.java).apply {
                action = "es.antonborri.home_widget.action.LAUNCH"
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
            var flags = PendingIntent.FLAG_UPDATE_CURRENT
            if (Build.VERSION.SDK_INT >= 31) {
                flags = flags or PendingIntent.FLAG_MUTABLE
            }
            return PendingIntent.getActivity(context, requestCode, intent, flags)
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
