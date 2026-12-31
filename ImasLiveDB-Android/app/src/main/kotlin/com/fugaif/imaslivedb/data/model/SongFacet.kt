package com.fugaif.imaslivedb.data.model

import androidx.room.ColumnInfo
import androidx.room.Entity
import androidx.room.Index
import androidx.room.PrimaryKey

/**
 * 曲の項目 1 値 (`song_facets`。周年・テーマソング・アニメ・収録ゲーム・タイアップ…)。iOS `SongFacetRecord`。
 *
 * 1 項目 1 値につき 1 行。同じ曲の同じ項目に複数の値があり得る (収録ゲームなど)。
 * 項目の定義 (キーと見出し) も検索での使い方も共有コア (`imas-core` `domain/song_facets.rs`) が
 * 決める。この型は Room へ保存するだけの器。
 *
 * FK は宣言しない (他のマスタ表と揃えてあり、親 (Song) が後から届く差分同期で子行が
 * 1 件ずつ落ちるのを避けるため)。
 */
@Entity(
    tableName = "song_facets",
    indices = [Index(name = "idx_song_facets_song", value = ["song_id", "facet"])]
)
data class SongFacet(
    @PrimaryKey
    @ColumnInfo(name = "id")
    val id: String,

    @ColumnInfo(name = "song_id")
    val songId: String,

    @ColumnInfo(name = "facet")
    val facet: String,

    @ColumnInfo(name = "value")
    val value: String,

    /** その事実の日 (`YYYY-MM-DD` / `YYYY-MM` / `YYYY`)。分からなければ null。 */
    @ColumnInfo(name = "date")
    val date: String? = null,

    /** `official` (公式で確かめた) / `reference` (二次情報)。 */
    @ColumnInfo(name = "origin", defaultValue = "'official'")
    val origin: String = "official",

    @ColumnInfo(name = "source_url")
    val sourceUrl: String? = null,

    @ColumnInfo(name = "source_note")
    val sourceNote: String? = null,

    @ColumnInfo(name = "sort_order", defaultValue = "0")
    val sortOrder: Long = 0
)
