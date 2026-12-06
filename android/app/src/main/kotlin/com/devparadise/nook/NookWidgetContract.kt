package com.devparadise.nook

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

/**
 * Shared contract between the Dart side (which publishes widget data through
 * `package:home_widget`) and the native widget rendering code.
 *
 * The Dart side writes into the `home_widget` plugin's shared preferences
 * file, so the native code can read the same payload without going through a
 * method channel.
 */
object NookWidgetContract {
    /** Shared preferences file used by `package:home_widget`. */
    const val PREFS = "HomeWidgetPreferences"

    /** JSON array of selectable notes: `{id, title, type, time}`. */
    const val KEY_NOTE_INDEX = "nook_widget_note_index_json"

    /**
     * JSON object mapping note id → array of blocks for that note
     * (see `WidgetBlock` below).
     */
    const val KEY_BLOCKS = "nook_widget_blocks_map_json"

    /** Id of the note the widget should render. */
    const val KEY_SELECTED_NOTE_ID = "nook_widget_selected_note_id"

    /** Title of the selected note (kept in sync by the Dart side). */
    const val KEY_SELECTED_NOTE_TITLE = "nook_widget_selected_note_title"

    /** Type of the selected note (text | checklist | doodle | voice | reminder). */
    const val KEY_SELECTED_NOTE_TYPE = "nook_widget_selected_note_type"

    /** JSON array of upcoming reminders: `{id, noteId, title, timeLabel, repeat}`. */
    const val KEY_REMINDERS_JSON = "nook_widget_reminders_json"

    /** JSON object of vault stats: `{notesCount, remindersCount}`. */
    const val KEY_VAULT_STATS_JSON = "nook_widget_vault_stats_json"

    const val CAPTURE_TYPE_TEXT = "text"
    const val CAPTURE_TYPE_CHECKLIST = "checklist"
    const val CAPTURE_TYPE_DOODLE = "doodle"
    const val CAPTURE_TYPE_VOICE = "voice"
    const val CAPTURE_TYPE_REMINDER = "reminder"

    /** Intent extra carrying the capture type to the quick-write card. */
    const val EXTRA_CAPTURE_TYPE = "nook_capture_type"

    const val URI_SCHEME = "nook"
    const val HOST_CAPTURE = "capture"
    const val HOST_NOTE = "note"

    fun captureUri(type: String): String = "$URI_SCHEME://$HOST_CAPTURE?type=$type"

    fun noteUri(noteId: String): String = "$URI_SCHEME://$HOST_NOTE/$noteId"

    fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun saveSelection(
        context: Context,
        appWidgetId: Int,
        noteId: String,
        title: String,
        type: String,
    ) {
        prefs(context).edit()
            .putString("${KEY_SELECTED_NOTE_ID}_$appWidgetId", noteId)
            .putString("${KEY_SELECTED_NOTE_TITLE}_$appWidgetId", title)
            .putString("${KEY_SELECTED_NOTE_TYPE}_$appWidgetId", type)
            // Also update global fallback for single-widget/legacy callers.
            .putString(KEY_SELECTED_NOTE_ID, noteId)
            .putString(KEY_SELECTED_NOTE_TITLE, title)
            .putString(KEY_SELECTED_NOTE_TYPE, type)
            .apply()
    }

    fun clearSelection(context: Context, appWidgetId: Int) {
        prefs(context).edit()
            .remove("${KEY_SELECTED_NOTE_ID}_$appWidgetId")
            .remove("${KEY_SELECTED_NOTE_TITLE}_$appWidgetId")
            .remove("${KEY_SELECTED_NOTE_TYPE}_$appWidgetId")
            .apply()
    }

    fun selectedNoteId(context: Context, appWidgetId: Int = -1): String? {
        val p = prefs(context)
        if (appWidgetId >= 0) {
            p.getString("${KEY_SELECTED_NOTE_ID}_$appWidgetId", null)?.let { return it }
        }
        return p.getString(KEY_SELECTED_NOTE_ID, null)
    }

    fun selectedNoteTitle(context: Context, appWidgetId: Int = -1): String? {
        val id = selectedNoteId(context, appWidgetId)
        if (id != null) {
            indexEntry(context, id)?.optString("title")?.takeIf { it.isNotBlank() }?.let {
                return it
            }
        }
        val p = prefs(context)
        if (appWidgetId >= 0) {
            p.getString("${KEY_SELECTED_NOTE_TITLE}_$appWidgetId", null)?.let { return it }
        }
        return p.getString(KEY_SELECTED_NOTE_TITLE, null)
    }

    fun selectedNoteType(context: Context, appWidgetId: Int = -1): String? {
        val id = selectedNoteId(context, appWidgetId)
        if (id != null) {
            indexEntry(context, id)?.optString("type")?.takeIf { it.isNotBlank() }?.let {
                return it
            }
        }
        val p = prefs(context)
        if (appWidgetId >= 0) {
            p.getString("${KEY_SELECTED_NOTE_TYPE}_$appWidgetId", null)?.let { return it }
        }
        return p.getString(KEY_SELECTED_NOTE_TYPE, null)
    }

    private fun indexEntry(context: Context, noteId: String): JSONObject? {
        val index = noteIndex(context)
        for (i in 0 until index.length()) {
            val item = index.optJSONObject(i) ?: continue
            if (item.optString("id") == noteId) return item
        }
        return null
    }

    /**
     * The blocks of the currently selected note.
     *
     * The Dart side publishes a map of note id → blocks so the launcher can
     * offer a note picker; this resolves the entry for the selected note.
     */
    fun blocks(context: Context, appWidgetId: Int = -1): JSONArray {
        val selectedId = selectedNoteId(context, appWidgetId) ?: return JSONArray()
        val raw = prefs(context).getString(KEY_BLOCKS, null) ?: return JSONArray()
        return try {
            JSONObject(raw).optJSONArray(selectedId) ?: JSONArray()
        } catch (e: Exception) {
            JSONArray()
        }
    }

    fun noteIndex(context: Context): JSONArray {
        val raw = prefs(context).getString(KEY_NOTE_INDEX, null) ?: return JSONArray()
        return try {
            JSONArray(raw)
        } catch (e: Exception) {
            JSONArray()
        }
    }

    fun upcomingReminders(context: Context): JSONArray {
        val raw = prefs(context).getString(KEY_REMINDERS_JSON, null) ?: return JSONArray()
        return try {
            JSONArray(raw)
        } catch (e: Exception) {
            JSONArray()
        }
    }

    fun vaultStats(context: Context): JSONObject {
        val raw = prefs(context).getString(KEY_VAULT_STATS_JSON, null) ?: return JSONObject()
        return try {
            JSONObject(raw)
        } catch (e: Exception) {
            JSONObject()
        }
    }
}

/** One read-only block rendered inside the widget's scrollable list. */
data class WidgetBlock(
    val kind: String,
    val text: String = "",
    val checked: Boolean = false,
    val path: String? = null,
    val level: Int = 1,
) {
    companion object {
        const val KIND_HEADING = "heading"
        const val KIND_PARAGRAPH = "paragraph"
        const val KIND_CHECKLIST = "checklist"
        const val KIND_IMAGE = "image"
        const val KIND_DOODLE = "doodle"

        fun fromJson(json: JSONObject): WidgetBlock = WidgetBlock(
            kind = json.optString("kind", KIND_PARAGRAPH),
            text = json.optString("text", ""),
            checked = json.optBoolean("checked", false),
            path = json.optString("path", "").ifEmpty { null },
            level = json.optInt("level", 1),
        )
    }
}
