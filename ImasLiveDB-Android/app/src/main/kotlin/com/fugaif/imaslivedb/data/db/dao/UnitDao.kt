package com.fugaif.imaslivedb.data.db.dao

import com.fugaif.imaslivedb.data.core.withDisplayNames
import androidx.room.Dao
import androidx.room.Query
import com.fugaif.imaslivedb.data.model.ImasUnit

@Dao
interface UnitDao {

    /** 全ユニットの DB の行 (iOS `fetchAllUnits` と同じ)。画像の一括インポートの名前解決に使う。 */
    @Query("SELECT * FROM units ORDER BY brand_id, name")
    suspend fun masterUnits(): List<ImasUnit>

    /** タグが似ているユニット表示用。N+1を避けてIN句で一括取得する (IdolDao.fetchIdolsByIds と同型)。 */
    @Query("SELECT * FROM units WHERE id IN (:ids)")
    suspend fun masterUnitsByIds(ids: List<String>): List<ImasUnit>

    /** 表示言語の名前にして返す。書き戻す画面では [masterUnitsByIds] を使う。 */
    suspend fun fetchUnitsByIds(ids: List<String>): List<ImasUnit> = masterUnitsByIds(ids).withDisplayNames()
}
