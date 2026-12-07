package com.fugaif.imaslivedb.data.model

import androidx.room.ColumnInfo
import androidx.room.Entity
import androidx.room.PrimaryKey
import uniffi.imas_core.brandStampText

@Entity(tableName = "brands")
data class Brand(
    @PrimaryKey
    @ColumnInfo(name = "id")
    val id: String,

    @ColumnInfo(name = "name")
    val name: String,

    @ColumnInfo(name = "short_name")
    val shortName: String,

    @ColumnInfo(name = "color")
    val color: String?,

    @ColumnInfo(name = "sort_order")
    val sortOrder: Int
)

/**
 * 判子の中に出す字 (「765」「デレ」「シャニ」等。iOS `Brand.iconText`)。
 * 公式ロゴは版権上使えないので、ブランドの色の輪にこの字を載せる。規則はコア。
 */
val Brand.iconText: String
    get() = brandStampText(id, shortName)
