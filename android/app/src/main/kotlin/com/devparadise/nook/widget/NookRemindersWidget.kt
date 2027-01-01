package com.devparadise.nook.widget

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.net.Uri
import android.os.Build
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
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.fillMaxWidth
import androidx.glance.layout.height
import androidx.glance.state.GlanceStateDefinition
import androidx.glance.state.PreferencesGlanceStateDefinition
import com.devparadise.nook.MainActivity
import com.devparadise.nook.NookWidgetContract
import com.devparadise.nook.QuickCaptureActivity
import com.devparadise.nook.R
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.math.sqrt

/**
 * Upcoming Reminders Glance widget (2×2 to 4×3) with a Playfair serif day
 * header and Canvas countdown rings that shrink as due time approaches.
 */
class NookRemindersWidget : GlanceAppWidget() {
    override val stateDefinition: GlanceStateDefinition<*> = PreferencesGlanceStateDefinition

    override val sizeMode = SizeMode.Responsive(
        setOf(
            DpSize(180.dp, 110.dp),
            DpSize(250.dp, 180.dp),
            DpSize(340.dp, 220.dp),
        ),
    )

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val snapshot = WidgetSnapshotStore.loadFull(context)
        val isDark = WidgetSnapshotStore.isSystemDark(context)
        val palette = snapshot.dockPaletteFor(isDark)

        provideContent {
            val prefs = currentState<Preferences>()
            val _ver = prefs[SNAPSHOT_VERSION_KEY] ?: 0L
            RemindersContent(
                context = context,
                reminders = snapshot.reminders,
                palette = palette,
                stateKey = _ver,
            )
        }
    }

    companion object {
        val SNAPSHOT_VERSION_KEY = longPreferencesKey("reminders_snapshot_version")
        private const val REFRESH_ACTION = "com.devparadise.nook.widget.REFRESH_REMINDERS"

        suspend fun refreshAll(context: Context) {
            val snapshot = WidgetSnapshotStore.loadFull(context)
            scheduleNextRefresh(context, snapshot.reminders)

            val manager = GlanceAppWidgetManager(context)
            val ids = manager.getGlanceIds(NookRemindersWidget::class.java)
            val version = System.currentTimeMillis()
            val widget = NookRemindersWidget()
            for (glanceId in ids) {
                updateAppWidgetState(context, PreferencesGlanceStateDefinition, glanceId) { prefs ->
                    prefs.toMutablePreferences().apply { this[SNAPSHOT_VERSION_KEY] = version }
                }
                widget.update(context, glanceId)
            }
        }

        fun scheduleNextRefresh(
            context: Context,
            reminders: List<ReminderItem>,
            nowMs: Long = System.currentTimeMillis(),
        ) {
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
                ?: return
            val next = reminders.filter { it.fireAtMs > nowMs }.minByOrNull { it.fireAtMs }
                ?: return
            val fifteenMin = 15 * 60_000L
            val triggerAt = minOf(next.fireAtMs, nowMs + fifteenMin)

            val intent = Intent(context, NookRemindersAlarmReceiver::class.java)
                .setAction(REFRESH_ACTION)
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0
            val pending = PendingIntent.getBroadcast(context, 4102, intent, flags)

            runCatching {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                    alarmManager.canScheduleExactAlarms()
                ) {
                    alarmManager.setExactAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        triggerAt,
                        pending,
                    )
                } else {
                    alarmManager.setAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        triggerAt,
                        pending,
                    )
                }
            }
        }
    }
}

internal object RemindersRenderer {
    private const val MAX_BYTES = 900_000
    private const val WINDOW_MS = 24L * 60L * 60L * 1000L

    fun ringFraction(fireAtMs: Long, nowMs: Long): Float {
        val remaining = fireAtMs - nowMs
        if (remaining <= 0L) return 0.05f
        return (remaining.toFloat() / WINDOW_MS.toFloat()).coerceIn(0.08f, 1.0f)
    }

    fun render(
        ctx: Context,
        reminders: List<ReminderItem>,
        palette: WidgetPalette,
        widthDp: Float,
        heightDp: Float,
        nowMs: Long = System.currentTimeMillis(),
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
        val dayText = SimpleDateFormat("EEE, MMM d", Locale.getDefault()).format(Date(nowMs))
        val headerPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            typeface = runCatching { ResourcesCompat.getFont(ctx, R.font.playfair_display_bold) }.getOrNull()
            textSize = 20f * ed
            color = palette.onSurface
        }
        c.drawText(dayText, pad, pad + 18f * ed, headerPaint)

        val maxRows = if (heightDp >= 180f) 4 else 2
        val visible = reminders.take(maxRows)

        if (visible.isEmpty()) {
            val emptyPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
                typeface = runCatching { ResourcesCompat.getFont(ctx, R.font.inter_semibold) }.getOrNull()
                textSize = 13f * ed
                color = palette.accent
            }
            c.drawText("No upcoming reminders — tap to add", pad, h * 0.58f, emptyPaint)
            return bmp
        }

        val listTop = pad + 32f * ed
        val rowHeight = ((h - listTop - pad) / visible.size).coerceAtLeast(28f * ed)
        val ringRadius = (minOf(rowHeight * 0.34f, 12f * ed))
        val trackColor = (palette.accent and 0x00FFFFFF) or (0x33 shl 24)
        val trackPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 3f * ed
            color = trackColor
        }
        val arcPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeCap = Paint.Cap.ROUND
            strokeWidth = 3f * ed
            color = palette.accent
        }
        val titlePaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            typeface = runCatching { ResourcesCompat.getFont(ctx, R.font.inter_bold) }.getOrNull()
            textSize = 13f * ed
            color = palette.onSurface
        }
        val timePaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            typeface = runCatching { ResourcesCompat.getFont(ctx, R.font.inter_semibold) }.getOrNull()
            textSize = 11f * ed
            color = palette.accent
        }

        visible.forEachIndexed { idx, item ->
            val cy = listTop + rowHeight * (idx + 0.5f)
            val cx = pad + ringRadius
            val ringRect = RectF(cx - ringRadius, cy - ringRadius, cx + ringRadius, cy + ringRadius)
            c.drawOval(ringRect, trackPaint)
            val sweep = 360f * ringFraction(item.fireAtMs, nowMs)
            c.drawArc(ringRect, -90f, sweep, false, arcPaint)

            val textX = cx + ringRadius + 10f * ed
            val avail = (w - textX - pad).coerceAtLeast(20f)
            val clippedTitle = TextUtils.ellipsize(item.title, titlePaint, avail, TextUtils.TruncateAt.END).toString()
            c.drawText(clippedTitle, textX, cy - 1f * ed, titlePaint)
            c.drawText(item.timeLabel, textX, cy + 12f * ed, timePaint)
        }

        return bmp
    }
}

@Composable
internal fun RemindersContent(
    context: Context,
    reminders: List<ReminderItem>,
    palette: WidgetPalette,
    stateKey: Long = 0L,
) {
    val size = LocalSize.current
    val bmp = RemindersRenderer.render(
        ctx = context,
        reminders = reminders,
        palette = palette,
        widthDp = size.width.value,
        heightDp = size.height.value,
    )
    val maxRows = if (size.height.value >= 180f) 4 else 2
    val visible = reminders.take(maxRows)

    Box(
        modifier = GlanceModifier
            .fillMaxSize()
            .clickable(
                actionStartActivity(
                    Intent(context, QuickCaptureActivity::class.java)
                        .setAction(Intent.ACTION_VIEW)
                        .setData(Uri.parse(NookWidgetContract.captureUri(NookWidgetContract.CAPTURE_TYPE_REMINDER))),
                ),
            ),
    ) {
        Image(
            provider = ImageProvider(bmp),
            contentDescription = "Upcoming reminders",
            modifier = GlanceModifier.fillMaxSize(),
        )
        if (visible.isNotEmpty()) {
            Column(modifier = GlanceModifier.fillMaxSize()) {
                Spacer(GlanceModifier.height(44.dp))
                for (item in visible) {
                    Box(
                        modifier = GlanceModifier
                            .fillMaxWidth()
                            .defaultWeight()
                            .clickable(
                                actionStartActivity(
                                    Intent(context, MainActivity::class.java)
                                        .setAction(Intent.ACTION_VIEW)
                                        .setData(Uri.parse(NookWidgetContract.noteUri(item.noteId))),
                                ),
                            ),
                    ) {}
                }
            }
        }
    }
}

class NookRemindersAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val pending = goAsync()
        CoroutineScope(Dispatchers.IO).launch {
            runCatching { NookRemindersWidget.refreshAll(context.applicationContext) }
            pending.finish()
        }
    }
}

class NookRemindersWidgetReceiver : GlanceAppWidgetReceiver() {
    override val glanceAppWidget: GlanceAppWidget = NookRemindersWidget()
}
