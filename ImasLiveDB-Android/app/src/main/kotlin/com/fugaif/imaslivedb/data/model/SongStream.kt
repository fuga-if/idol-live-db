package com.fugaif.imaslivedb.data.model

import androidx.room.ColumnInfo
import androidx.room.Entity
import androidx.room.Index

/**
 * 曲がサブスク・ストアで聴ける (買える) かの記録 1 行 (`song_streams`)。iOS `SongStreamRecord`。
 *
 * 行が無いのは未確認。曲の詳細の「サブスク」の行と購入リンク、曲の絞り込みはコア
 * (`imas-core` `domain/song_streams.rs`) が決める。この型は Room へ保存するだけの器。
 * 主キーは (service, song_id) の順 (recordName `song_streams-<service>-<song_id>` を前から割るため)。
 */
@Entity(
    tableName = "song_streams",
    primaryKeys = ["service", "song_id"],
    indices = [Index(value = ["song_id"], name = "idx_song_streams_song")]
)
data class SongStream(
    @ColumnInfo(name = "song_id")
    val songId: String,

    /** `apple_music` / `itunes` / `spotify` / `youtube_music` / `amazon_music` / `line_music`。 */
    @ColumnInfo(name = "service")
    val service: String,

    @ColumnInfo(name = "service_id")
    val serviceId: String? = null,

    /** 1 = 聴ける (`itunes` は買える) / 0 = 無い。 */
    @ColumnInfo(name = "available")
    val available: Boolean,

    /** 確かめた日 (`YYYY-MM-DD`)。 */
    @ColumnInfo(name = "checked_at")
    val checkedAt: String
)
