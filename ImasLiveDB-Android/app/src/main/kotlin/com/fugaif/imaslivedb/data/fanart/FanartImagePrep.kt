package com.fugaif.imaslivedb.data.fanart

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.Paint
import android.media.ExifInterface
import android.net.Uri
import uniffi.imas_core.fanartDhash
import uniffi.imas_core.fanartImagePlan
import uniffi.imas_core.fanartImageProblemMessage
import uniffi.imas_core.fanartUploadLimits
import java.io.ByteArrayOutputStream

/**
 * 投稿する絵を描き直す (写真から選んだ画像 → 送る JPEG 2 枚と見た目の指紋)。iOS `FanartImagePrep` の移植。
 *
 * - 描き直すことで位置情報などのメタデータを落とす (縮めた画素から JPEG を作り直す。EXIF は持ち込まない)。
 *   撮影時の向き (EXIF Orientation) は画素に焼き込む。
 * - 大きさ・受け付けない絵・上限のバイト数と画質の段・指紋はコア (`fanartImagePlan` /
 *   `fanartUploadLimits` / `fanartDhash`)。ここは OS の画像の部品で縮めて JPEG にするだけ。
 */
object FanartImagePrep {
    class Prepared(
        val image: ByteArray,
        val thumb: ByteArray,
        val dhash: String?,
        val thumbWidth: Int,
        val thumbHeight: Int
    )

    /** 描き直せなかった理由 ([message] は利用者に見せる文)。 */
    class Failure(message: String) : Exception(message) {
        companion object {
            val Unreadable = Failure("画像を読み込めませんでした。別の画像を選んでください。")
            val TooHeavy = Failure("画像が大きすぎて送れませんでした。別の画像を選んでください。")
        }
    }

    /** 重いので呼び出し側で IO のスレッドに載せる。 */
    fun prepare(context: Context, uri: Uri): Prepared {
        val resolver = context.contentResolver
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        // 大きさだけ読む (inJustDecodeBounds のときの戻り値は常に null なので使わない)。
        (resolver.openInputStream(uri) ?: throw Failure.Unreadable).use { BitmapFactory.decodeStream(it, null, bounds) }
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) throw Failure.Unreadable
        val orientation = resolver.openInputStream(uri)?.use {
            runCatching { ExifInterface(it).getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL) }
                .getOrDefault(ExifInterface.ORIENTATION_NORMAL)
        } ?: ExifInterface.ORIENTATION_NORMAL
        // 向き 5〜8 は縦横が入れ替わる (向きを焼き込んだ後の大きさで決める)。
        val swapped = orientation in 5..8
        val width = if (swapped) bounds.outHeight else bounds.outWidth
        val height = if (swapped) bounds.outWidth else bounds.outHeight
        val plan = fanartImagePlan(width.toUInt(), height.toUInt())
        plan.problem?.let { throw Failure(fanartImageProblemMessage(it)) }
        val limits = fanartUploadLimits()
        val fullW = plan.fullWidth.toInt()
        val fullH = plan.fullHeight.toInt()

        // 大きく縮めるときは先に粗く読んで (メモリを抑える)、仕上げは平均で縮める。
        val options = BitmapFactory.Options().apply {
            inSampleSize = sampleSize(maxOf(width, height), maxOf(fullW, fullH))
            inPreferredConfig = Bitmap.Config.ARGB_8888
        }
        val decoded = resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, options) } ?: throw Failure.Unreadable
        val oriented = applyOrientation(decoded, orientation)
        val full = flattenOnWhite(oriented, fullW, fullH)
        val thumb = flattenOnWhite(full, plan.thumbWidth.toInt(), plan.thumbHeight.toInt())
        try {
            val fullJpeg = jpeg(full, limits.fullMaxBytes.toInt(), limits.jpegQualities) ?: throw Failure.TooHeavy
            val thumbJpeg = jpeg(thumb, limits.thumbMaxBytes.toInt(), limits.jpegQualities) ?: throw Failure.TooHeavy
            val gray = grayPixels(thumb, limits.dhashWidth.toInt(), limits.dhashHeight.toInt())
            return Prepared(fullJpeg, thumbJpeg, fanartDhash(gray), thumb.width, thumb.height)
        } finally {
            if (oriented !== decoded) decoded.recycle()
            oriented.recycle()
            full.recycle()
            thumb.recycle()
        }
    }

    /** 目標の長辺を下回らない最大の 2 の累乗。 */
    private fun sampleSize(source: Int, target: Int): Int {
        var size = 1
        while (source / (size * 2) >= target) size *= 2
        return size
    }

    /** EXIF の向きを画素に焼き込む。 */
    private fun applyOrientation(bitmap: Bitmap, orientation: Int): Bitmap {
        val matrix = Matrix()
        when (orientation) {
            ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> matrix.postScale(-1f, 1f)
            ExifInterface.ORIENTATION_ROTATE_180 -> matrix.postRotate(180f)
            ExifInterface.ORIENTATION_FLIP_VERTICAL -> matrix.postScale(1f, -1f)
            ExifInterface.ORIENTATION_TRANSPOSE -> { matrix.postRotate(90f); matrix.postScale(-1f, 1f) }
            ExifInterface.ORIENTATION_ROTATE_90 -> matrix.postRotate(90f)
            ExifInterface.ORIENTATION_TRANSVERSE -> { matrix.postRotate(270f); matrix.postScale(-1f, 1f) }
            ExifInterface.ORIENTATION_ROTATE_270 -> matrix.postRotate(270f)
            else -> return bitmap
        }
        return Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true)
    }

    /** 白い地に [width] × [height] へ縮めて描く (透過の絵も JPEG にできる。色は sRGB の 8 ビット)。 */
    private fun flattenOnWhite(source: Bitmap, width: Int, height: Int): Bitmap {
        val out = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(out)
        canvas.drawColor(Color.WHITE)
        val paint = Paint(Paint.FILTER_BITMAP_FLAG or Paint.ANTI_ALIAS_FLAG)
        val target = android.graphics.Rect(0, 0, width, height)
        canvas.drawBitmap(source, null, target, paint)
        return out
    }

    /** 画質を段ごとに下げ、上限に収まった最初の JPEG。 */
    private fun jpeg(bitmap: Bitmap, maxBytes: Int, qualities: List<Float>): ByteArray? {
        for (q in qualities) {
            val out = ByteArrayOutputStream()
            bitmap.compress(Bitmap.CompressFormat.JPEG, (q * 100).toInt().coerceIn(1, 100), out)
            if (out.size() <= maxBytes) return out.toByteArray()
        }
        return null
    }

    /** 縮小画像を width × height の灰色に平均で縮めた画素 (行ごと・左から)。 */
    private fun grayPixels(bitmap: Bitmap, width: Int, height: Int): ByteArray {
        val w = bitmap.width
        val h = bitmap.height
        val pixels = IntArray(w * h)
        bitmap.getPixels(pixels, 0, w, 0, 0, w, h)
        val out = ByteArray(width * height)
        for (cy in 0 until height) {
            val y0 = cy * h / height
            val y1 = maxOf(y0 + 1, (cy + 1) * h / height)
            for (cx in 0 until width) {
                val x0 = cx * w / width
                val x1 = maxOf(x0 + 1, (cx + 1) * w / width)
                var sum = 0.0
                var n = 0
                for (y in y0 until y1) for (x in x0 until x1) {
                    val p = pixels[y * w + x]
                    sum += 0.299 * Color.red(p) + 0.587 * Color.green(p) + 0.114 * Color.blue(p)
                    n++
                }
                out[cy * width + cx] = (sum / n).toInt().coerceIn(0, 255).toByte()
            }
        }
        return out
    }
}
