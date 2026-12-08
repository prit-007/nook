package com.devparadise.nook

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.graphics.Paint
import android.net.Uri
import android.os.Build
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent

/**
 * Nook home-screen widget.
 *
 * Layout:
 *  - header with note-type badge, selected note title and an "Open" pill,
 *  - the pinned note itself as a read-only list of its blocks (headings,
 *    paragraphs, checklist items, images and doodles) rendered straight into
 *    the widget's [RemoteViews] — hidden automatically when resized into a
 *    compact 1-row capture bar,
 *  - a row of five one-tap capture buttons (note / task / sketch / voice /
 *    reminder).
 *
 * The body is rendered statically instead of through a bound adapter service:
 * a collection adapter needs a bound service, and a service that cannot be
 * bound leaves the launcher showing "couldn't load" for the whole widget.
 */
class NookWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (appWidgetId in appWidgetIds) {
            render(context, appWidgetManager, appWidgetId)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: android.os.Bundle?,
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        render(context, appWidgetManager, appWidgetId)
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        super.onDeleted(context, appWidgetIds)
        for (appWidgetId in appWidgetIds) {
            NookWidgetContract.clearSelection(context, appWidgetId)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_REFRESH) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                android.content.ComponentName(context, NookWidgetProvider::class.java),
            )
            for (id in ids) render(context, manager, id)
        }
    }

    companion object {
        const val ACTION_REFRESH = "com.nook.action.REFRESH_WIDGET"

        /** Extra used by the configuration activity to return the selection. */
        const val EXTRA_NOTE_ID = "nook_widget_note_id"

        private const val COMPACT_HEIGHT_THRESHOLD_DP = 130

        /** How many blocks of the pinned note are rendered into the widget. */
        private const val MAX_BLOCK_ROWS = 8

        fun render(context: Context, manager: AppWidgetManager, appWidgetId: Int) {
            try {
                renderBody(context, manager, appWidgetId)
            } catch (e: Throwable) {
                // A rendering failure must never leave the launcher with a broken
                // widget — fall back to a minimal, always-valid card.
                runCatching {
                    manager.updateAppWidget(appWidgetId, fallbackViews(context))
                }
            }
        }

        private fun renderBody(
            context: Context,
            manager: AppWidgetManager,
            appWidgetId: Int,
        ) {
            val views = RemoteViews(context.packageName, R.layout.nook_widget)

            val selectedId = NookWidgetContract.selectedNoteId(context, appWidgetId)
            val selectedTitle = NookWidgetContract.selectedNoteTitle(context, appWidgetId)

            views.setTextViewText(
                R.id.nook_widget_note_title,
                selectedTitle?.takeIf { it.isNotBlank() }
                    ?: context.getString(R.string.nook_widget_no_note),
            )
            views.setViewVisibility(
                R.id.nook_widget_open_btn,
                if (selectedId != null) View.VISIBLE else View.GONE,
            )

            // Note-type badge in the header.
            val type = NookWidgetContract.selectedNoteType(context, appWidgetId)
            views.setImageViewResource(R.id.nook_widget_type_icon, iconForType(type))
            views.setInt(
                R.id.nook_widget_type_icon,
                "setColorFilter",
                context.getColor(tintForType(type)),
            )

            // Responsive compact mode when resized short.
            val options = manager.getAppWidgetOptions(appWidgetId)
            val minHeightDp = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 180) ?: 180
            val showBody = minHeightDp >= COMPACT_HEIGHT_THRESHOLD_DP
            views.setViewVisibility(R.id.nook_widget_body_container, if (showBody) View.VISIBLE else View.GONE)
            views.setViewVisibility(R.id.nook_widget_top_divider, if (showBody) View.VISIBLE else View.GONE)

            // One-tap capture buttons.
            bindCapture(context, views, R.id.nook_widget_btn_note, NookWidgetContract.CAPTURE_TYPE_TEXT)
            bindCapture(context, views, R.id.nook_widget_btn_task, NookWidgetContract.CAPTURE_TYPE_CHECKLIST)
            bindCapture(context, views, R.id.nook_widget_btn_doodle, NookWidgetContract.CAPTURE_TYPE_DOODLE)
            bindCapture(context, views, R.id.nook_widget_btn_voice, NookWidgetContract.CAPTURE_TYPE_VOICE)
            bindCapture(context, views, R.id.nook_widget_btn_reminder, NookWidgetContract.CAPTURE_TYPE_REMINDER)

            // Open the selected note in the app, or open the note picker if none is pinned yet.
            val openCode = REQUEST_OPEN_BASE + (appWidgetId and 0x0fff) * 4
            if (selectedId != null) {
                val openIntent = launchIntent(
                    context,
                    NookWidgetContract.noteUri(selectedId),
                    openCode,
                )
                views.setOnClickPendingIntent(R.id.nook_widget_open_btn, openIntent)
                views.setOnClickPendingIntent(R.id.nook_widget_note_title, openIntent)
                views.setOnClickPendingIntent(R.id.nook_widget_body_container, openIntent)
            } else {
                views.setOnClickPendingIntent(
                    R.id.nook_widget_note_title,
                    reconfigureIntent(context, appWidgetId),
                )
            }

            views.setOnClickPendingIntent(
                R.id.nook_widget_type_icon,
                reconfigureIntent(context, appWidgetId),
            )

            // Read-only body: the selected note's blocks, rendered inline.
            renderBlocks(context, views, selectedId, appWidgetId, openCode + 2)

            manager.updateAppWidget(appWidgetId, views)
        }

        /**
         * Renders the pinned note's blocks straight into the widget.
         *
         * Nested [RemoteViews] are only supported from Android 12 onwards; on
         * older releases the note is shown as a plain-text excerpt instead.
         */
        private fun renderBlocks(
            context: Context,
            views: RemoteViews,
            selectedId: String?,
            appWidgetId: Int,
            requestCode: Int,
        ) {
            val blocks = if (selectedId == null) {
                emptyList()
            } else {
                val array = NookWidgetContract.blocks(context, appWidgetId)
                (0 until array.length()).mapNotNull { index ->
                    array.optJSONObject(index)?.let { WidgetBlock.fromJson(it) }
                }
            }

            if (blocks.isEmpty()) {
                views.setViewVisibility(R.id.nook_widget_excerpt, View.VISIBLE)
                views.setTextViewText(
                    R.id.nook_widget_excerpt,
                    context.getString(
                        if (selectedId == null) {
                            R.string.nook_widget_empty
                        } else {
                            R.string.nook_widget_no_content
                        },
                    ),
                )
                return
            }

            views.setViewVisibility(R.id.nook_widget_excerpt, View.GONE)

            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
                // No nested RemoteViews before Android 12 — show an excerpt.
                views.setViewVisibility(R.id.nook_widget_excerpt, View.VISIBLE)
                views.setTextViewText(
                    R.id.nook_widget_excerpt,
                    blocks.joinToString("\n") { it.text }.trim().take(600),
                )
                return
            }

            val openIntent = selectedId?.let {
                launchIntent(context, NookWidgetContract.noteUri(it), requestCode)
            }
            for (block in blocks.take(MAX_BLOCK_ROWS)) {
                val row = blockViews(context, block)
                if (openIntent != null) {
                    row.setOnClickPendingIntent(R.id.nook_row_root, openIntent)
                }
                views.addView(R.id.nook_widget_body_container, row)
            }

            val hidden = blocks.size - minOf(blocks.size, MAX_BLOCK_ROWS)
            if (hidden > 0) {
                val more = RemoteViews(context.packageName, R.layout.nook_widget_row)
                more.setViewVisibility(R.id.nook_row_heading, View.GONE)
                more.setViewVisibility(R.id.nook_row_check, View.GONE)
                more.setViewVisibility(R.id.nook_row_image, View.GONE)
                more.setViewVisibility(R.id.nook_row_text, View.VISIBLE)
                more.setTextViewText(
                    R.id.nook_row_text,
                    context.getString(R.string.nook_widget_more_blocks, hidden),
                )
                if (openIntent != null) {
                    more.setOnClickPendingIntent(R.id.nook_row_root, openIntent)
                }
                views.addView(R.id.nook_widget_body_container, more)
            }
        }

        /** Builds one styled row for a single block of the pinned note. */
        private fun blockViews(context: Context, block: WidgetBlock): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.nook_widget_row)

            when (block.kind) {
                WidgetBlock.KIND_HEADING -> {
                    views.setViewVisibility(R.id.nook_row_heading, View.VISIBLE)
                    views.setViewVisibility(R.id.nook_row_text, View.GONE)
                    views.setViewVisibility(R.id.nook_row_check, View.GONE)
                    views.setViewVisibility(R.id.nook_row_image, View.GONE)
                    views.setTextViewText(R.id.nook_row_heading, block.text)
                    val sizeSp = when (block.level) {
                        1 -> 16f
                        2 -> 15f
                        else -> 14f
                    }
                    views.setTextViewTextSize(
                        R.id.nook_row_heading,
                        TypedValue.COMPLEX_UNIT_SP,
                        sizeSp,
                    )
                }

                WidgetBlock.KIND_CHECKLIST -> {
                    views.setViewVisibility(R.id.nook_row_heading, View.GONE)
                    views.setViewVisibility(R.id.nook_row_text, View.GONE)
                    views.setViewVisibility(R.id.nook_row_check, View.VISIBLE)
                    views.setViewVisibility(R.id.nook_row_image, View.GONE)
                    views.setImageViewResource(
                        R.id.nook_row_check_icon,
                        if (block.checked) R.drawable.ic_widget_check else R.drawable.ic_widget_empty_check,
                    )
                    views.setTextViewText(R.id.nook_row_check_text, block.text)
                    val flags = if (block.checked) {
                        Paint.ANTI_ALIAS_FLAG or Paint.STRIKE_THRU_TEXT_FLAG
                    } else {
                        Paint.ANTI_ALIAS_FLAG
                    }
                    views.setInt(R.id.nook_row_check_text, "setPaintFlags", flags)
                    views.setTextColor(
                        R.id.nook_row_check_text,
                        context.getColor(
                            if (block.checked) {
                                R.color.nook_widget_on_surface_muted
                            } else {
                                R.color.nook_widget_on_surface
                            },
                        ),
                    )
                }

                WidgetBlock.KIND_IMAGE, WidgetBlock.KIND_DOODLE -> {
                    views.setViewVisibility(R.id.nook_row_heading, View.GONE)
                    views.setViewVisibility(R.id.nook_row_text, View.GONE)
                    views.setViewVisibility(R.id.nook_row_check, View.GONE)
                    views.setViewVisibility(R.id.nook_row_image, View.VISIBLE)
                    val bitmap = block.path?.let { loadBitmap(context, it) }
                    if (bitmap != null) {
                        views.setImageViewBitmap(R.id.nook_row_image, bitmap)
                    } else {
                        views.setViewVisibility(R.id.nook_row_image, View.GONE)
                        views.setViewVisibility(R.id.nook_row_text, View.VISIBLE)
                        views.setTextViewText(
                            R.id.nook_row_text,
                            if (block.kind == WidgetBlock.KIND_DOODLE) "Sketch" else "Image",
                        )
                    }
                }

                WidgetBlock.KIND_PARAGRAPH -> textRow(views, block)

                else -> textRow(views, block)
            }

            return views
        }

        /** Renders a plain text row. */
        private fun textRow(views: RemoteViews, block: WidgetBlock) {
            views.setViewVisibility(R.id.nook_row_heading, View.GONE)
            views.setViewVisibility(R.id.nook_row_check, View.GONE)
            views.setViewVisibility(R.id.nook_row_image, View.GONE)
            views.setViewVisibility(R.id.nook_row_text, View.VISIBLE)
            views.setTextViewText(R.id.nook_row_text, block.text)
        }

        /** Decodes (and downsamples) an on-disk image for the widget row. */
        private fun loadBitmap(context: Context, path: String): android.graphics.Bitmap? {
            return try {
                val file = java.io.File(path)
                if (!file.exists()) return null
                val bounds = android.graphics.BitmapFactory.Options().apply {
                    inJustDecodeBounds = true
                }
                android.graphics.BitmapFactory.decodeFile(path, bounds)
                var sample = 1
                val maxDimension = maxOf(bounds.outWidth, bounds.outHeight)
                while (maxDimension / sample > 640) sample *= 2
                val options = android.graphics.BitmapFactory.Options().apply {
                    inSampleSize = sample
                }
                val decoded = android.graphics.BitmapFactory.decodeFile(path, options)
                    ?: return null
                roundCorners(context, decoded)
            } catch (e: Throwable) {
                null
            }
        }

        /** Rounds the corners of a bitmap so thumbnails feel native in the card. */
        private fun roundCorners(
            context: Context,
            source: android.graphics.Bitmap,
        ): android.graphics.Bitmap {
            val radius = 14 * context.resources.displayMetrics.density
            val output = android.graphics.Bitmap.createBitmap(
                source.width,
                source.height,
                android.graphics.Bitmap.Config.ARGB_8888,
            )
            val canvas = android.graphics.Canvas(output)
            val path = android.graphics.Path().apply {
                addRoundRect(
                    android.graphics.RectF(0f, 0f, source.width.toFloat(), source.height.toFloat()),
                    radius,
                    radius,
                    android.graphics.Path.Direction.CW,
                )
            }
            canvas.clipPath(path)
            canvas.drawBitmap(source, 0f, 0f, null)
            if (source != output) source.recycle()
            return output
        }

        /** Minimal card used when the regular render fails. */
        private fun fallbackViews(context: Context): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.nook_widget)
            views.setTextViewText(
                R.id.nook_widget_note_title,
                context.getString(R.string.nook_widget_no_note),
            )
            views.setViewVisibility(R.id.nook_widget_open_btn, View.GONE)
            views.setViewVisibility(R.id.nook_widget_body_container, View.VISIBLE)
            views.setViewVisibility(R.id.nook_widget_excerpt, View.VISIBLE)
            views.setTextViewText(
                R.id.nook_widget_excerpt,
                context.getString(R.string.nook_widget_empty),
            )
            return views
        }

        private const val REQUEST_OPEN_BASE = 9100
        private const val REQUEST_CONFIG_BASE = 14000

        /** Drawable that represents a note type in the widget header. */
        private fun iconForType(type: String?): Int = when (type) {
            NookWidgetContract.CAPTURE_TYPE_CHECKLIST -> R.drawable.ic_widget_task
            NookWidgetContract.CAPTURE_TYPE_DOODLE -> R.drawable.ic_widget_doodle
            NookWidgetContract.CAPTURE_TYPE_VOICE -> R.drawable.ic_widget_voice
            NookWidgetContract.CAPTURE_TYPE_REMINDER -> R.drawable.ic_widget_reminder
            else -> R.drawable.ic_widget_note
        }

        /** Tint that matches the note type. */
        private fun tintForType(type: String?): Int = when (type) {
            NookWidgetContract.CAPTURE_TYPE_CHECKLIST -> R.color.nook_widget_icon_task
            NookWidgetContract.CAPTURE_TYPE_DOODLE -> R.color.nook_widget_icon_doodle
            NookWidgetContract.CAPTURE_TYPE_VOICE -> R.color.nook_widget_icon_voice
            NookWidgetContract.CAPTURE_TYPE_REMINDER -> R.color.nook_widget_icon_reminder
            NookWidgetContract.CAPTURE_TYPE_TEXT -> R.color.nook_widget_icon_text
            else -> R.color.nook_widget_accent
        }

        /**
         * Binds a capture button.
         *
         * Sketch and Voice need the full editor (the doodle canvas and the
         * voice-memo sheet live there), so they open the app directly. The
         * remaining modes use the floating quick-write card, which creates the
         * note without pulling the whole editor into view.
         */
        private fun bindCapture(
            context: Context,
            views: RemoteViews,
            viewId: Int,
            type: String,
        ) {
            val intent = if (type == NookWidgetContract.CAPTURE_TYPE_DOODLE ||
                type == NookWidgetContract.CAPTURE_TYPE_VOICE
            ) {
                Intent(context, MainActivity::class.java).apply {
                    data = Uri.parse(NookWidgetContract.captureUri(type))
                    action = "es.antonborri.home_widget.action.LAUNCH"
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
                }
            } else {
                null
            }

            if (intent != null) {
                var flags = PendingIntent.FLAG_UPDATE_CURRENT
                if (Build.VERSION.SDK_INT >= 23) {
                    flags = flags or PendingIntent.FLAG_IMMUTABLE
                }
                views.setOnClickPendingIntent(
                    viewId,
                    PendingIntent.getActivity(context, REQUEST_CAPTURE_BASE + viewId, intent, flags),
                )
                return
            }

            val overlay = HomeWidgetLaunchIntent.getActivity(
                context,
                QuickCaptureActivity::class.java,
                Uri.parse(NookWidgetContract.captureUri(type)),
            )
            views.setOnClickPendingIntent(viewId, overlay)
        }

        private const val REQUEST_CAPTURE_BASE = 16000

        private fun reconfigureIntent(context: Context, appWidgetId: Int): PendingIntent {
            val intent = Intent(context, NookWidgetConfigActivity::class.java).apply {
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            var flags = PendingIntent.FLAG_UPDATE_CURRENT
            if (Build.VERSION.SDK_INT >= 23) {
                flags = flags or PendingIntent.FLAG_IMMUTABLE
            }
            return PendingIntent.getActivity(
                context,
                REQUEST_CONFIG_BASE + appWidgetId,
                intent,
                flags,
            )
        }

        private fun launchIntent(context: Context, uri: String, requestCode: Int): PendingIntent {
            val intent = Intent(context, MainActivity::class.java).apply {
                data = Uri.parse(uri)
                action = "es.antonborri.home_widget.action.LAUNCH"
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
            var flags = PendingIntent.FLAG_UPDATE_CURRENT
            if (Build.VERSION.SDK_INT >= 23) {
                flags = flags or PendingIntent.FLAG_IMMUTABLE
            }
            return PendingIntent.getActivity(context, requestCode, intent, flags)
        }
    }
}
