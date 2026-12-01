package com.fugaif.imaslivedb.data.model

import androidx.room.ColumnInfo
import androidx.room.Entity
import androidx.room.Index
import androidx.room.PrimaryKey

@Entity(
    tableName = "setlist_items",
    indices = [
        Index(name = "idx_setlist_items_show", value = ["show_id"]),
        Index(name = "idx_setlist_items_song", value = ["song_id"])
    ]
)
data class SetlistItem(
    @PrimaryKey
    @ColumnInfo(name = "id")
    val id: String,

    @ColumnInfo(name = "show_id")
    val showId: String,

    @ColumnInfo(name = "song_id")
    val songId: String,

    @ColumnInfo(name = "position")
    val position: Int,

    @ColumnInfo(name = "section")
    val section: String?,

    @ColumnInfo(name = "notes")
    val notes: String?,

    @ColumnInfo(name = "unit_name")
    val unitName: String?,

    /** 行の種類。null = 歌った披露、"playback" = DJ・BGM などの音源再生 (歌唱なし) (披露に数えない。規則はコア `SetlistItem::is_sung`)。 */
    @ColumnInfo(name = "kind")
    val kind: String? = null
)
