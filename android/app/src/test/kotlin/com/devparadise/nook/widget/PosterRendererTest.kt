package com.devparadise.nook.widget

import android.content.Context
import android.graphics.Color
import com.devparadise.nook.R
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.GraphicsMode

@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
class PosterRendererTest {
    private val context: Context
        get() = RuntimeEnvironment.getApplication()

    private fun sampleNote(warm: Boolean) = NoteCard(
        id = "n-1",
        title = "Morning Ideas",
        meta = "Just now",
        pinned = true,
        locked = false,
        thumb = null,
        warm = warm,
        surface = Color.parseColor("#F3EDF7"),
        onSurface = Color.parseColor("#1D1B20"),
        accent = Color.parseColor("#6750A4"),
        onAccent = Color.WHITE,
    )

    @Test
    fun `warm notes select Playfair Display and cool notes select Inter`() {
        assertEquals(R.font.playfair_display_bold, PosterRenderer.typefaceResFor(sampleNote(warm = true)))
        assertEquals(R.font.inter_bold, PosterRenderer.typefaceResFor(sampleNote(warm = false)))
    }

    @Test
    fun `render produces valid bitmap within Binder 1MB limit at all responsive sizes`() {
        val sizes = listOf(180f to 110f, 250f to 250f, 340f to 250f, 600f to 600f)
        for ((w, h) in sizes) {
            val bmp = PosterRenderer.render(
                context,
                sampleNote(warm = true),
                widthDp = w,
                heightDp = h,
                style = WidgetStyle.EDITORIAL,
            )
            assertTrue(bmp.width in 1..1024)
            assertTrue(bmp.height in 1..1024)
            assertTrue(
                "Bitmap byte size (${bmp.byteCount}) must stay under 1MB Binder limit",
                bmp.byteCount <= 950_000,
            )
        }
    }

    @Test
    fun `ink style renders true black background`() {
        val bmp = PosterRenderer.render(
            context,
            sampleNote(warm = false),
            widthDp = 180f,
            heightDp = 110f,
            style = WidgetStyle.INK,
            showNextChip = false,
        )
        assertEquals(Color.BLACK, bmp.getPixel(bmp.width / 2, bmp.height - (bmp.height / 4)))
    }
}
