package com.devparadise.nook.widget

import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.compose.runtime.Composable
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.intPreferencesKey
import androidx.datastore.preferences.core.longPreferencesKey
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.Image
import androidx.glance.ImageProvider
import androidx.glance.LocalSize
import androidx.glance.action.ActionParameters
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.GlanceAppWidgetManager
import androidx.glance.appwidget.GlanceAppWidgetReceiver
import androidx.glance.appwidget.SizeMode
import androidx.glance.appwidget.action.ActionCallback
import androidx.glance.appwidget.action.actionRunCallback
import androidx.glance.appwidget.action.actionStartActivity
import androidx.glance.appwidget.provideContent
import androidx.glance.appwidget.state.updateAppWidgetState
import androidx.glance.currentState
import androidx.glance.layout.Alignment
import androidx.glance.layout.Box
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.padding
import androidx.glance.layout.size
import androidx.glance.state.GlanceStateDefinition
import androidx.glance.state.PreferencesGlanceStateDefinition
import com.devparadise.nook.MainActivity

/**
 * Redesigned Nook Poster home-screen widget (Jetpack Glance + Canvas).
 */
class NookPosterWidget : GlanceAppWidget() {
    override val stateDefinition: GlanceStateDefinition<*> = PreferencesGlanceStateDefinition

    override val sizeMode = SizeMode.Responsive(
        setOf(
            DpSize(180.dp, 110.dp),
            DpSize(250.dp, 250.dp),
            DpSize(340.dp, 250.dp),
        ),
    )

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val appWidgetId = GlanceAppWidgetManager(context).getAppWidgetId(id)
        val notes = WidgetSnapshotStore.load(context)
        val config = WidgetConfigStore.get(context, appWidgetId)
        val note = WidgetConfigStore.resolve(context, appWidgetId, notes)
        val isDark = WidgetSnapshotStore.isSystemDark(context)

        provideContent {
            // Read Glance state so updateAppWidgetState always triggers recomposition.
            val prefs = currentState<Preferences>()
            val _snapshotVer = prefs[SNAPSHOT_VERSION_KEY] ?: 0L
            val _rotation = prefs[ROTATION_KEY] ?: config.rotationIndex

            PosterContent(
                context = context,
                note = note,
                style = config.style,
                cyclingEnabled = config.cyclingEnabled && notes.count { !it.locked } > 1,
                isDarkSystem = isDark,
                stateKey = _snapshotVer + _rotation,
            )
        }
    }

    companion object {
        val SNAPSHOT_VERSION_KEY = longPreferencesKey("snapshot_version")
        val ROTATION_KEY = intPreferencesKey("rotation_index")

        suspend fun refreshAll(context: Context) {
            val manager = GlanceAppWidgetManager(context)
            val ids = manager.getGlanceIds(NookPosterWidget::class.java)
            val version = System.currentTimeMillis()
            val widget = NookPosterWidget()
            for (glanceId in ids) {
                updateAppWidgetState(context, PreferencesGlanceStateDefinition, glanceId) { prefs ->
                    prefs.toMutablePreferences().apply {
                        this[SNAPSHOT_VERSION_KEY] = version
                    }
                }
                widget.update(context, glanceId)
            }
        }
    }
}

@Composable
internal fun PosterContent(
    context: Context,
    note: NoteCard?,
    style: WidgetStyle,
    cyclingEnabled: Boolean,
    isDarkSystem: Boolean,
    stateKey: Long = 0L,
) {
    val size = LocalSize.current
    val effectiveNote = note ?: NoteCard(
        id = "",
        title = "Tap to pick a note",
        meta = "Nook",
        pinned = false,
        locked = false,
        thumb = null,
        warm = true,
        surface = if (isDarkSystem) 0xFF211F26.toInt() else 0xFFF3EDF7.toInt(),
        onSurface = if (isDarkSystem) 0xFFE6E0E9.toInt() else 0xFF1D1B20.toInt(),
        accent = 0xFF6750A4.toInt(),
        onAccent = 0xFFFFFFFF.toInt(),
    )
    val bitmap = PosterRenderer.render(
        ctx = context,
        note = effectiveNote,
        widthDp = size.width.value,
        heightDp = size.height.value,
        style = style,
        isDarkSystem = isDarkSystem,
        showNextChip = cyclingEnabled && note != null,
    )

    Box(
        modifier = GlanceModifier
            .fillMaxSize()
            .clickable(openPosterTarget(context, note?.id?.takeIf { it.isNotEmpty() })),
    ) {
        Image(
            provider = ImageProvider(bitmap),
            contentDescription = effectiveNote.title,
            modifier = GlanceModifier.fillMaxSize(),
        )
        if (cyclingEnabled && note != null) {
            Box(
                modifier = GlanceModifier.fillMaxSize(),
                contentAlignment = Alignment.BottomEnd,
            ) {
                Box(
                    modifier = GlanceModifier
                        .size(width = 64.dp, height = 40.dp)
                        .padding(6.dp)
                        .clickable(actionRunCallback<CycleNoteAction>()),
                ) {}
            }
        }
    }
}

private fun openPosterTarget(ctx: Context, noteId: String?) = actionStartActivity(
    Intent(ctx, MainActivity::class.java)
        .setAction(Intent.ACTION_VIEW)
        .setData(
            Uri.parse(
                if (noteId != null) "nook://note/$noteId" else "nook://capture?type=text",
            ),
        ),
)

class CycleNoteAction : ActionCallback {
    override suspend fun onAction(
        context: Context,
        glanceId: GlanceId,
        parameters: ActionParameters,
    ) {
        val appWidgetId = GlanceAppWidgetManager(context).getAppWidgetId(glanceId)
        WidgetConfigStore.advance(context, appWidgetId)
        val updated = WidgetConfigStore.get(context, appWidgetId)
        updateAppWidgetState(context, PreferencesGlanceStateDefinition, glanceId) { prefs ->
            prefs.toMutablePreferences().apply {
                this[NookPosterWidget.ROTATION_KEY] = updated.rotationIndex
            }
        }
        NookPosterWidget().update(context, glanceId)
    }
}

class NookPosterWidgetReceiver : GlanceAppWidgetReceiver() {
    override val glanceAppWidget: GlanceAppWidget = NookPosterWidget()

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        super.onDeleted(context, appWidgetIds)
        for (appWidgetId in appWidgetIds) {
            WidgetConfigStore.clear(context, appWidgetId)
        }
    }
}
