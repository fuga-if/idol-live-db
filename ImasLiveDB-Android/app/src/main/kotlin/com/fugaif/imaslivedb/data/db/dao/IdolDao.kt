package com.fugaif.imaslivedb.data.db.dao

import com.fugaif.imaslivedb.data.core.withDisplayNames
import androidx.room.Dao
import androidx.room.Query
import com.fugaif.imaslivedb.data.model.Idol

@Dao
interface IdolDao {

    @Query("SELECT * FROM idols WHERE id = :id LIMIT 1")
    suspend fun masterIdol(id: String): Idol?

    /** 表示言語の名前にして返す。書き戻す画面では [masterIdol] を使う。 */
    suspend fun fetchIdol(id: String): Idol? = masterIdol(id)?.let { listOf(it).withDisplayNames().first() }

    /** タグが似ているアイドルの解決用。N+1を避けてIN句で一括取得する (SongDao.fetchSongsByIds と同型)。 */
    @Query("SELECT * FROM idols WHERE id IN (:ids)")
    suspend fun masterIdolsByIds(ids: List<String>): List<Idol>

    /** 表示言語の名前にして返す。書き戻す画面では [masterIdolsByIds] を使う。 */
    suspend fun fetchIdolsByIds(ids: List<String>): List<Idol> = masterIdolsByIds(ids).withDisplayNames()

    @Query("SELECT COUNT(*) FROM idols")
    suspend fun fetchIdolCount(): Int
}
