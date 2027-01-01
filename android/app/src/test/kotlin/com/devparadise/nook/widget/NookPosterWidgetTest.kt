package com.devparadise.nook.widget

import android.content.Context
import android.graphics.Color
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.glance.appwidget.testing.unit.runGlanceAppWidgetUnitTest
import androidx.glance.testing.unit.hasContentDescription
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment

@RunWith(RobolectricTestRunner::class)
class NookPosterWidgetTest {
    private val context: Context
        get() = RuntimeEnvironment.getApplication()

    private fun note(id: String, title: String, pinned: Boolean = true) = NoteCard(
        id = id,
        title = title,
        meta = "Just now",
        pinned = pinned,
        locked = false,
        thumb = null,
        warm = true,
        surface = Color.parseColor("#F3EDF7"),
        onSurface = Color.parseColor("#1D1B20"),
        accent = Color.parseColor("#6750A4"),
        onAccent = Color.WHITE,
    )

    @Test
    fun `poster widget declares responsive sizes from 2x2 to 4x4`() {
        val widget = NookPosterWidget()
        val sizes = (widget.sizeMode as androidx.glance.appwidget.SizeMode.Responsive).sizes
        assertTrue(sizes.contains(DpSize(180.dp, 110.dp)))
        assertTrue(sizes.contains(DpSize(250.dp, 250.dp)))
        assertTrue(sizes.contains(DpSize(340.dp, 250.dp)))
    }

    @Test
    fun `poster content renders note title as image contentDescription`() = runGlanceAppWidgetUnitTest {
        setAppWidgetSize(DpSize(250.dp, 250.dp))
        provideComposable {
            PosterContent(
                context = context,
                note = note("n1", "Studio Notes"),
                style = WidgetStyle.EDITORIAL,
                cyclingEnabled = true,
                isDarkSystem = false,
            )
        }
        onNode(hasContentDescription("Studio Notes")).assertExists()
    }

    @Test
    fun `cycling order wraps around pinned notes`() {
        val pool = listOf(
            note("a", "First", pinned = true),
            note("b", "Second", pinned = true),
            note("c", "Unpinned", pinned = false),
        )
        WidgetConfigStore.save(
            context,
            99,
            PosterWidgetConfig(source = WidgetSource.PINNED, cyclingEnabled = true, rotationIndex = 0),
        )
        assertEquals("a", WidgetConfigStore.resolve(context, 99, pool)?.id)
        WidgetConfigStore.advance(context, 99)
        assertEquals("b", WidgetConfigStore.resolve(context, 99, pool)?.id)
        WidgetConfigStore.advance(context, 99)
        assertEquals("a", WidgetConfigStore.resolve(context, 99, pool)?.id)
    }
}
