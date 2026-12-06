package com.devparadise.nook

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Paint
import android.net.Uri
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import java.io.File

/**
 * Backs the scrollable, read-only body of the Nook widget.
 *
 * The Dart side publishes the blocks of each note into the `home_widget` shared
 * preferences; this service resolves the note pinned to each `appWidgetId` and
 * turns each block into a styled row with a fill-in tap intent to open the note.
 */
class NookWidgetService : RemoteViewsService(), RemoteViewsService.RemoteViewsFactory {
    private val defaultDelegate by lazy { NookRemoteViewsFactory(applicationContext, -1) }

    /** Android 12+ path (supports multiple widgets with distinct notes). */
    override fun onGetViewFactory(intent: Intent): RemoteViewsService.RemoteViewsFactory {
        val appWidgetId = intent.getIntExtra(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        )
        return NookRemoteViewsFactory(applicationContext, appWidgetId)
    }

    /** Legacy (API < 31) path — the platform calls these on the service. */
    override fun onCreate() {
        defaultDelegate.onCreate()
    }

    override fun onDataSetChanged() {
        defaultDelegate.onDataSetChanged()
    }

    override fun onDestroy() {
        defaultDelegate.onDestroy()
    }

    override fun getCount(): Int = defaultDelegate.getCount()

    override fun getViewAt(position: Int): RemoteViews = defaultDelegate.getViewAt(position)

    override fun getLoadingView(): RemoteViews? = defaultDelegate.getLoadingView()

    override fun getViewTypeCount(): Int = defaultDelegate.getViewTypeCount()

    override fun getItemId(position: Int): Long = defaultDelegate.getItemId(position)

    override fun hasStableIds(): Boolean = defaultDelegate.hasStableIds()

    class NookRemoteViewsFactory(
        private val context: Context,
        private val appWidgetId: Int,
    ) : RemoteViewsService.RemoteViewsFactory {
        private var blocks: List<WidgetBlock> = emptyList()
        private var selectedNoteId: String? = null

        override fun onCreate() = Unit

        override fun onDataSetChanged() {
            selectedNoteId = NookWidgetContract.selectedNoteId(context, appWidgetId)
            blocks = NookWidgetContract.blocks(context, appWidgetId).let { array ->
                (0 until array.length()).mapNotNull { index ->
                    val item = array.optJSONObject(index) ?: return@mapNotNull null
                    WidgetBlock.fromJson(item)
                }
            }
        }

        override fun onDestroy() = Unit

        override fun getCount(): Int = blocks.size

        override fun getViewAt(position: Int): RemoteViews {
            val block = blocks.getOrNull(position) ?: return RemoteViews(
                context.packageName,
                R.layout.nook_widget_row,
            )
            val views = RemoteViews(context.packageName, R.layout.nook_widget_row)

            val noteId = selectedNoteId
            if (noteId != null) {
                val fillIn = Intent().apply {
                    data = Uri.parse(NookWidgetContract.noteUri(noteId))
                }
                views.setOnClickFillInIntent(R.id.nook_row_root, fillIn)
            }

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
                    val bitmap = block.path?.let { loadBitmap(it) }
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

                WidgetBlock.KIND_PARAGRAPH -> {
                    views.setViewVisibility(R.id.nook_row_heading, View.GONE)
                    views.setViewVisibility(R.id.nook_row_text, View.VISIBLE)
                    views.setViewVisibility(R.id.nook_row_check, View.GONE)
                    views.setViewVisibility(R.id.nook_row_image, View.GONE)
                    views.setTextViewText(R.id.nook_row_text, block.text)
                }

                else -> {
                    views.setViewVisibility(R.id.nook_row_heading, View.GONE)
                    views.setViewVisibility(R.id.nook_row_check, View.GONE)
                    views.setViewVisibility(R.id.nook_row_image, View.GONE)
                    views.setViewVisibility(R.id.nook_row_text, View.VISIBLE)
                    views.setTextViewText(R.id.nook_row_text, block.text)
                }
            }

            return views
        }

        override fun getLoadingView(): RemoteViews? = null

        override fun getViewTypeCount(): Int = 1

        override fun getItemId(position: Int): Long = position.toLong()

        override fun hasStableIds(): Boolean = true

        /** Decodes (and downsamples) an on-disk image for the widget row. */
        private fun loadBitmap(path: String): Bitmap? {
            return try {
                val file = File(path)
                if (!file.exists()) return null
                val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                BitmapFactory.decodeFile(path, bounds)
                var sample = 1
                val maxDimension = maxOf(bounds.outWidth, bounds.outHeight)
                while (maxDimension / sample > 640) sample *= 2
                val options = BitmapFactory.Options().apply { inSampleSize = sample }
                val decoded = BitmapFactory.decodeFile(path, options) ?: return null
                roundCorners(decoded)
            } catch (e: Throwable) {
                null
            }
        }

        /** Rounds the corners of a bitmap so thumbnails feel native in the card. */
        private fun roundCorners(source: Bitmap): Bitmap {
            val radius = 14 * context.resources.displayMetrics.density
            val output = Bitmap.createBitmap(
                source.width,
                source.height,
                Bitmap.Config.ARGB_8888,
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
    }
}
