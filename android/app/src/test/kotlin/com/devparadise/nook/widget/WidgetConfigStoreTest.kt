package com.devparadise.nook.widget

import android.content.Context
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment

@RunWith(RobolectricTestRunner::class)
class WidgetConfigStoreTest {
    private val context: Context
        get() = RuntimeEnvironment.getApplication()

    private fun card(id: String, pinned: Boolean = false, locked: Boolean = false) = NoteCard(
        id = id,
        title = "Note $id",
        meta = "Just now",
        pinned = pinned,
        locked = locked,
        thumb = null,
        warm = false,
        surface = -1,
        onSurface = -16777216,
        accent = -16776961,
        onAccent = -1,
    )

    @Test
    fun `config persists per appWidgetId and clears on delete`() {
        val config = PosterWidgetConfig(
            source = WidgetSource.NOTE,
            noteId = "abc",
            style = WidgetStyle.INK,
            cyclingEnabled = false,
            rotationIndex = 3,
        )
        WidgetConfigStore.save(context, 42, config)

        val loaded = WidgetConfigStore.get(context, 42)
        assertEquals(WidgetSource.NOTE, loaded.source)
        assertEquals("abc", loaded.noteId)
        assertEquals(WidgetStyle.INK, loaded.style)
        assertEquals(false, loaded.cyclingEnabled)
        assertEquals(3, loaded.rotationIndex)

        WidgetConfigStore.clear(context, 42)
        val afterClear = WidgetConfigStore.get(context, 42)
        assertEquals(WidgetSource.PINNED, afterClear.source)
        assertNull(afterClear.noteId)
        assertEquals(WidgetStyle.EDITORIAL, afterClear.style)
    }

    @Test
    fun `advance cycles through unlocked pinned notes`() {
        val notes = listOf(
            card("p1", pinned = true),
            card("locked", pinned = true, locked = true),
            card("p2", pinned = true),
            card("u1", pinned = false),
        )
        WidgetConfigStore.save(
            context,
            7,
            PosterWidgetConfig(source = WidgetSource.PINNED, cyclingEnabled = true),
        )

        assertEquals("p1", WidgetConfigStore.resolve(context, 7, notes)?.id)
        WidgetConfigStore.advance(context, 7)
        assertEquals("p2", WidgetConfigStore.resolve(context, 7, notes)?.id)
        WidgetConfigStore.advance(context, 7)
        assertEquals("p1", WidgetConfigStore.resolve(context, 7, notes)?.id)
    }
}
