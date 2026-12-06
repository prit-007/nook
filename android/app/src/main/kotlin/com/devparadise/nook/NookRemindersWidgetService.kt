package com.devparadise.nook

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import org.json.JSONObject

/**
 * Backs the scrollable list of upcoming reminders inside
 * [NookRemindersWidgetProvider].
 */
class NookRemindersWidgetService :
    RemoteViewsService(),
    RemoteViewsService.RemoteViewsFactory {
    private val delegate by lazy { RemindersFactory(applicationContext) }

    override fun onGetViewFactory(intent: Intent): RemoteViewsService.RemoteViewsFactory =
        RemindersFactory(applicationContext)

    override fun onCreate() = delegate.onCreate()
    override fun onDataSetChanged() = delegate.onDataSetChanged()
    override fun onDestroy() = delegate.onDestroy()
    override fun getCount(): Int = delegate.getCount()
    override fun getViewAt(position: Int): RemoteViews = delegate.getViewAt(position)
    override fun getLoadingView(): RemoteViews? = delegate.getLoadingView()
    override fun getViewTypeCount(): Int = delegate.getViewTypeCount()
    override fun getItemId(position: Int): Long = delegate.getItemId(position)
    override fun hasStableIds(): Boolean = delegate.hasStableIds()

    class RemindersFactory(
        private val context: Context,
    ) : RemoteViewsService.RemoteViewsFactory {
        private var items: List<JSONObject> = emptyList()

        override fun onCreate() = Unit

        override fun onDataSetChanged() {
            val array = NookWidgetContract.upcomingReminders(context)
            items = (0 until array.length()).mapNotNull { array.optJSONObject(it) }
        }

        override fun onDestroy() = Unit

        override fun getCount(): Int = items.size

        override fun getViewAt(position: Int): RemoteViews {
            val item = items.getOrNull(position) ?: return RemoteViews(
                context.packageName,
                R.layout.nook_reminders_widget_row,
            )
            val views = RemoteViews(context.packageName, R.layout.nook_reminders_widget_row)

            val noteId = item.optString("noteId", "")
            if (noteId.isNotEmpty()) {
                val fillIn = Intent().apply {
                    data = Uri.parse(NookWidgetContract.noteUri(noteId))
                }
                views.setOnClickFillInIntent(R.id.nook_rem_row_root, fillIn)
            }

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

        override fun getLoadingView(): RemoteViews? = null
        override fun getViewTypeCount(): Int = 1
        override fun getItemId(position: Int): Long = position.toLong()
        override fun hasStableIds(): Boolean = true
    }
}
