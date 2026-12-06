package com.devparadise.nook

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.os.Bundle
import android.text.Editable
import android.text.TextWatcher
import android.view.View
import android.view.ViewGroup
import android.widget.BaseAdapter
import android.widget.EditText
import android.widget.ImageView
import android.widget.ListView
import android.widget.TextView
import org.json.JSONObject

/**
 * Widget configuration activity.
 *
 * Shown by the launcher when the user adds or reconfigures a Nook widget.
 * Lists every non-locked note published by the Dart side with live search
 * filtering and persists the selection per `appWidgetId`.
 */
class NookWidgetConfigActivity : Activity() {
    private var appWidgetId = AppWidgetManager.INVALID_APPWIDGET_ID
    private val allEntries = mutableListOf<JSONObject>()
    private val filteredEntries = mutableListOf<JSONObject>()
    private lateinit var adapter: NoteAdapter
    private lateinit var emptyView: TextView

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
            index.optJSONObject(i)?.let { allEntries.add(it) }
        }
        filteredEntries.addAll(allEntries)

        val list = findViewById<ListView>(R.id.nook_widget_config_list)
        emptyView = findViewById(R.id.nook_widget_config_empty)
        adapter = NoteAdapter()
        list.adapter = adapter
        updateEmptyState()

        val search = findViewById<EditText>(R.id.nook_widget_config_search)
        search.addTextChangedListener(object : TextWatcher {
            override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) = Unit
            override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) = Unit
            override fun afterTextChanged(s: Editable?) {
                filter(s?.toString().orEmpty())
            }
        })

        findViewById<View>(R.id.nook_widget_config_skip).setOnClickListener {
            finish()
        }
    }

    private fun filter(query: String) {
        val needle = query.trim().lowercase()
        filteredEntries.clear()
        if (needle.isEmpty()) {
            filteredEntries.addAll(allEntries)
        } else {
            for (entry in allEntries) {
                val title = entry.optString("title").lowercase()
                val subtitle = entry.optString("subtitle").lowercase()
                if (title.contains(needle) || subtitle.contains(needle)) {
                    filteredEntries.add(entry)
                }
            }
        }
        adapter.notifyDataSetChanged()
        updateEmptyState()
    }

    private fun updateEmptyState() {
        emptyView.visibility = if (filteredEntries.isEmpty()) View.VISIBLE else View.GONE
    }

    private fun choose(noteId: String, title: String, type: String) {
        NookWidgetContract.saveSelection(this, appWidgetId, noteId, title, type)

        val manager = AppWidgetManager.getInstance(this)
        NookWidgetProvider.render(this, manager, appWidgetId)

        val result = Intent().putExtra(NookWidgetProvider.EXTRA_NOTE_ID, noteId)
        setResult(RESULT_OK, result)
        finish()
    }

    private inner class NoteAdapter : BaseAdapter() {
        override fun getCount(): Int = filteredEntries.size

        override fun getItem(position: Int): JSONObject = filteredEntries[position]

        override fun getItemId(position: Int): Long = position.toLong()

        override fun getView(position: Int, convertView: View?, parent: ViewGroup?): View {
            val view = convertView ?: layoutInflater.inflate(
                R.layout.nook_widget_config_item,
                parent,
                false,
            )
            val entry = filteredEntries[position]
            val icon = view.findViewById<ImageView>(R.id.nook_config_item_icon)
            val title = view.findViewById<TextView>(R.id.nook_config_item_title)
            val subtitle = view.findViewById<TextView>(R.id.nook_config_item_subtitle)

            val type = entry.optString("type", "text")
            icon.setImageResource(iconForType(type))
            icon.setColorFilter(getColor(tintForType(type)))
            title.text = entry.optString("title").ifBlank { "Untitled" }
            subtitle.text = entry.optString("subtitle")

            view.setOnClickListener {
                choose(entry.optString("id"), title.text.toString(), type)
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

        private fun tintForType(type: String): Int = when (type) {
            NookWidgetContract.CAPTURE_TYPE_CHECKLIST -> R.color.nook_widget_icon_task
            NookWidgetContract.CAPTURE_TYPE_DOODLE -> R.color.nook_widget_icon_doodle
            NookWidgetContract.CAPTURE_TYPE_VOICE -> R.color.nook_widget_icon_voice
            NookWidgetContract.CAPTURE_TYPE_REMINDER -> R.color.nook_widget_icon_reminder
            else -> R.color.nook_widget_icon_text
        }
    }
}
