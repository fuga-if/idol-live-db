package com.fugaif.imaslivedb.data.db.dao

import com.fugaif.imaslivedb.data.model.Event
import com.fugaif.imaslivedb.data.core.withDisplayNames
import androidx.room.Dao
import androidx.room.Query
import com.fugaif.imaslivedb.data.model.Show

@Dao
interface ShowDao {

    /**
     * 公演実体の一括取得。スナップショット経路が返す「表示順の show_id 列」を
     * Room の [Show] へ引き直す (hydration) ために使う。並びは呼び出し側が id 列で戻す。
     */
    @Query("SELECT * FROM shows WHERE id IN (:ids)")
    suspend fun masterShowsByIds(ids: List<String>): List<Show>

    /** 表示言語の名前にして返す。書き戻す画面では [masterShowsByIds] を使う。 */
    suspend fun fetchShowsByIds(ids: List<String>): List<Show> = masterShowsByIds(ids).withDisplayNames()

    /** ライブの DB の行。名前を直す画面が、表示言語の名前で書き戻さないために読む。 */
    @Query("SELECT * FROM events WHERE id = :id LIMIT 1")
    suspend fun masterEvent(id: String): Event?

    @Query("SELECT COUNT(*) FROM shows")
    suspend fun fetchShowCount(): Int
}
