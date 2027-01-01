package com.devparadise.nook.widget

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.text.StaticLayout
import android.text.TextPaint
import android.text.TextUtils
import androidx.core.content.res.ResourcesCompat
import com.devparadise.nook.R
import kotlin.math.sqrt

/**
 * Renders a Nook note into a designed poster [Bitmap] using Canvas and bundled
 * Playfair Display (warm) / Inter (cool) typefaces.
 */
object PosterRenderer {
    private const val MAX_SIDE_PX = 1024
    // Keep ARGB_8888 payload safely under Android's 1 MB Binder limit.
    private const val MAX_BITMAP_BYTES = 900_000

    fun typefaceResFor(note: NoteCard): Int =
        if (note.warm) R.font.playfair_display_bold else R.font.inter_bold

    fun render(
        ctx: Context,
        note: NoteCard,
        widthDp: Float,
        heightDp: Float,
        style: WidgetStyle = WidgetStyle.EDITORIAL,
        isDarkSystem: Boolean = WidgetSnapshotStore.isSystemDark(ctx),
        showNextChip: Boolean = true,
    ): Bitmap {
        val d = ctx.resources.displayMetrics.density
        var w = (widthDp * d).toInt().coerceIn(1, MAX_SIDE_PX)
        var h = (heightDp * d).toInt().coerceIn(1, MAX_SIDE_PX)

        val estimatedBytes = w.toLong() * h.toLong() * 4L
        if (estimatedBytes > MAX_BITMAP_BYTES) {
            val scale = sqrt(MAX_BITMAP_BYTES.toDouble() / estimatedBytes.toDouble())
            w = (w * scale).toInt().coerceAtLeast(1)
            h = (h * scale).toInt().coerceAtLeast(1)
        }
        val effectiveDensity = minOf(w / widthDp.coerceAtLeast(1f), h / heightDp.coerceAtLeast(1f))

        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        val palette = note.paletteFor(isDarkSystem)

        val bgColor = if (style == WidgetStyle.INK) Color.BLACK else palette.surface
        val titleColor = if (style == WidgetStyle.INK) Color.parseColor("#F5F5F5") else palette.onSurface
        val accentColor = palette.accent
        val onAccentColor = palette.onAccent

        // 1. Rounded seed field (or true-black AMOLED for Ink style)
        val cornerRadius = 24f * effectiveDensity
        c.drawRoundRect(
            RectF(0f, 0f, w.toFloat(), h.toFloat()),
            cornerRadius,
            cornerRadius,
            Paint(Paint.ANTI_ALIAS_FLAG).apply { color = bgColor },
        )

        // 2. Doodle / cover as a tilted (-6°) sticker, bottom-right
        val showSticker = style != WidgetStyle.MINIMAL
        val sticker = if (showSticker && !note.locked) {
            note.thumb?.let { decodeSampledBitmap(it) }
        } else {
            null
        }
        if (sticker != null) {
            val box = if (style == WidgetStyle.STICKER) {
                RectF(w * 0.36f, h * 0.22f, w * 0.94f, h * 0.84f)
            } else {
                RectF(w * 0.42f, h * 0.28f, w * 0.94f, h * 0.80f)
            }
            val fit = fitCenter(box, sticker.width, sticker.height)
            c.save()
            c.rotate(-6f, box.centerX(), box.centerY())
            if (style == WidgetStyle.STICKER) {
                val frame = RectF(
                    fit.left - 4f * effectiveDensity,
                    fit.top - 4f * effectiveDensity,
                    fit.right + 4f * effectiveDensity,
                    fit.bottom + 4f * effectiveDensity,
                )
                c.drawRoundRect(
                    frame,
                    12f * effectiveDensity,
                    12f * effectiveDensity,
                    Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE },
                )
            }
            c.drawBitmap(
                sticker,
                null,
                fit,
                Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG),
            )
            c.restore()
        }

        // 3. Title in the note's warm/cool type personality
        val pad = 16f * effectiveDensity
        val titleWidthRatio = if (sticker != null) 0.56f else 0.88f
        val availableWidth = (w * titleWidthRatio - pad).toInt().coerceAtLeast(1)
        val titlePaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            typeface = runCatching { ResourcesCompat.getFont(ctx, typefaceResFor(note)) }.getOrNull()
            textSize = (if (note.warm) 26f else 21f) * effectiveDensity
            color = titleColor
        }
        val titleLayout = StaticLayout.Builder
            .obtain(note.title, 0, note.title.length, titlePaint, availableWidth)
            .setMaxLines(3)
            .setEllipsize(TextUtils.TruncateAt.END)
            .build()
        c.save()
        c.translate(pad, pad)
        titleLayout.draw(c)
        c.restore()

        // 4. Uppercase meta line (bottom-left)
        val metaPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            typeface = runCatching { ResourcesCompat.getFont(ctx, R.font.inter_semibold) }.getOrNull()
            textSize = 11f * effectiveDensity
            color = accentColor
            letterSpacing = 0.06f
        }
        c.drawText(note.meta.uppercase(), pad, h - pad, metaPaint)

        // 5. Spotify-style "Next" chip (bottom-right) when cycling is enabled
        if (showNextChip) {
            val chipW = 48f * effectiveDensity
            val chipH = 24f * effectiveDensity
            val chipRect = RectF(
                w - pad - chipW,
                h - pad - chipH + 4f * effectiveDensity,
                w - pad,
                h - pad + 4f * effectiveDensity,
            )
            c.drawRoundRect(
                chipRect,
                chipH / 2f,
                chipH / 2f,
                Paint(Paint.ANTI_ALIAS_FLAG).apply { color = accentColor },
            )
            val chipTextPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
                typeface = runCatching { ResourcesCompat.getFont(ctx, R.font.inter_semibold) }.getOrNull()
                textSize = 10f * effectiveDensity
                color = onAccentColor
                textAlign = Paint.Align.CENTER
            }
            val textY = chipRect.centerY() - (chipTextPaint.descent() + chipTextPaint.ascent()) / 2f
            c.drawText("Next", chipRect.centerX(), textY, chipTextPaint)
        }

        return bmp
    }

    private fun decodeSampledBitmap(path: String): Bitmap? {
        return try {
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(path, bounds)
            if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
            var sample = 1
            val maxDim = maxOf(bounds.outWidth, bounds.outHeight)
            while (maxDim / sample > 512) sample *= 2
            BitmapFactory.decodeFile(path, BitmapFactory.Options().apply { inSampleSize = sample })
        } catch (_: Throwable) {
            null
        }
    }

    private fun fitCenter(box: RectF, sw: Int, sh: Int): RectF {
        val s = minOf(box.width() / sw.toFloat(), box.height() / sh.toFloat())
        val fw = sw * s
        val fh = sh * s
        return RectF(
            box.centerX() - fw / 2f,
            box.centerY() - fh / 2f,
            box.centerX() + fw / 2f,
            box.centerY() + fh / 2f,
        )
    }
}
