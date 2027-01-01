package com.devparadise.nook.widget

import android.content.Context

enum class WidgetSource(val key: String) {
    PINNED("pinned"),
    NOTE("note"),
    COLLECTION("collection"),
    TAG("tag");

    companion object {
        fun fromKey(key: String?): WidgetSource =
            entries.firstOrNull { it.key == key } ?: PINNED
    }
}

enum class WidgetStyle(val key: String, val label: String) {
    EDITORIAL("editorial", "Editorial"),
    STICKER("sticker", "Sticker"),
    MINIMAL("minimal", "Minimal"),
    INK("ink", "Ink (AMOLED)");

    companion object {
        fun fromKey(key: String?): WidgetStyle =
            entries.firstOrNull { it.key == key } ?: EDITORIAL
    }
}

data class PosterWidgetConfig(
    val source: WidgetSource = WidgetSource.PINNED,
    val noteId: String? = null,
    val style: WidgetStyle = WidgetStyle.EDITORIAL,
    val cyclingEnabled: Boolean = true,
    val rotationIndex: Int = 0,
)

/**
 * SharedPreferences store keyed by `appWidgetId` for per-instance widget
 * configuration (source, style, cycling state, rotation index).
 */
object WidgetConfigStore {
    private const val PREFS = "nook_glance_widget_config"

    private fun prefs(ctx: Context) =
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun save(ctx: Context, appWidgetId: Int, config: PosterWidgetConfig) {
        prefs(ctx).edit()
            .putString("source_$appWidgetId", config.source.key)
            .putString("note_id_$appWidgetId", config.noteId)
            .putString("style_$appWidgetId", config.style.key)
            .putBoolean("cycling_$appWidgetId", config.cyclingEnabled)
            .putInt("rotation_$appWidgetId", config.rotationIndex)
            .apply()
    }

    fun get(ctx: Context, appWidgetId: Int): PosterWidgetConfig {
        val p = prefs(ctx)
        return PosterWidgetConfig(
            source = WidgetSource.fromKey(p.getString("source_$appWidgetId", null)),
            noteId = p.getString("note_id_$appWidgetId", null),
            style = WidgetStyle.fromKey(p.getString("style_$appWidgetId", null)),
            cyclingEnabled = p.getBoolean("cycling_$appWidgetId", true),
            rotationIndex = p.getInt("rotation_$appWidgetId", 0),
        )
    }

    fun clear(ctx: Context, appWidgetId: Int) {
        prefs(ctx).edit()
            .remove("source_$appWidgetId")
            .remove("note_id_$appWidgetId")
            .remove("style_$appWidgetId")
            .remove("cycling_$appWidgetId")
            .remove("rotation_$appWidgetId")
            .apply()
    }

    fun advance(ctx: Context, appWidgetId: Int) {
        val current = get(ctx, appWidgetId)
        save(ctx, appWidgetId, current.copy(rotationIndex = current.rotationIndex + 1))
    }

    /**
     * Resolves which [NoteCard] a widget instance should render given its
     * configuration and the current snapshot.
     *
     * Locked notes are excluded from auto-cycling pools.
     */
    fun resolve(ctx: Context, appWidgetId: Int, notes: List<NoteCard>): NoteCard? {
        if (notes.isEmpty()) return null
        val config = get(ctx, appWidgetId)

        if (config.source == WidgetSource.NOTE && config.noteId != null) {
            notes.firstOrNull { it.id == config.noteId }?.let { return it }
        }

        val unlocked = notes.filter { !it.locked }
        val pool = when (config.source) {
            WidgetSource.PINNED -> unlocked.filter { it.pinned }.ifEmpty { unlocked }
            else -> unlocked
        }
        if (pool.isEmpty()) return notes.firstOrNull()

        val index = if (config.cyclingEnabled) {
            ((config.rotationIndex % pool.size) + pool.size) % pool.size
        } else {
            0
        }
        return pool[index]
    }
}
