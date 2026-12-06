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
 * Upcoming Reminders & Vault Stats home-screen widget.
 *
 * Shows a live summary of the user's vault alongside their upcoming enabled
 * reminders. Tapping any reminder opens its parent note in Nook; tapping
 * "+ Add" opens the floating Quick Capture card in reminder mode.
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
        private const val REQUEST_REMINDER_TEMPLATE = 9601

        fun render(context: Context, manager: AppWidgetManager, appWidgetId: Int) {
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

            views.setPendingIntentTemplate(
                R.id.nook_rem_list,
                launchTemplateIntent(context, REQUEST_REMINDER_TEMPLATE + (appWidgetId and 0x0fff)),
            )

            views.setRemoteAdapter(
                R.id.nook_rem_list,
                Intent(context, NookRemindersWidgetService::class.java).apply {
                    putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
                    data = Uri.parse(toUri(Intent.URI_INTENT_SCHEME))
                },
            )
            views.setEmptyView(R.id.nook_rem_list, R.id.nook_rem_empty)

            manager.updateAppWidget(appWidgetId, views)
            manager.notifyAppWidgetViewDataChanged(appWidgetId, R.id.nook_rem_list)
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
    }
}
