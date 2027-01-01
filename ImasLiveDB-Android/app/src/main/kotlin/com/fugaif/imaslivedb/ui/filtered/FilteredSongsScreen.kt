package com.fugaif.imaslivedb.ui.filtered

import android.app.Application
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.MusicNote
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.components.SongRow
import com.fugaif.imaslivedb.ui.designsystem.ImasListSummary
import com.fugaif.imaslivedb.ui.designsystem.ImasLoadingState
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasText
import com.fugaif.imaslivedb.ui.theme.ImasTextRole

/**
 * 絞り込んだ楽曲一覧 (iOS `FilteredSongsView` の移植)。
 *
 * CDシリーズ / シリーズ / リリース年 / ブランド / 曲タイプ / クリエイターの 6 通りを 1 画面で扱う。
 * 行は曲一覧と同じ [SongRow] を使い回す — 「同じものは同じ見た目」でないと、絞り込んだ先が
 * 別のリストに見えてしまう。クリエイター絞り込みのときだけ、行の下に役割 (作曲・編曲) を足す。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun FilteredSongsScreen(
    kind: String,
    value: String,
    onBack: () -> Unit,
    onSongClick: (String) -> Unit,
    // ViewModel は遷移エントリ単位で持たれるので、同じ画面を条件違いで積んでも別インスタンスになる。
    viewModel: FilteredSongsViewModel = viewModel(
        key = "$kind/$value",
        factory = FilteredSongsViewModel.Factory(
            LocalContext.current.applicationContext as Application, kind, value
        )
    )
) {
    val state by viewModel.uiState.collectAsState()

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(state.title, maxLines = 1, overflow = TextOverflow.Ellipsis) },
                navigationIcon = {
                    IconButton(onClick = onBack) {
                        Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = L10n.Common.actionBack.resolve())
                    }
                }
            )
        }
    ) { padding ->
        Box(Modifier.fillMaxSize().padding(padding)) {
            when {
                state.isLoading -> ImasLoadingState()
                state.songs.isEmpty() -> FilteredEmptyState(Icons.Filled.MusicNote, L10n.Components.filteredNoSongs.resolve())
                else -> LazyColumn(Modifier.fillMaxSize()) {
                    item(key = "count") { ImasListSummary<Nothing>(count = state.songs.size, unit = L10n.Songs.song.resolve()) }
                    items(state.songs, key = { it.song.id }) { item ->
                        val song = item.song
                        Column {
                            SongRow(
                                title = song.title, songId = song.id,
                                artistNames = item.artistNames,
                                unitName = song.unitName,
                                artworkUrl = song.artworkUrl,
                                previewUrl = song.previewUrl,
                                appleMusicId = song.appleMusicId,
                                brandId = song.brandId,
                                releaseDate = song.releaseDate,
                                modifier = Modifier.fillMaxWidth()
                                    .clickable { onSongClick(song.id) }
                                    .padding(horizontal = DS.Space.screen, vertical = DS.Space.gapTight)
                            )
                            // 役割はクリエイター絞り込みのときだけ付く。ジャケ写のぶん字下げして
                            // 曲名の左端に揃える (iOS の padding(.leading, 62) と同じ狙い)。
                            state.rolesBySongId[song.id]?.let { roles ->
                                ImasText(
                                    roles,
                                    role = ImasTextRole.META,
                                    modifier = Modifier.padding(start = 68.dp, bottom = DS.Space.gap)
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}
