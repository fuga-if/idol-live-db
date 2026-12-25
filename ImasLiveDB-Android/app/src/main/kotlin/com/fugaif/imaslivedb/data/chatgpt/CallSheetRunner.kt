package com.fugaif.imaslivedb.data.chatgpt

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Rect
import android.util.Base64
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.lyrics.LyricsCardOcr
import java.io.ByteArrayOutputStream
import kotlin.math.max
import kotlin.math.roundToInt
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.withContext
import uniffi.imas_core.CallSheetReading
import uniffi.imas_core.callSheetAnswer
import uniffi.imas_core.callSheetMaxImages
import uniffi.imas_core.callSheetRequest

/**
 * コール表の画像を、利用者の ChatGPT プランに書き写してもらう。iOS `CallSheetRunner`。
 *
 * 頼み方・答えの検証・歌詞への直し方は全部コア (`agent::tools::call_sheet_reader` / `domain::call_guide_import`)。
 * ここは画像を縮めて運び、同じ画像を端末の文字認識にも通して、突き合わせの材料をコアに渡すだけ。
 */
class CallSheetRunner(private val tasks: ChatGptPlanTaskRunner) {
    suspend fun read(images: List<Bitmap>, onProgress: (String) -> Unit): CallSheetReading {
        val picked = images.take(callSheetMaxImages().toInt())
        // 端末の中の文字認識。モデルが画像に無い歌詞を覚えで補っていないかを、コアがこれと突き合わせる。
        onProgress(L10n.Models.callSheetChecking.text())
        val ocrText = LyricsCardOcr.read(picked).text
        currentCoroutineContext().ensureActive()

        val encoded = withContext(Dispatchers.Default) { picked.mapNotNull(::jpegBase64) }
        val request = callSheetRequest(encoded) ?: throw ChatGptPlanTaskException(L10n.Errors.chatgptImage.text())
        onProgress(L10n.Models.callSheetTranscribing.text())
        return tasks.run(request, onProgress) { _, _, text ->
            val reading = callSheetAnswer(text, ocrText)
                ?: throw ChatGptPlanTaskException(L10n.Errors.chatgptCallSheet.text())
            ChatGptPlanTaskRunner.Outcome.Finished(reading)
        }
    }
}

/** 長辺を [JPEG_MAX_SIDE] に縮めて JPEG にし、base64 にする。コール表もチャットも同じ口を使う。 */
internal fun jpegBase64(image: Bitmap): String? {
    val longest = max(image.width, image.height)
    val ratio = if (longest > JPEG_MAX_SIDE) JPEG_MAX_SIDE.toFloat() / longest else 1f
    val width = max(1, (image.width * ratio).roundToInt())
    val height = max(1, (image.height * ratio).roundToInt())
    val resized = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(resized)
    canvas.drawColor(Color.WHITE)
    canvas.drawBitmap(image, null, Rect(0, 0, width, height), null)
    val out = ByteArrayOutputStream()
    val ok = resized.compress(Bitmap.CompressFormat.JPEG, 80, out)
    resized.recycle()
    return if (ok) Base64.encodeToString(out.toByteArray(), Base64.NO_WRAP) else null
}

/** 送る画像の長辺の上限 (画素)。縦長のコール表でも字が潰れない大きさ。 */
private const val JPEG_MAX_SIDE = 2048
