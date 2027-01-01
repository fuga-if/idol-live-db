package com.fugaif.imaslivedb.data.model

import com.fugaif.imaslivedb.i18n.PerLanguage
import uniffi.imas_core.Vocabulary
import uniffi.imas_core.VocabularyTerm
import uniffi.imas_core.songTypeTerm
import uniffi.imas_core.vocabulary

/**
 * 画面に出す語 (曲種別・催しの種別と性格・参加形態・チケットの日付・タグのカテゴリ)。
 *
 * 語はコア (imas-core `vocabulary`) が持つ。ここは表示言語ごとに 1 回だけ引いて、生値 → 語を引く口を
 * 並べるだけ (行ごとに FFI を呼ばない)。並びは選択肢に出す並び。iOS `Vocab` と同じ。
 */
object Vocab {
    private val tableByLanguage = PerLanguage { vocabulary() }
    val table: Vocabulary get() = tableByLanguage.value

    /** 曲種別の語の覚え書き (生値 → 語。知らない値も「無い」として覚える)。 */
    private val songTypesByLanguage = PerLanguage { HashMap<String, VocabularyTerm?>() }

    /**
     * 曲種別。知らない値は null (出さない)。古い値 (`group` / `original` / `unknown`) の読み方は
     * コアの `songTypeTerm` が決める。生値の種類は数個なので、値ごとに 1 回だけ引いて覚える。
     */
    fun songType(raw: String?): VocabularyTerm? {
        if (raw == null) return null
        val songTypes = songTypesByLanguage.value
        return synchronized(songTypes) { songTypes.getOrPut(raw) { songTypeTerm(raw) } }
    }

    fun eventKind(raw: String): VocabularyTerm? = table.eventKinds.firstOrNull { it.value == raw }
    fun eventType(raw: String): VocabularyTerm? = table.eventTypes.firstOrNull { it.value == raw }
    fun attendanceType(raw: String): VocabularyTerm? = table.attendanceTypes.firstOrNull { it.value == raw }

    /** チケットの日付の語。`column` は events の列名 (`ticket_deadline` 等)。廃止列の表示にだけ残る。 */
    fun ticketDate(column: String): VocabularyTerm? = table.ticketDates.firstOrNull { it.value == column }

    /** チケット受付の種別 (抽選 / 先着 / リセール / 当日券)。編集フォームの選択肢に使う。 */
    fun ticketSaleKind(raw: String): VocabularyTerm? = table.ticketSaleKinds.firstOrNull { it.value == raw }

    /** チケット受付の段階 (受付前 / 受付中 / 結果待ち / 終了)。 */
    fun ticketSaleStage(raw: String): VocabularyTerm? = table.ticketSaleStages.firstOrNull { it.value == raw }
}
