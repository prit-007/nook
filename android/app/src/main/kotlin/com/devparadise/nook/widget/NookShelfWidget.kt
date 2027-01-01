package com.devparadise.nook.widget

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.net.Uri
import android.text.TextPaint
import android.text.TextUtils
import androidx.compose.runtime.Composable
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.core.content.res.ResourcesCompat
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.longPreferencesKey
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.Image
import androidx.glance.ImageProvider
import androidx.glance.LocalSize
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.GlanceAppWidgetManager
import androidx.glance.appwidget.GlanceAppWidgetReceiver
import androidx.glance.appwidget.SizeMode
import androidx.glance.appwidget.action.actionStartActivity
import androidx.glance.appwidget.provideContent
import androidx.glance.appwidget.state.updateAppWidgetState
import androidx.glance.currentState
import androidx.glance.layout.Box
import androidx.glance.layout.Column
import androidx.glance.layout.Row
import androidx.glance.layout.fillMaxHeight
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.fillMaxWidth
import androidx.glance.state.GlanceStateDefinition
import androidx.glance.state.PreferencesGlanceStateDefinition
import com.devparadise.nook.MainActivity
import com.devparadise.nook.R
import kotlin.math.sqrt

/**
 * 4×2 Shelf Glance widget: Spotify-style 2×2 mosaic of collection (notebook)
 * covers with doodle thumbnails or seed-colored blocks.
 */
class NookShelfWidget : GlanceAppWidget() {
    override val stateDefinition: GlanceStateDefinition<*> = PreferencesGlanceStateDefinition

    override val sizeMode = SizeMode.Responsive(
        setOf(
            DpSize(250.dp, 110.dp),
            DpSize(320.dp, 160.dp),
        ),
    )

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val snapshot = WidgetSnapshotStore.loadFull(context)
        val isDark = WidgetSnapshotStore.isSystemDark(context)
        val palette = snapshot.dockPaletteFor(isDark)

        provideContent {
            val prefs = currentState<Preferences>()
            val _ver = prefs[SNAPSHOT_VERSION_KEY] ?: 0L
            ShelfContent(
                context = context,
                collections = snapshot.collections,
                dockPalette = palette,
                isDarkSystem = isDark,
                stateKey = _ver,
            )
        }
    }

    companion object {
        val SNAPSHOT_VERSION_KEY = longPreferencesKey("shelf_snapshot_version")

        suspend fun refreshAll(context: Context) {
            val manager = GlanceAppWidgetManager(context)
            val ids = manager.getGlanceIds(NookShelfWidget::class.java)
            val version = System.currentTimeMillis()
            val widget = NookShelfWidget()
            for (glanceId in ids) {
                updateAppWidgetState(context, PreferencesGlanceStateDefinition, glanceId) { prefs ->
                    prefs.toMutablePreferences().apply { this[SNAPSHOT_VERSION_KEY] = version }
                }
                widget.update(context, glanceId)
            }
        }
    }
}

internal object ShelfRenderer {
    private const val MAX_BYTES = 900_000

    fun render(
        ctx: Context,
        collections: List<CollectionCard>,
        dockPalette: WidgetPalette,
        widthDp: Float,
        heightDp: Float,
        isDarkSystem: Boolean,
    ): Bitmap {
        val d = ctx.resources.displayMetrics.density
        var w = (widthDp * d).toInt().coerceIn(1, 1024)
        var h = (heightDp * d).toInt().coerceIn(1, 1024)
        val bytes = w.toLong() * h.toLong() * 4L
        if (bytes > MAX_BYTES) {
            val scale = sqrt(MAX_BYTES.toDouble() / bytes.toDouble())
            w = (w * scale).toInt().coerceAtLeast(1)
            h = (h * scale).toInt().coerceAtLeast(1)
        }
        val ed = minOf(w / widthDp.coerceAtLeast(1f), h / heightDp.coerceAtLeast(1f))

        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)

        c.drawRoundRect(
            RectF(0f, 0f, w.toFloat(), h.toFloat()),
            24f * ed,
            24f * ed,
            Paint(Paint.ANTI_ALIAS_FLAG).apply { color = dockPalette.surface },
        )

        val pad = 10f * ed
        val gap = 8f * ed
        val tileW = (w - pad * 2f - gap) / 2f
        val tileH = (h - pad * 2f - gap) / 2f
        val items = collections.take(4)

        if (items.isEmpty()) {
            val emptyPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
                typeface = runCatching { ResourcesCompat.getFont(ctx, R.font.inter_semibold) }.getOrNull()
                textSize = 13f * ed
                color = dockPalette.onSurface
                textAlign = Paint.Align.CENTER
            }
            c.drawText("Create notebooks to fill your Shelf", w / 2f, h / 2f, emptyPaint)
            return bmp
        }

        items.forEachIndexed { idx, col ->
            val row = idx / 2
            val colIdx = idx % 2
            val left = pad + colIdx * (tileW + gap)
            val top = pad + row * (tileH + gap)
            val rect = RectF(left, top, left + tileW, top + tileH)
            val cp = col.paletteFor(isDarkSystem)

            c.drawRoundRect(
                rect,
                16f * ed,
                16f * ed,
                Paint(Paint.ANTI_ALIAS_FLAG).apply { color = cp.surface },
            )

            col.thumb?.let { runCatching { BitmapFactory.decodeFile(it) }.getOrNull() }?.let { thumb ->
                val thumbBox = RectF(
                    rect.right - tileH * 0.72f,
                    rect.top + 6f * ed,
                    rect.right - 6f * ed,
                    rect.bottom - 6f * ed,
                )
                c.save()
                c.rotate(-5f, thumbBox.centerX(), thumbBox.centerY())
                c.drawBitmap(thumb, null, thumbBox, Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG))
                c.restore()
            }

            val namePaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
                typeface = runCatching {
                    ResourcesCompat.getFont(
                        ctx,
                        if (col.warm) R.font.playfair_display_bold else R.font.inter_bold,
                    )
                }.getOrNull()
                textSize = 13f * ed
                color = cp.onSurface
            }
            val clipped = TextUtils.ellipsize(col.name, namePaint, tileW - 18f * ed, TextUtils.TruncateAt.END).toString()
            c.drawText(clipped, rect.left + 10f * ed, rect.top + 20f * ed, namePaint)

            val countPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
                typeface = runCatching { ResourcesCompat.getFont(ctx, R.font.inter_semibold) }.getOrNull()
                textSize = 10f * ed
                color = cp.accent
            }
            c.drawText("${col.count} notes", rect.left + 10f * ed, rect.bottom - 10f * ed, countPaint)
        }

        return bmp
    }
}

@Composable
internal fun ShelfContent(
    context: Context,
    collections: List<CollectionCard>,
    dockPalette: WidgetPalette,
    isDarkSystem: Boolean,
    stateKey: Long = 0L,
) {
    val size = LocalSize.current
    val bmp = ShelfRenderer.render(
        ctx = context,
        collections = collections,
        dockPalette = dockPalette,
        widthDp = size.width.value,
        heightDp = size.height.value,
        isDarkSystem = isDarkSystem,
    )
    val items = collections.take(4)

    Box(modifier = GlanceModifier.fillMaxSize()) {
        Image(
            provider = ImageProvider(bmp),
            contentDescription = "Notebook shelf",
            modifier = GlanceModifier.fillMaxSize(),
        )
        if (items.isNotEmpty()) {
            Column(modifier = GlanceModifier.fillMaxSize()) {
                for (row in 0..1) {
                    Row(modifier = GlanceModifier.fillMaxWidth().defaultWeight()) {
                        for (col in 0..1) {
                            val idx = row * 2 + col
                            val item = items.getOrNull(idx)
                            Box(
                                modifier = GlanceModifier
                                    .defaultWeight()
                                    .fillMaxHeight()
                                    .clickable(
                                        actionStartActivity(
                                            Intent(context, MainActivity::class.java)
                                                .setAction(Intent.ACTION_VIEW)
                                                .setData(
                                                    Uri.parse(
                                                        if (item != null) "nook://notebook/${item.id}" else "nook://notebooks",
                                                    ),
                                                ),
                                        ),
                                    ),
                            ) {}
                        }
                    }
                }
            }
        }
    }
}

class NookShelfWidgetReceiver : GlanceAppWidgetReceiver() {
    override val glanceAppWidget: GlanceAppWidget = NookShelfWidget()
}
