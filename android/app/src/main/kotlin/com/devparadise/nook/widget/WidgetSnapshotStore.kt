package com.devparadise.nook.widget

import android.content.Context
import android.content.res.Configuration
import org.json.JSONObject
import java.io.File
import java.nio.charset.StandardCharsets
import javax.crypto.SecretKey

data class WidgetPalette(
    val surface: Int,
    val onSurface: Int,
    val accent: Int,
    val onAccent: Int,
)

data class NoteCard(
    val id: String,
    val title: String,
    val meta: String,
    val pinned: Boolean,
    val locked: Boolean,
    val thumb: String?,
    val warm: Boolean,
    val surface: Int,
    val onSurface: Int,
    val accent: Int,
    val onAccent: Int,
    val darkPalette: WidgetPalette? = null,
    val lightPalette: WidgetPalette? = null,
) {
    fun paletteFor(isDarkSystem: Boolean): WidgetPalette {
        val chosen = if (isDarkSystem) darkPalette else lightPalette
        return chosen ?: WidgetPalette(surface, onSurface, accent, onAccent)
    }
}

data class ReminderItem(
    val id: String,
    val noteId: String,
    val title: String,
    val fireAtMs: Long,
    val timeLabel: String,
    val repeat: String,
)

data class CollectionCard(
    val id: String,
    val name: String,
    val count: Int,
    val thumb: String?,
    val warm: Boolean,
    val lightPalette: WidgetPalette,
    val darkPalette: WidgetPalette,
) {
    fun paletteFor(isDarkSystem: Boolean): WidgetPalette =
        if (isDarkSystem) darkPalette else lightPalette
}

data class TodayStats(
    val notesToday: Int = 0,
    val weekCounts: List<Int> = listOf(0, 0, 0, 0, 0, 0, 0),
)

data class WidgetSnapshot(
    val generatedAt: Long = 0L,
    val notes: List<NoteCard> = emptyList(),
    val reminders: List<ReminderItem> = emptyList(),
    val collections: List<CollectionCard> = emptyList(),
    val today: TodayStats = TodayStats(),
    val dockLightPalette: WidgetPalette = defaultLightPalette,
    val dockDarkPalette: WidgetPalette = defaultDarkPalette,
) {
    fun dockPaletteFor(isDarkSystem: Boolean): WidgetPalette =
        if (isDarkSystem) dockDarkPalette else dockLightPalette

    companion object {
        val defaultLightPalette = WidgetPalette(
            surface = 0xFFECE6F0.toInt(),
            onSurface = 0xFF1D1B20.toInt(),
            accent = 0xFF6750A4.toInt(),
            onAccent = 0xFFFFFFFF.toInt(),
        )
        val defaultDarkPalette = WidgetPalette(
            surface = 0xFF2B2930.toInt(),
            onSurface = 0xFFE6E0E9.toInt(),
            accent = 0xFFD0BCFF.toInt(),
            onAccent = 0xFF381E72.toInt(),
        )
    }
}

/**
 * Encrypted-at-rest store for the widget snapshot (`filesDir/widgets/snapshot.bin`).
 */
object WidgetSnapshotStore {
    private const val DIR = "widgets"
    private const val FILE_NAME = "snapshot.bin"

    fun snapshotFile(ctx: Context): File = File(File(ctx.filesDir, DIR), FILE_NAME)

    fun write(ctx: Context, jsonPayload: String, keyOverride: SecretKey? = null) {
        val file = snapshotFile(ctx)
        file.parentFile?.mkdirs()
        val encrypted = WidgetCrypto.encrypt(
            jsonPayload.toByteArray(StandardCharsets.UTF_8),
            keyOverride = keyOverride,
        )
        file.writeBytes(encrypted)
    }

    fun load(ctx: Context, keyOverride: SecretKey? = null): List<NoteCard> =
        loadFull(ctx, keyOverride).notes

    fun loadFull(ctx: Context, keyOverride: SecretKey? = null): WidgetSnapshot {
        val file = snapshotFile(ctx)
        if (!file.exists()) return WidgetSnapshot()
        return try {
            val plain = WidgetCrypto.decrypt(file.readBytes(), keyOverride = keyOverride)
            parseFull(String(plain, StandardCharsets.UTF_8))
        } catch (_: Throwable) {
            WidgetSnapshot()
        }
    }

    fun isSystemDark(ctx: Context): Boolean {
        val mask = ctx.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK
        return mask == Configuration.UI_MODE_NIGHT_YES
    }

    fun parse(jsonString: String): List<NoteCard> = parseFull(jsonString).notes

    fun parseFull(jsonString: String): WidgetSnapshot {
        return try {
            val root = JSONObject(jsonString)
            val notesArr = root.optJSONArray("notes")
            val notes = if (notesArr != null) {
                List(notesArr.length()) { i ->
                    val o = notesArr.getJSONObject(i)
                    val p = o.getJSONObject("palette")
                    NoteCard(
                        id = o.getString("id"),
                        title = o.getString("title"),
                        meta = o.getString("meta"),
                        pinned = o.optBoolean("pinned", false),
                        locked = o.optBoolean("locked", false),
                        thumb = o.optString("thumb").takeIf { it.isNotEmpty() && it != "null" },
                        warm = o.optBoolean("warm", false),
                        surface = p.getInt("surface"),
                        onSurface = p.getInt("onSurface"),
                        accent = p.getInt("accent"),
                        onAccent = p.getInt("onAccent"),
                        lightPalette = o.optJSONObject("lightPalette")?.let(::parsePalette),
                        darkPalette = o.optJSONObject("darkPalette")?.let(::parsePalette),
                    )
                }
            } else {
                emptyList()
            }

            val remArr = root.optJSONArray("reminders")
            val reminders = if (remArr != null) {
                List(remArr.length()) { i ->
                    val o = remArr.getJSONObject(i)
                    ReminderItem(
                        id = o.getString("id"),
                        noteId = o.getString("noteId"),
                        title = o.getString("title"),
                        fireAtMs = o.optLong("fireAtMs", 0L),
                        timeLabel = o.optString("timeLabel", ""),
                        repeat = o.optString("repeat", "none"),
                    )
                }
            } else {
                emptyList()
            }

            val colArr = root.optJSONArray("collections")
            val collections = if (colArr != null) {
                List(colArr.length()) { i ->
                    val o = colArr.getJSONObject(i)
                    val fallback = o.optJSONObject("palette")?.let(::parsePalette)
                        ?: WidgetSnapshot.defaultLightPalette
                    CollectionCard(
                        id = o.getString("id"),
                        name = o.getString("name"),
                        count = o.optInt("count", 0),
                        thumb = o.optString("thumb").takeIf { it.isNotEmpty() && it != "null" },
                        warm = o.optBoolean("warm", false),
                        lightPalette = o.optJSONObject("lightPalette")?.let(::parsePalette) ?: fallback,
                        darkPalette = o.optJSONObject("darkPalette")?.let(::parsePalette) ?: fallback,
                    )
                }
            } else {
                emptyList()
            }

            val todayObj = root.optJSONObject("today")
            val today = if (todayObj != null) {
                val weekArr = todayObj.optJSONArray("weekCounts")
                val counts = if (weekArr != null && weekArr.length() == 7) {
                    List(7) { idx -> weekArr.optInt(idx, 0) }
                } else {
                    listOf(0, 0, 0, 0, 0, 0, 0)
                }
                TodayStats(
                    notesToday = todayObj.optInt("notesToday", 0),
                    weekCounts = counts,
                )
            } else {
                TodayStats()
            }

            WidgetSnapshot(
                generatedAt = root.optLong("generatedAt", 0L),
                notes = notes,
                reminders = reminders,
                collections = collections,
                today = today,
                dockLightPalette = root.optJSONObject("dockPalette")?.let(::parsePalette)
                    ?: WidgetSnapshot.defaultLightPalette,
                dockDarkPalette = root.optJSONObject("dockDarkPalette")?.let(::parsePalette)
                    ?: WidgetSnapshot.defaultDarkPalette,
            )
        } catch (_: Throwable) {
            WidgetSnapshot()
        }
    }

    private fun parsePalette(o: JSONObject): WidgetPalette = WidgetPalette(
        surface = o.getInt("surface"),
        onSurface = o.getInt("onSurface"),
        accent = o.getInt("accent"),
        onAccent = o.getInt("onAccent"),
    )
}
