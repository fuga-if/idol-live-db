package com.fugaif.imaslivedb.data.db.dao

import com.fugaif.imaslivedb.data.core.withDisplayNames
import androidx.room.Dao
import androidx.room.Query
import androidx.room.RawQuery
import androidx.sqlite.db.SupportSQLiteQuery
import com.fugaif.imaslivedb.data.model.Idol
import com.fugaif.imaslivedb.data.model.Song

@Dao
interface SongDao {

    @Query("SELECT * FROM songs WHERE id = :id LIMIT 1")
    suspend fun masterSong(id: String): Song?

    /** 表示言語の名前にして返す。書き戻す画面では [masterSong] を使う。 */
    suspend fun fetchSong(id: String): Song? = masterSong(id)?.let { listOf(it).withDisplayNames().first() }

    @Query("SELECT * FROM songs WHERE id IN (:ids)")
    suspend fun masterSongsByIds(ids: List<String>): List<Song>

    /** 表示言語の名前にして返す。書き戻す画面では [masterSongsByIds] を使う。 */
    suspend fun fetchSongsByIds(ids: List<String>): List<Song> = masterSongsByIds(ids).withDisplayNames()

    /**
     * スナップショット (共有コア) が返した idol id 列を Idol 実体へ引き直すための一括取得。
     * 並びはコアが返した id 列が正なので、呼び出し側 (SongRepository) で並べ直す。
     */
    @Query("SELECT * FROM idols WHERE id IN (:ids)")
    suspend fun masterIdolsByIds(ids: List<String>): List<Idol>

    /** 表示言語の名前にして返す。書き戻す画面では [masterIdolsByIds] を使う。 */
    suspend fun fetchIdolsByIds(ids: List<String>): List<Idol> = masterIdolsByIds(ids).withDisplayNames()

    @RawQuery
    suspend fun fetchSongsRaw(query: SupportSQLiteQuery): List<Song>
}
