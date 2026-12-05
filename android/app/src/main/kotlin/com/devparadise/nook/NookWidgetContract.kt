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

    /** JSON array of blocks for the selected note (see `WidgetBlock` below). */
    const val KEY_BLOCKS = "nook_widget_blocks_json"

    /** Id of the note the widget should render. */
    const val KEY_SELECTED_NOTE_ID = "nook_widget_selected_note_id"

    /** Title of the selected note (kept in sync by the Dart side). */
    const val KEY_SELECTED_NOTE_TITLE = "nook_widget_selected_note_title"

    const val CAPTURE_TYPE_TEXT = "text"
    const val CAPTURE_TYPE_CHECKLIST = "checklist"
    const val CAPTURE_TYPE_DOODLE = "doodle"
    const val CAPTURE_TYPE_VOICE = "voice"
    const val CAPTURE_TYPE_REMINDER = "reminder"

    const val URI_SCHEME = "nook"
    const val HOST_CAPTURE = "capture"
    const val HOST_NOTE = "note"

    fun captureUri(type: String): String = "$URI_SCHEME://$HOST_CAPTURE?type=$type"

    fun noteUri(noteId: String): String = "$URI_SCHEME://$HOST_NOTE/$noteId"

    fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun selectedNoteId(context: Context): String? =
        prefs(context).getString(KEY_SELECTED_NOTE_ID, null)

    fun selectedNoteTitle(context: Context): String? =
        prefs(context).getString(KEY_SELECTED_NOTE_TITLE, null)

    fun blocks(context: Context): JSONArray {
        val raw = prefs(context).getString(KEY_BLOCKS, null) ?: return JSONArray()
        return try {
            JSONArray(raw)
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
}

/** One read-only block rendered inside the widget's scrollable list. */
data class WidgetBlock(
    val kind: String,
    val text: String = "",
    val checked: Boolean = false,
    val path: String? = null,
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
        )
    }
}
