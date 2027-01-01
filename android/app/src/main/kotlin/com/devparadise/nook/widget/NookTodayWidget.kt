package com.devparadise.nook.widget

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.net.Uri
import android.text.TextPaint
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
import androidx.glance.layout.fillMaxSize
import androidx.glance.state.GlanceStateDefinition
import androidx.glance.state.PreferencesGlanceStateDefinition
import com.devparadise.nook.MainActivity
import com.devparadise.nook.R
import java.util.Calendar
import kotlin.math.sqrt

/**
 * 2×2 / 4×2 Today Glance widget: time-of-day greeting, notes written today,
 * and a 7-day accent bar strip.
 */
class NookTodayWidget : GlanceAppWidget() {
    override val stateDefinition: GlanceStateDefinition<*> = PreferencesGlanceStateDefinition

    override val sizeMode = SizeMode.Responsive(
        setOf(
            DpSize(180.dp, 110.dp),
            DpSize(300.dp, 110.dp),
        ),
    )

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val snapshot = WidgetSnapshotStore.loadFull(context)
        val isDark = WidgetSnapshotStore.isSystemDark(context)
        val palette = snapshot.dockPaletteFor(isDark)

        provideContent {
            val prefs = currentState<Preferences>()
            val _ver = prefs[SNAPSHOT_VERSION_KEY] ?: 0L
            TodayContent(
                context = context,
                today = snapshot.today,
                palette = palette,
                stateKey = _ver,
            )
        }
    }

    companion object {
        val SNAPSHOT_VERSION_KEY = longPreferencesKey("today_snapshot_version")

        suspend fun refreshAll(context: Context) {
            val manager = GlanceAppWidgetManager(context)
            val ids = manager.getGlanceIds(NookTodayWidget::class.java)
            val version = System.currentTimeMillis()
            val widget = NookTodayWidget()
            for (glanceId in ids) {
                updateAppWidgetState(context, PreferencesGlanceStateDefinition, glanceId) { prefs ->
                    prefs.toMutablePreferences().apply { this[SNAPSHOT_VERSION_KEY] = version }
                }
                widget.update(context, glanceId)
            }
        }
    }
}

internal object TodayRenderer {
    private const val MAX_BYTES = 900_000

    fun greetingForHour(hour: Int): String = when (hour) {
        in 5..11 -> "Good morning"
        in 12..16 -> "Good afternoon"
        else -> "Good evening"
    }

    fun render(
        ctx: Context,
        today: TodayStats,
        palette: WidgetPalette,
        widthDp: Float,
        heightDp: Float,
        hourOfDay: Int = Calendar.getInstance().get(Calendar.HOUR_OF_DAY),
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
            Paint(Paint.ANTI_ALIAS_FLAG).apply { color = palette.surface },
        )

        val pad = 16f * ed
        val greeting = greetingForHour(hourOfDay)
        val greetPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            typeface = runCatching { ResourcesCompat.getFont(ctx, R.font.playfair_display_bold) }.getOrNull()
            textSize = (if (widthDp >= 260f) 22f else 18f) * ed
            color = palette.onSurface
        }
        c.drawText(greeting, pad, pad + 18f * ed, greetPaint)

        val countLabel = if (today.notesToday == 1) "1 note today" else "${today.notesToday} notes today"
        val subPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            typeface = runCatching { ResourcesCompat.getFont(ctx, R.font.inter_semibold) }.getOrNull()
            textSize = 12f * ed
            color = palette.accent
        }
        c.drawText(countLabel, pad, pad + 36f * ed, subPaint)

        // 7-day accent bar strip at bottom
        val counts = if (today.weekCounts.size == 7) today.weekCounts else listOf(0, 0, 0, 0, 0, 0, 0)
        val maxVal = (counts.maxOrNull() ?: 1).coerceAtLeast(1)
        val stripTop = pad + 48f * ed
        val stripBottom = h - pad
        val maxBarH = (stripBottom - stripTop).coerceAtLeast(12f * ed)
        val gap = 6f * ed
        val barW = ((w - pad * 2f - gap * 6f) / 7f).coerceAtLeast(4f * ed)
        val mutedAccent = (palette.accent and 0x00FFFFFF) or (0x4D shl 24)

        counts.forEachIndexed { idx, count ->
            val ratio = (count.toFloat() / maxVal.toFloat()).coerceIn(0.15f, 1.0f)
            val barH = maxBarH * ratio
            val left = pad + idx * (barW + gap)
            val rect = RectF(left, stripBottom - barH, left + barW, stripBottom)
            c.drawRoundRect(
                rect,
                barW / 2f,
                barW / 2f,
                Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    color = if (idx == 6) palette.accent else mutedAccent
                },
            )
        }

        return bmp
    }
}

@Composable
internal fun TodayContent(
    context: Context,
    today: TodayStats,
    palette: WidgetPalette,
    stateKey: Long = 0L,
) {
    val size = LocalSize.current
    val bmp = TodayRenderer.render(
        ctx = context,
        today = today,
        palette = palette,
        widthDp = size.width.value,
        heightDp = size.height.value,
    )

    Box(
        modifier = GlanceModifier
            .fillMaxSize()
            .clickable(
                actionStartActivity(
                    Intent(context, MainActivity::class.java)
                        .setAction(Intent.ACTION_VIEW)
                        .setData(Uri.parse("nook://home")),
                ),
            ),
    ) {
        Image(
            provider = ImageProvider(bmp),
            contentDescription = "Today summary",
            modifier = GlanceModifier.fillMaxSize(),
        )
    }
}

class NookTodayWidgetReceiver : GlanceAppWidgetReceiver() {
    override val glanceAppWidget: GlanceAppWidget = NookTodayWidget()
}
