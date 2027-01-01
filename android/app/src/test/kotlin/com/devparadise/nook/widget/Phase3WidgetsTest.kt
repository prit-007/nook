package com.devparadise.nook.widget

import android.content.Context
import android.graphics.Color
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.glance.appwidget.SizeMode
import androidx.glance.appwidget.testing.unit.runGlanceAppWidgetUnitTest
import androidx.glance.testing.unit.hasContentDescription
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.GraphicsMode
import kotlin.time.Duration.Companion.seconds

@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
class Phase3WidgetsTest {
    private val context: Context
        get() = RuntimeEnvironment.getApplication()

    private val palette = WidgetPalette(
        surface = Color.parseColor("#ECE6F0"),
        onSurface = Color.parseColor("#1D1B20"),
        accent = Color.parseColor("#6750A4"),
        onAccent = Color.WHITE,
    )

    @Test
    fun `capture dock hides labels below 240dp and renders Glance content`() = runGlanceAppWidgetUnitTest {
        assertFalse(CaptureDockRenderer.shouldShowLabels(220f))
        assertTrue(CaptureDockRenderer.shouldShowLabels(280f))

        setAppWidgetSize(DpSize(280.dp, 72.dp))
        provideComposable {
            CaptureDockContent(context = context, palette = palette)
        }
        onNode(hasContentDescription("Quick capture dock")).assertExists()
    }

    @Test
    fun `reminders countdown ring shrinks as due time approaches`() = runGlanceAppWidgetUnitTest {
        val now = 1_000_000_000L
        val far = RemindersRenderer.ringFraction(now + 20 * 3600_000L, now)
        val soon = RemindersRenderer.ringFraction(now + 1 * 3600_000L, now)
        assertTrue(far > soon)

        setAppWidgetSize(DpSize(250.dp, 180.dp))
        provideComposable {
            RemindersContent(
                context = context,
                reminders = listOf(
                    ReminderItem("r1", "n1", "Call Dentist", now + 3600_000L, "Today 16:00", "none"),
                ),
                palette = palette,
            )
        }
        onNode(hasContentDescription("Upcoming reminders")).assertExists()
    }

    @Test
    fun `shelf renders 2x2 collection mosaic in Glance`() = runGlanceAppWidgetUnitTest {
        val cols = listOf(
            CollectionCard("c1", "Work", 5, null, true, palette, palette),
            CollectionCard("c2", "Journal", 3, null, false, palette, palette),
        )
        setAppWidgetSize(DpSize(320.dp, 160.dp))
        provideComposable {
            ShelfContent(
                context = context,
                collections = cols,
                dockPalette = palette,
                isDarkSystem = false,
            )
        }
        onNode(hasContentDescription("Notebook shelf")).assertExists()
    }

    @Test
    fun `today widget picks greeting by hour and renders 7-day strip`() {
        assertEquals("Good morning", TodayRenderer.greetingForHour(9))
        assertEquals("Good afternoon", TodayRenderer.greetingForHour(14))
        assertEquals("Good evening", TodayRenderer.greetingForHour(20))

        val sizes = NookTodayWidget().sizeMode.sizes
        assertTrue(sizes.contains(DpSize(180.dp, 110.dp)))
        assertTrue(sizes.contains(DpSize(300.dp, 110.dp)))

        runGlanceAppWidgetUnitTest(timeout = 30.seconds) {
            setAppWidgetSize(DpSize(300.dp, 110.dp))
            provideComposable {
                TodayContent(
                    context = context,
                    today = TodayStats(notesToday = 4, weekCounts = listOf(1, 0, 2, 3, 1, 2, 4)),
                    palette = palette,
                )
            }
            onNode(hasContentDescription("Today summary")).assertExists()
        }
    }
}
