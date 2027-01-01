package com.devparadise.nook.widget

import android.content.Context
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import java.io.File
import javax.crypto.KeyGenerator

@RunWith(RobolectricTestRunner::class)
class WidgetSnapshotStoreTest {
    private val context: Context
        get() = RuntimeEnvironment.getApplication()

    private fun testKey() = KeyGenerator.getInstance("AES").apply { init(256) }.generateKey()

    @Test
    fun `encrypt and decrypt round-trip preserves snapshot and never writes plaintext`() {
        val key = testKey()
        val json = """
            {
              "version": 1,
              "generatedAt": 1767276000000,
              "notes": [
                {
                  "id": "n-1",
                  "title": "Top Secret Project",
                  "meta": "Just now",
                  "pinned": true,
                  "locked": false,
                  "thumb": "/tmp/doodle.png",
                  "warm": true,
                  "palette": {
                    "surface": -1118482,
                    "onSurface": -14606047,
                    "accent": -4240833,
                    "onAccent": -1
                  },
                  "darkPalette": {
                    "surface": -14803425,
                    "onSurface": -1644826,
                    "accent": -18688,
                    "onAccent": -10092544
                  }
                }
              ]
            }
        """.trimIndent()

        WidgetSnapshotStore.write(context, json, keyOverride = key)

        val rawOnDisk = WidgetSnapshotStore.snapshotFile(context).readBytes()
        assertFalse(
            "Plaintext title must never appear on disk",
            String(rawOnDisk, Charsets.UTF_8).contains("Top Secret Project"),
        )

        val loaded = WidgetSnapshotStore.load(context, keyOverride = key)
        assertEquals(1, loaded.size)
        val card = loaded.single()
        assertEquals("n-1", card.id)
        assertEquals("Top Secret Project", card.title)
        assertEquals("Just now", card.meta)
        assertTrue(card.pinned)
        assertFalse(card.locked)
        assertEquals("/tmp/doodle.png", card.thumb)
        assertTrue(card.warm)
        assertEquals(-14803425, card.paletteFor(isDarkSystem = true).surface)
        assertEquals(-1118482, card.paletteFor(isDarkSystem = false).surface)
    }

    @Test
    fun `missing or malformed snapshot file returns empty list safely`() {
        val key = testKey()
        val file: File = WidgetSnapshotStore.snapshotFile(context)
        if (file.exists()) file.delete()

        assertTrue(WidgetSnapshotStore.load(context, keyOverride = key).isEmpty())

        file.parentFile?.mkdirs()
        file.writeBytes(byteArrayOf(99, 1, 2, 3, 4))
        assertTrue(WidgetSnapshotStore.load(context, keyOverride = key).isEmpty())
    }

    @Test
    fun `parse handles null thumb cleanly`() {
        val json = """
            {
              "version": 1,
              "notes": [
                {
                  "id": "locked-1",
                  "title": "Locked note",
                  "meta": "Locked",
                  "pinned": false,
                  "locked": true,
                  "thumb": null,
                  "warm": false,
                  "palette": {"surface": -1, "onSurface": -16777216, "accent": -16776961, "onAccent": -1}
                }
              ]
            }
        """.trimIndent()
        val parsed = WidgetSnapshotStore.parse(json)
        assertEquals(1, parsed.size)
        assertTrue(parsed.single().locked)
        assertNull(parsed.single().thumb)
    }
}
