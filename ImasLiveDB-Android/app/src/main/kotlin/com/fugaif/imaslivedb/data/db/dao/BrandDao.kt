package com.fugaif.imaslivedb.data.db.dao

import com.fugaif.imaslivedb.data.core.withDisplayNames
import androidx.room.Dao
import androidx.room.Query
import com.fugaif.imaslivedb.data.model.Brand

@Dao
interface BrandDao {

    @Query("SELECT * FROM brands ORDER BY sort_order")
    suspend fun masterBrands(): List<Brand>

    /** 表示言語の名前にして返す。書き戻す画面では [masterBrands] を使う。 */
    suspend fun fetchBrands(): List<Brand> = masterBrands().withDisplayNames()
}
