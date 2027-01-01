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
import androidx.core.content.ContextCompat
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
import androidx.glance.layout.Row
import androidx.glance.layout.fillMaxHeight
import androidx.glance.layout.fillMaxSize
import androidx.glance.state.GlanceStateDefinition
import androidx.glance.state.PreferencesGlanceStateDefinition
import com.devparadise.nook.MainActivity
import com.devparadise.nook.NookWidgetContract
import com.devparadise.nook.QuickCaptureActivity
import com.devparadise.nook.R

/**
 * 4×1 / 5×1 Capture Dock Glance widget: Note, Task, Sketch, Voice, Reminder
 * rendered as large seed-tinted circles on a solid `surfaceContainerHigh` dock.
 * Labels hide automatically on narrow widths (< 240dp).
 */
class NookCaptureDockWidget : GlanceAppWidget() {
    override val stateDefinition: GlanceStateDefinition<*> = PreferencesGlanceStateDefinition

    override val sizeMode = SizeMode.Responsive(
        setOf(
            DpSize(220.dp, 64.dp),
            DpSize(280.dp, 72.dp),
            DpSize(340.dp, 76.dp),
        ),
    )

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val snapshot = WidgetSnapshotStore.loadFull(context)
        val isDark = WidgetSnapshotStore.isSystemDark(context)
        val palette = snapshot.dockPaletteFor(isDark)

        provideContent {
            val prefs = currentState<Preferences>()
            val _ver = prefs[SNAPSHOT_VERSION_KEY] ?: 0L
            CaptureDockContent(context = context, palette = palette, stateKey = _ver)
        }
    }

    companion object {
        val SNAPSHOT_VERSION_KEY = longPreferencesKey("dock_snapshot_version")

        suspend fun refreshAll(context: Context) {
            val manager = GlanceAppWidgetManager(context)
            val ids = manager.getGlanceIds(NookCaptureDockWidget::class.java)
            val version = System.currentTimeMillis()
            val widget = NookCaptureDockWidget()
            for (glanceId in ids) {
                updateAppWidgetState(context, PreferencesGlanceStateDefinition, glanceId) { prefs ->
                    prefs.toMutablePreferences().apply { this[SNAPSHOT_VERSION_KEY] = version }
                }
                widget.update(context, glanceId)
            }
        }
    }
}

internal data class DockActionSpec(
    val type: String,
    val label: String,
    val iconRes: Int,
    val colorRes: Int,
    val opensEditor: Boolean,
)

internal object CaptureDockRenderer {
    private val actions = listOf(
        DockActionSpec(NookWidgetContract.CAPTURE_TYPE_TEXT, "Note", R.drawable.ic_widget_note, R.color.nook_widget_icon_text, false),
        DockActionSpec(NookWidgetContract.CAPTURE_TYPE_CHECKLIST, "Task", R.drawable.ic_widget_task, R.color.nook_widget_icon_task, false),
        DockActionSpec(NookWidgetContract.CAPTURE_TYPE_DOODLE, "Sketch", R.drawable.ic_widget_doodle, R.color.nook_widget_icon_doodle, true),
        DockActionSpec(NookWidgetContract.CAPTURE_TYPE_VOICE, "Voice", R.drawable.ic_widget_voice, R.color.nook_widget_icon_voice, true),
        DockActionSpec(NookWidgetContract.CAPTURE_TYPE_REMINDER, "Remind", R.drawable.ic_widget_reminder, R.color.nook_widget_icon_reminder, false),
    )

    fun specs(): List<DockActionSpec> = actions

    fun shouldShowLabels(widthDp: Float): Boolean = widthDp >= 240f

    fun render(
        ctx: Context,
        palette: WidgetPalette,
        widthDp: Float,
        heightDp: Float,
    ): Bitmap {
        val d = ctx.resources.displayMetrics.density
        val w = (widthDp * d).toInt().coerceIn(1, 1024)
        val h = (heightDp * d).toInt().coerceIn(1, 512)
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)

        c.drawRoundRect(
            RectF(0f, 0f, w.toFloat(), h.toFloat()),
            24f * d,
            24f * d,
            Paint(Paint.ANTI_ALIAS_FLAG).apply { color = palette.surface },
        )

        val showLabels = shouldShowLabels(widthDp)
        val slotW = w / actions.size.toFloat()
        val circleRadius = (if (showLabels) minOf(slotW * 0.34f, h * 0.28f) else minOf(slotW * 0.36f, h * 0.36f))
            .coerceAtLeast(10f * d)
        val circleCenterY = if (showLabels) h * 0.40f else h * 0.50f

        val labelPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            typeface = runCatching { ResourcesCompat.getFont(ctx, R.font.inter_semibold) }.getOrNull()
            textSize = 10f * d
            color = palette.onSurface
            textAlign = Paint.Align.CENTER
        }

        actions.forEachIndexed { index, spec ->
            val cx = slotW * (index + 0.5f)
            val tint = ContextCompat.getColor(ctx, spec.colorRes)
            val circleBg = (tint and 0x00FFFFFF) or (0x26 shl 24)

            c.drawCircle(
                cx,
                circleCenterY,
                circleRadius,
                Paint(Paint.ANTI_ALIAS_FLAG).apply { color = circleBg },
            )

            ContextCompat.getDrawable(ctx, spec.iconRes)?.mutate()?.let { drawable ->
                drawable.setTint(tint)
                val iconHalf = (circleRadius * 0.52f).toInt()
                drawable.setBounds(
                    (cx - iconHalf).toInt(),
                    (circleCenterY - iconHalf).toInt(),
                    (cx + iconHalf).toInt(),
                    (circleCenterY + iconHalf).toInt(),
                )
                drawable.draw(c)
            }

            if (showLabels) {
                c.drawText(spec.label, cx, h - 8f * d, labelPaint)
            }
        }

        return bmp
    }
}

@Composable
internal fun CaptureDockContent(
    context: Context,
    palette: WidgetPalette,
    stateKey: Long = 0L,
) {
    val size = LocalSize.current
    val bmp = CaptureDockRenderer.render(
        ctx = context,
        palette = palette,
        widthDp = size.width.value,
        heightDp = size.height.value,
    )

    Box(modifier = GlanceModifier.fillMaxSize()) {
        Image(
            provider = ImageProvider(bmp),
            contentDescription = "Quick capture dock",
            modifier = GlanceModifier.fillMaxSize(),
        )
        Row(modifier = GlanceModifier.fillMaxSize()) {
            for (spec in CaptureDockRenderer.specs()) {
                Box(
                    modifier = GlanceModifier
                        .defaultWeight()
                        .fillMaxHeight()
                        .clickable(captureAction(context, spec)),
                ) {}
            }
        }
    }
}

private fun captureAction(ctx: Context, spec: DockActionSpec) = actionStartActivity(
    if (spec.opensEditor) {
        Intent(ctx, MainActivity::class.java)
            .setAction("es.antonborri.home_widget.action.LAUNCH")
            .setData(Uri.parse(NookWidgetContract.captureUri(spec.type)))
    } else {
        Intent(ctx, QuickCaptureActivity::class.java)
            .setAction(Intent.ACTION_VIEW)
            .setData(Uri.parse(NookWidgetContract.captureUri(spec.type)))
    },
)

class NookCaptureDockWidgetReceiver : GlanceAppWidgetReceiver() {
    override val glanceAppWidget: GlanceAppWidget = NookCaptureDockWidget()
}
