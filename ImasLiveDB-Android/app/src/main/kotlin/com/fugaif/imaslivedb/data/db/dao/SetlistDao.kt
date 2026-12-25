package com.fugaif.imaslivedb.data.db.dao

import com.fugaif.imaslivedb.data.core.withDisplayNames
import androidx.room.Dao
import androidx.room.Insert
import androidx.room.OnConflictStrategy
import androidx.room.Query
import com.fugaif.imaslivedb.data.model.AllPerformerRow
import com.fugaif.imaslivedb.data.model.SetlistItem
import com.fugaif.imaslivedb.data.model.SetlistPerformer
import com.fugaif.imaslivedb.data.model.SetlistRow

@Dao
interface SetlistDao {

    @Query("""
        SELECT si.id, si.position, si.section, si.notes, si.unit_name, si.kind,
               s.id AS song_id, s.title AS song_title, s.apple_music_id,
               s.artwork_url, s.preview_url, s.brand_id AS song_brand_id
        FROM setlist_items si
        JOIN songs s ON si.song_id = s.id
        WHERE si.show_id = :showId
        ORDER BY si.position
    """)
    suspend fun masterSetlist(showId: String): List<SetlistRow>

    /** 表示言語の名前にして返す。書き戻す画面では [masterSetlist] を使う。 */
    suspend fun fetchSetlist(showId: String): List<SetlistRow> = masterSetlist(showId).withDisplayNames()

    @Query("""
        SELECT sp.setlist_item_id AS setlist_item_id,
               i.id AS cast_id, i.name AS name, i.color AS idol_color, i.name AS idol_name, i.id AS idol_id
        FROM setlist_items si
        JOIN setlist_performers sp ON si.id = sp.setlist_item_id
        JOIN idols i ON sp.idol_id = i.id
        WHERE si.show_id = :showId
    """)
    suspend fun masterAllPerformers(showId: String): List<AllPerformerRow>

    /** 表示言語の名前にして返す。書き戻す画面では [masterAllPerformers] を使う。 */
    suspend fun fetchAllPerformers(showId: String): List<AllPerformerRow> = masterAllPerformers(showId).withDisplayNames()

    // --- オープン編集 (セトリ編集) のローカル楽観反映用書き込み ---

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun upsertItems(items: List<SetlistItem>)

    @Query("DELETE FROM setlist_items WHERE id IN (:ids)")
    suspend fun deleteItems(ids: List<String>)

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun upsertPerformers(performers: List<SetlistPerformer>)

    @Query("DELETE FROM setlist_performers WHERE setlist_item_id = :setlistItemId AND idol_id = :idolId")
    suspend fun deletePerformer(setlistItemId: String, idolId: String)
}
