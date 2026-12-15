package com.fugaif.imaslivedb.ui.songs

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.fugaif.imaslivedb.data.model.SongWithArtists
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.components.SongRow
import com.fugaif.imaslivedb.ui.components.SongRowMatch
import com.fugaif.imaslivedb.ui.designsystem.ImasRowDivider
import com.fugaif.imaslivedb.ui.designsystem.ImasSwipe
import com.fugaif.imaslivedb.ui.designsystem.ImasSwipeAction
import com.fugaif.imaslivedb.ui.designsystem.ImasSwipeKind
import com.fugaif.imaslivedb.ui.theme.AppPreferences
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasText
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.ui.theme.MasteryPalette
import com.fugaif.imaslivedb.ui.theme.MasteryScale

/**
 * 曲の行に出すマイマーク (担当が歌う・現地回収・習熟度)。iOS `SongRowMarks` と対。
 *
 * 楽曲タブの一覧と、シリーズ・アルバム・作家などで絞った一覧は同じ「曲の一覧」なので、
 * 行の印も同じものを出す。片方だけで集めると、開く場所によって行の情報が減って見える。
 */
data class SongRowMarks(
    val myPickSongIds: Set<String> = emptySet(),
    val collectedCounts: Map<String, Int> = emptyMap(),
    val masteryLevels: Map<String, UByte> = emptyMap(),
    val masteryScale: MasteryScale = MasteryScale.standard
) {
    companion object {
        suspend fun load(module: AppModule): SongRowMarks = SongRowMarks(
            myPickSongIds = module.songRepository.fetchSongIdsWithAnyArtist(module.userMarkRepository.pickedIdolIds()),
            collectedCounts = module.songRepository.fetchSongCollectedCounts(),
            masteryLevels = module.userMarkRepository.masteryLevels(),
            masteryScale = AppPreferences.masteryScale
        )
    }
}

/**
 * 曲の一覧の 1 行 (楽曲タブと絞り込み一覧で共通)。iOS の `songListRow()` + `masterySwipe` と対。
 *
 * 行を引いて習熟度を付ける (iOS `MasterySwipeActions` と同じ)。左に引くと段が並び、最上段が
 * 画面の端 (指の届く位置) に来る。右に引くと「未設定」に戻す。長押しのメニューは一覧に付けない
 * (スクロールの途中の指を長押しと取り違え、一覧を流す邪魔になるため)。
 *
 * [roles] は作家で絞ったときだけ渡す、その曲での役割 (作曲・編曲)。
 */
@Composable
fun SongListItem(
    item: SongWithArtists,
    marks: SongRowMarks,
    onSongClick: (String) -> Unit,
    onSetMastery: (songId: String, level: UByte) -> Unit,
    onAddToPlaylist: () -> Unit,
    tagVoteCount: Int? = null,
    searchMatch: SongRowMatch? = null,
    roles: String? = null
) {
    val scale = marks.masteryScale
    val levels = remember(scale) { (1..scale.steps.toInt()).map { it.toUByte() } }
    val song = item.song
    ImasSwipe(
        leading = listOf(
            ImasSwipeAction(kind = ImasSwipeKind.UNDO, title = "未設定") { onSetMastery(song.id, 0u) },
            ImasSwipeAction(kind = ImasSwipeKind.PLAYLIST, title = "プレイリスト") { onAddToPlaylist() }
        ),
        trailing = levels.map { level ->
            ImasSwipeAction(
                kind = ImasSwipeKind.MEMO,
                title = scale.swipeLabel(level),
                id = "mastery_$level",
                showsIcon = false,
                tint = MasteryPalette.fill(level, scale.steps)
            ) { onSetMastery(song.id, level) }
        },
        allowsFullSwipe = false
    ) {
        Column(
            Modifier
                .fillMaxWidth()
                .clickable { onSongClick(song.id) }
                .padding(horizontal = DS.Space.screen, vertical = DS.Space.gapTight)
        ) {
            SongRow(
                title = song.title, songId = song.id,
                artistNames = item.artistNames,
                singerLabel = song.singerLabel,
                unitName = song.unitName,
                artworkUrl = song.artworkUrl,
                previewUrl = song.previewUrl,
                appleMusicId = song.appleMusicId,
                brandId = song.brandId,
                releaseDate = song.releaseDate,
                isMyPick = marks.myPickSongIds.contains(song.id),
                collectedCount = marks.collectedCounts[song.id],
                masteryLevel = marks.masteryLevels[song.id] ?: 0u,
                masteryScale = scale,
                tagVoteCount = tagVoteCount,
                searchMatch = searchMatch,
                modifier = Modifier.fillMaxWidth()
            )
            // 役割は曲名の左端に揃える (ジャケ写と隙間のぶん字下げ。iOS の padding(.leading, 62) と同じ狙い)。
            roles?.let {
                ImasText(it, role = ImasTextRole.META, modifier = Modifier.padding(start = 52.dp, bottom = DS.Space.gap))
            }
        }
    }
    // 68dp = 画面の余白 + 行頭のジャケ写の幅ぶん (SongRow 自身の余白と揃える)。
    ImasRowDivider(inset = DS.sp5 + 52.dp)
}
