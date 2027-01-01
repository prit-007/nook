package com.devparadise.nook.widget

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.Button
import androidx.compose.material3.FilterChip
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedCard
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.glance.appwidget.GlanceAppWidgetManager
import androidx.glance.appwidget.state.updateAppWidgetState
import androidx.glance.state.PreferencesGlanceStateDefinition
import kotlinx.coroutines.launch

/**
 * Native Jetpack Compose configuration activity for [NookPosterWidget].
 * Reads directly from [WidgetSnapshotStore] so it opens instantaneously
 * without starting the Flutter engine.
 */
class NookPosterConfigActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setResult(Activity.RESULT_CANCELED)

        val appWidgetId = intent?.extras?.getInt(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        ) ?: AppWidgetManager.INVALID_APPWIDGET_ID

        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            finish()
            return
        }

        val notes = WidgetSnapshotStore.load(this)
        val initialConfig = WidgetConfigStore.get(this, appWidgetId)
        val isDark = WidgetSnapshotStore.isSystemDark(this)

        setContent {
            MaterialTheme(
                colorScheme = if (isDark) darkColorScheme() else lightColorScheme(),
            ) {
                PosterConfigScreen(
                    notes = notes,
                    initialConfig = initialConfig,
                    onSave = { config ->
                        WidgetConfigStore.save(this, appWidgetId, config)
                        val resultIntent = Intent().putExtra(
                            AppWidgetManager.EXTRA_APPWIDGET_ID,
                            appWidgetId,
                        )
                        setResult(Activity.RESULT_OK, resultIntent)
                    },
                    appWidgetId = appWidgetId,
                    onDone = { finish() },
                )
            }
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun PosterConfigScreen(
    notes: List<NoteCard>,
    initialConfig: PosterWidgetConfig,
    appWidgetId: Int,
    onSave: (PosterWidgetConfig) -> Unit,
    onDone: () -> Unit,
) {
    val context = androidx.compose.ui.platform.LocalContext.current
    val scope = rememberCoroutineScope()

    var source by remember { mutableStateOf(initialConfig.source) }
    var selectedNoteId by remember { mutableStateOf(initialConfig.noteId) }
    var style by remember { mutableStateOf(initialConfig.style) }
    var cycling by remember { mutableStateOf(initialConfig.cyclingEnabled) }

    Scaffold(
        bottomBar = {
            Button(
                onClick = {
                    val config = PosterWidgetConfig(
                        source = source,
                        noteId = selectedNoteId,
                        style = style,
                        cyclingEnabled = cycling,
                        rotationIndex = initialConfig.rotationIndex,
                    )
                    onSave(config)
                    scope.launch {
                        runCatching {
                            val manager = GlanceAppWidgetManager(context)
                            val glanceId = manager.getGlanceIdBy(appWidgetId)
                            updateAppWidgetState(
                                context,
                                PreferencesGlanceStateDefinition,
                                glanceId,
                            ) { prefs ->
                                prefs.toMutablePreferences().apply {
                                    this[NookPosterWidget.SNAPSHOT_VERSION_KEY] =
                                        System.currentTimeMillis()
                                }
                            }
                            NookPosterWidget().update(context, glanceId)
                        }
                        onDone()
                    }
                },
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(16.dp),
            ) {
                Text("Save Widget")
            }
        },
    ) { padding ->
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(padding)
                .padding(horizontal = 16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            item {
                Spacer(Modifier.height(8.dp))
                Text("Poster Widget", style = MaterialTheme.typography.headlineSmall)
                Text(
                    "Choose what this widget shows and its visual style.",
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }

            item {
                Text("Source", style = MaterialTheme.typography.titleSmall)
                Spacer(Modifier.height(6.dp))
                FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    for (option in WidgetSource.entries) {
                        FilterChip(
                            selected = source == option,
                            onClick = { source = option },
                            label = {
                                Text(option.key.replaceFirstChar { it.uppercase() })
                            },
                        )
                    }
                }
            }

            item {
                Text("Style", style = MaterialTheme.typography.titleSmall)
                Spacer(Modifier.height(6.dp))
                FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    for (option in WidgetStyle.entries) {
                        FilterChip(
                            selected = style == option,
                            onClick = { style = option },
                            label = { Text(option.label) },
                        )
                    }
                }
            }

            item {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.SpaceBetween,
                ) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text("Cycle notes", style = MaterialTheme.typography.titleSmall)
                        Text(
                            "Show a Next button to cycle through unlocked notes",
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    }
                    Switch(checked = cycling, onCheckedChange = { cycling = it })
                }
            }

            if (source == WidgetSource.NOTE) {
                item {
                    Text("Select note", style = MaterialTheme.typography.titleSmall)
                }
                if (notes.isEmpty()) {
                    item {
                        Text(
                            "Open Nook once to sync your notes.",
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    }
                } else {
                    items(notes, key = { it.id }) { card ->
                        OutlinedCard(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clickable { selectedNoteId = card.id },
                        ) {
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(12.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                RadioButton(
                                    selected = selectedNoteId == card.id,
                                    onClick = { selectedNoteId = card.id },
                                )
                                Column(modifier = Modifier.padding(start = 8.dp)) {
                                    Text(card.title, style = MaterialTheme.typography.bodyLarge)
                                    Text(
                                        card.meta,
                                        style = MaterialTheme.typography.bodySmall,
                                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
