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
import org.json.JSONObject

/**
 * Upcoming Reminders & Vault Stats home-screen widget.
 *
 * Shows a live summary of the user's vault alongside their upcoming enabled
 * reminders. Tapping any reminder opens its parent note in Nook; tapping
 * "+ Add" opens the floating Quick Capture card in reminder mode.
 *
 * The reminder rows are rendered straight into the widget's [RemoteViews]:
 * a collection adapter would need a bound adapter service, and a service
 * that cannot be bound leaves the launcher showing "couldn't load".
 */
class NookRemindersWidgetProvider : AppWidgetProvider() {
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
        private const val REQUEST_REMINDER_BASE = 9601

        /** How many reminders are rendered into the widget. */
        private const val MAX_REMINDER_ROWS = 4

        fun render(context: Context, manager: AppWidgetManager, appWidgetId: Int) {
            try {
                renderBody(context, manager, appWidgetId)
            } catch (e: Throwable) {
                runCatching {
                    manager.updateAppWidget(appWidgetId, fallbackViews(context))
                }
            }
        }

        private fun renderBody(
            context: Context,
            manager: AppWidgetManager,
            appWidgetId: Int,
        ) {
            val views = RemoteViews(context.packageName, R.layout.nook_reminders_widget)

            val stats = NookWidgetContract.vaultStats(context)
            val notesCount = stats.optInt("notesCount", 0)
            val remindersCount = stats.optInt("remindersCount", 0)
            val statsText = if (notesCount > 0 || remindersCount > 0) {
                "$notesCount notes · $remindersCount due"
            } else {
                context.getString(R.string.nook_reminders_widget_subtitle_default)
            }
            views.setTextViewText(R.id.nook_rem_stats, statsText)

            val addIntent = HomeWidgetLaunchIntent.getActivity(
                context,
                QuickCaptureActivity::class.java,
                Uri.parse(NookWidgetContract.captureUri(NookWidgetContract.CAPTURE_TYPE_REMINDER)),
            )
            views.setOnClickPendingIntent(R.id.nook_rem_add_btn, addIntent)

            renderReminders(context, views, REQUEST_REMINDER_BASE + (appWidgetId and 0x0fff))

            manager.updateAppWidget(appWidgetId, views)
        }

        /** Renders the upcoming reminders inline. */
        private fun renderReminders(
            context: Context,
            views: RemoteViews,
            requestCode: Int,
        ) {
            val array = NookWidgetContract.upcomingReminders(context)
            val items = (0 until array.length()).mapNotNull { array.optJSONObject(it) }

            if (items.isEmpty()) {
                views.setViewVisibility(R.id.nook_rem_excerpt, View.VISIBLE)
                views.setTextViewText(
                    R.id.nook_rem_excerpt,
                    context.getString(R.string.nook_reminders_widget_empty),
                )
                return
            }

            views.setViewVisibility(R.id.nook_rem_excerpt, View.GONE)

            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
                // No nested RemoteViews before Android 12 — show a text summary.
                views.setViewVisibility(R.id.nook_rem_excerpt, View.VISIBLE)
                views.setTextViewText(
                    R.id.nook_rem_excerpt,
                    items.take(MAX_REMINDER_ROWS).joinToString("\n") { item ->
                        val time = item.optString("timeLabel", "")
                        val title = item.optString("title", "Reminder")
                        if (time.isEmpty()) title else "$title · $time"
                    },
                )
                return
            }

            for (item in items.take(MAX_REMINDER_ROWS)) {
                val row = reminderViews(context, item)
                val noteId = item.optString("noteId", "")
                if (noteId.isNotEmpty()) {
                    row.setOnClickPendingIntent(
                        R.id.nook_rem_row_root,
                        launchIntent(
                            context,
                            NookWidgetContract.noteUri(noteId),
                            requestCode,
                        ),
                    )
                }
                views.addView(R.id.nook_rem_list_container, row)
            }
        }

        /** Builds one styled row for a single reminder. */
        private fun reminderViews(context: Context, item: JSONObject): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.nook_reminders_widget_row)

            views.setTextViewText(
                R.id.nook_rem_row_title,
                item.optString("title", "Reminder").ifBlank { "Reminder" },
            )
            views.setTextViewText(
                R.id.nook_rem_row_time,
                item.optString("timeLabel", ""),
            )
            val repeat = item.optString("repeat", "none")
            if (repeat != "none" && repeat.isNotEmpty()) {
                views.setViewVisibility(R.id.nook_rem_row_repeat, View.VISIBLE)
                views.setTextViewText(R.id.nook_rem_row_repeat, repeat)
            } else {
                views.setViewVisibility(R.id.nook_rem_row_repeat, View.GONE)
            }

            return views
        }

        /** Minimal card used when the regular render fails. */
        private fun fallbackViews(context: Context): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.nook_reminders_widget)
            views.setTextViewText(
                R.id.nook_rem_stats,
                context.getString(R.string.nook_reminders_widget_subtitle_default),
            )
            views.setViewVisibility(R.id.nook_rem_excerpt, View.VISIBLE)
            views.setTextViewText(
                R.id.nook_rem_excerpt,
                context.getString(R.string.nook_reminders_widget_empty),
            )
            return views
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
