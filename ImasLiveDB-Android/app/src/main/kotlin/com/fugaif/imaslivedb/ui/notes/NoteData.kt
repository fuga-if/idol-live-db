package com.fugaif.imaslivedb.ui.notes

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import com.fugaif.imaslivedb.data.model.JstDay
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.articles.ArticleNameBook
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import uniffi.imas_core.NoteEmbedName
import uniffi.imas_core.NoteSetlistSong
import uniffi.imas_core.NoteShowCandidate
import uniffi.imas_core.NoteSong
import uniffi.imas_core.noteEmbedNameKind
import uniffi.imas_core.noteEmbeds
import uniffi.imas_core.noteImageJpegQuality
import uniffi.imas_core.noteImageMaxEdge
import uniffi.imas_core.noteShowsLabel
import uniffi.imas_core.showDisplayTitle
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream

/** ノートを書く・書き直す画面を開くときの中身 (iOS `NoteEditorRequest`)。 */
data class NoteEditorRequest(
    val kind: String,
    val title: String = "",
    val markdown: String = "",
    /** 参戦レポの公演 (古い順)。 */
    val showIds: List<String> = emptyList(),
    /** 書き直す元のノート (新しく書くなら null)。 */
    val noteId: String? = null,
    /** 続きから書く下書き。 */
    val draftId: String? = null,
    /** その下書きを最後に保存した時刻 (Web など別の端末が先に書き換えていたら気づくため)。 */
    val draftUpdatedAt: String? = null
)

/**
 * ノートの画面が端末のデータから引くもの (公演の名前・セトリ・曲のカード)。
 * 規則と言葉はコア (`notes.rs`)。ここは引いて渡すだけ。
 */
internal object NoteData {
    suspend fun candidate(module: AppModule, showId: String): NoteShowCandidate? {
        val show = runCatching { module.eventRepository.fetchShowInfo(showId)?.show }.getOrNull() ?: return null
        val event = runCatching { module.eventRepository.fetchEvent(show.eventId) }.getOrNull()
        return NoteShowCandidate(show.id, show.eventId, event?.name.orEmpty(), show.name, show.date)
    }

    /** 付けた公演の呼び名 (同じライブの公演は「ライブ名 DAY1・DAY2」の 1 つに。規則はコア)。 */
    suspend fun showsLabel(module: AppModule, ids: List<String>): String? =
        noteShowsLabel(ids.mapNotNull { candidate(module, it) }).ifEmpty { null }

    suspend fun showName(module: AppModule, id: String): String? =
        candidate(module, id)?.let { showDisplayTitle(it.eventName, it.showName, it.date) }

    /** 差し込みの名前を引く (曲名・公演名など)。セトリは公演の名前、歌詞は曲の名前で引く (対応はコア)。 */
    suspend fun embedNames(module: AppModule, markdown: String): List<NoteEmbedName> =
        noteEmbeds(markdown).mapNotNull { ref ->
            val nameKind = noteEmbedNameKind(ref.kind)
            val name = if (nameKind == "show") showName(module, ref.id) else ArticleNameBook.name(module, nameKind, ref.id)
            name?.let { NoteEmbedName(ref.kind, ref.id, it) }
        }

    /**
     * 公演のセトリを、選ぶ画面と曲のカードの形で (コア `noteSetlistSongs`)。曲順は歌った行だけを 1 から数えた番号で、
     * 読む側 (Web) と同じ数え方。
     */
    suspend fun setlistSongs(module: AppModule, showId: String): List<NoteSetlistSong> =
        runCatching { module.snapshotStoreProvider.query { it.noteSetlistSongs(showId) } }.getOrDefault(emptyList())

    /** 曲のカードの中身 (選んだ順。見つからない曲は飛ばす)。 */
    suspend fun songCards(module: AppModule, ids: List<String>): List<NoteSong> =
        if (ids.isEmpty()) emptyList()
        else runCatching { module.snapshotStoreProvider.query { it.noteSongs(ids) } }.getOrDefault(emptyList())

    /** 参加を付けた公演のうち、開催済みでセトリが入っているものだけ (規則はコアの `noteReportableShowIds`)。 */
    suspend fun reportableAttended(module: AppModule): List<NoteShowCandidate> {
        val attended = runCatching { module.userMarkRepository.attendedShowMarks().map { it.showId } }.getOrDefault(emptyList())
        if (attended.isEmpty()) return emptyList()
        val keep = reportable(module, attended)
        return attended.filter { it in keep }.mapNotNull { candidate(module, it) }
    }

    /** この公演に参戦レポを書けるか (開催済みでセトリがある)。 */
    suspend fun reportable(module: AppModule, showIds: List<String>): Set<String> =
        runCatching { module.snapshotStoreProvider.query { it.noteReportableShowIds(showIds, JstDay.today()) } }
            .getOrDefault(emptyList()).toSet()

    /** 長辺を縮めた JPEG。向きは焼き込み、元の付帯情報 (位置・機種など) は持ち越さない。大きさと品質はコアの値。 */
    suspend fun jpegForUpload(original: ByteArray): ByteArray? = withContext(Dispatchers.Default) {
        runCatching {
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeByteArray(original, 0, original.size, bounds)
            val maxEdge = noteImageMaxEdge().toInt()
            var sample = 1
            while (maxOf(bounds.outWidth, bounds.outHeight) / (sample * 2) >= maxEdge) sample *= 2
            val decoded = BitmapFactory.decodeByteArray(original, 0, original.size, BitmapFactory.Options().apply { inSampleSize = sample })
                ?: return@runCatching null
            val scale = (maxEdge.toFloat() / maxOf(decoded.width, decoded.height)).coerceAtMost(1f)
            val rotation = when (ExifInterface(ByteArrayInputStream(original)).getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL)) {
                ExifInterface.ORIENTATION_ROTATE_90 -> 90f
                ExifInterface.ORIENTATION_ROTATE_180 -> 180f
                ExifInterface.ORIENTATION_ROTATE_270 -> 270f
                else -> 0f
            }
            val matrix = Matrix().apply { postScale(scale, scale); postRotate(rotation) }
            val out = Bitmap.createBitmap(decoded, 0, 0, decoded.width, decoded.height, matrix, true)
            ByteArrayOutputStream().also { out.compress(Bitmap.CompressFormat.JPEG, (noteImageJpegQuality() * 100).toInt().coerceIn(1, 100), it) }.toByteArray()
        }.getOrNull()
    }
}
