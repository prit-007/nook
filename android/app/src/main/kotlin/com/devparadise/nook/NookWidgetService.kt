package com.devparadise.nook

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Build
import android.os.IBinder
import android.view.View
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import org.json.JSONObject
import java.io.File

/**
 * Backs the scrollable, read-only body of the Nook widget.
 *
 * The Dart side publishes the selected note as a flat list of blocks
 * (`heading` / `paragraph` / `checklist` / `image` / `doodle`) into the
 * `home_widget` shared preferences; this service turns each block into a row.
 */
class NookWidgetService : RemoteViewsService() {
    override fun onBind(intent: Intent): IBinder? {
        val factory = NookRemoteViewsFactory(applicationContext)
        factory.widgetId = intent.getIntExtra(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        )
        return factory
    }

    class NookRemoteViewsFactory(
        private val context: Context,
    ) : RemoteViewsService.RemoteViewsFactory() {
        var widgetId: Int = AppWidgetManager.INVALID_APPWIDGET_ID

        private var blocks: List<WidgetBlock> = emptyList()

        override fun onCreate() = Unit

        override fun onDataSetChanged() {
            blocks = NookWidgetContract.blocks(context).let { array ->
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

            when (block.kind) {
                WidgetBlock.KIND_HEADING -> {
                    views.setViewVisibility(R.id.nook_row_heading, View.VISIBLE)
                    views.setViewVisibility(R.id.nook_row_text, View.GONE)
                    views.setViewVisibility(R.id.nook_row_check, View.GONE)
                    views.setViewVisibility(R.id.nook_row_image, View.GONE)
                    views.setTextViewText(R.id.nook_row_heading, block.text)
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

        override fun hasStableIds(): Boolean = false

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
                BitmapFactory.decodeFile(path, options)
            } catch (e: Throwable) {
                null
            }
        }
    }
}
