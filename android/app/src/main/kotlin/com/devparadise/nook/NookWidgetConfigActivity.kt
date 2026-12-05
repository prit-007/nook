package com.devparadise.nook

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.os.Bundle
import android.view.View
import android.view.ViewGroup
import android.widget.BaseAdapter
import android.widget.ImageView
import android.widget.ListView
import android.widget.TextView
import org.json.JSONObject

/**
 * Widget configuration activity.
 *
 * Shown by the launcher when the user adds the Nook widget. It lists every
 * note the app has published (the Dart side writes the index into the
 * `home_widget` shared preferences) and lets the user pick the one that
 * should be rendered — read-only and scrollable — on the home screen.
 */
class NookWidgetConfigActivity : Activity() {
    private var appWidgetId = AppWidgetManager.INVALID_APPWIDGET_ID
    private val entries = mutableListOf<JSONObject>()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setResult(RESULT_CANCELED)

        appWidgetId = intent?.extras?.getInt(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        ) ?: AppWidgetManager.INVALID_APPWIDGET_ID

        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            finish()
            return
        }

        setContentView(R.layout.nook_widget_config)

        val index = NookWidgetContract.noteIndex(this)
        for (i in 0 until index.length()) {
            index.optJSONObject(i)?.let { entries.add(it) }
        }

        val list = findViewById<ListView>(R.id.nook_widget_config_list)
        list.adapter = NoteAdapter()

        findViewById<View>(R.id.nook_widget_config_skip).setOnClickListener {
            finish()
        }
    }

    private fun choose(noteId: String, title: String) {
        val prefs = NookWidgetContract.prefs(this)
        prefs.edit()
            .putString(NookWidgetContract.KEY_SELECTED_NOTE_ID, noteId)
            .putString(NookWidgetContract.KEY_SELECTED_NOTE_TITLE, title)
            .apply()

        val manager = AppWidgetManager.getInstance(this)
        NookWidgetProvider.render(this, manager, appWidgetId)

        val result = Intent().putExtra(NookWidgetProvider.EXTRA_NOTE_ID, noteId)
        setResult(RESULT_OK, result)
        finish()
    }

    private inner class NoteAdapter : BaseAdapter() {
        override fun getCount(): Int = entries.size

        override fun getItem(position: Int): JSONObject = entries[position]

        override fun getItemId(position: Int): Long = position.toLong()

        override fun getView(position: Int, convertView: View?, parent: ViewGroup?): View {
            val view = convertView ?: layoutInflater.inflate(
                R.layout.nook_widget_config_item,
                parent,
                false,
            )
            val entry = entries[position]
            val icon = view.findViewById<ImageView>(R.id.nook_config_item_icon)
            val title = view.findViewById<TextView>(R.id.nook_config_item_title)
            val subtitle = view.findViewById<TextView>(R.id.nook_config_item_subtitle)

            val type = entry.optString("type", "text")
            icon.setImageResource(iconForType(type))
            title.text = entry.optString("title").ifBlank { "Untitled" }
            subtitle.text = entry.optString("subtitle")

            view.setOnClickListener {
                choose(entry.optString("id"), title.text.toString())
            }
            return view
        }

        private fun iconForType(type: String): Int = when (type) {
            NookWidgetContract.CAPTURE_TYPE_CHECKLIST -> R.drawable.ic_widget_task
            NookWidgetContract.CAPTURE_TYPE_DOODLE -> R.drawable.ic_widget_doodle
            NookWidgetContract.CAPTURE_TYPE_VOICE -> R.drawable.ic_widget_voice
            NookWidgetContract.CAPTURE_TYPE_REMINDER -> R.drawable.ic_widget_reminder
            else -> R.drawable.ic_widget_note
        }
    }
}
