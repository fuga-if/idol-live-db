package com.fugaif.imaslivedb.ui.filtered

import android.app.Application
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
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
import androidx.lifecycle.viewmodel.compose.viewModel
import com.fugaif.imaslivedb.data.model.Song
import com.fugaif.imaslivedb.ui.designsystem.ReadableWidth
import com.fugaif.imaslivedb.ui.playlists.AddToPlaylistSheet
import com.fugaif.imaslivedb.ui.songs.SongListItem
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.window.Dialog
import com.fugaif.imaslivedb.ui.designsystem.ImasListSummary
import com.fugaif.imaslivedb.ui.designsystem.ImasLoadingState

/**
 * 絞り込んだ楽曲一覧 (iOS `FilteredSongsView` の移植)。
 *
 * CDシリーズ / シリーズ / リリース年 / ブランド / 曲タイプ / クリエイターの 6 通りを 1 画面で扱う。
 * 行は曲一覧と同じ [SongListItem] を使い回す — 「同じものは同じ見た目」でないと、絞り込んだ先が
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
    var playlistTarget by remember { mutableStateOf<Song?>(null) }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(state.title, maxLines = 1, overflow = TextOverflow.Ellipsis) },
                navigationIcon = {
                    IconButton(onClick = onBack) {
                        Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "戻る")
                    }
                }
            )
        }
    ) { padding ->
        Box(Modifier.fillMaxSize().padding(padding)) {
            when {
                state.isLoading -> ImasLoadingState()
                state.songs.isEmpty() -> FilteredEmptyState(Icons.Filled.MusicNote, "楽曲が見つかりません")
                // 楽曲タブの一覧と同じ組み方 (行・区切り線・印・引いて習熟度・広い画面の本文幅)。
                else -> ReadableWidth { readable ->
                    LazyColumn(Modifier.fillMaxSize(), contentPadding = readable) {
                        item(key = "count") { ImasListSummary<Nothing>(count = state.songs.size, unit = "曲") }
                        items(state.songs, key = { it.song.id }) { item ->
                            SongListItem(
                                item = item,
                                marks = state.marks,
                                onSongClick = onSongClick,
                                onSetMastery = viewModel::setMastery,
                                onAddToPlaylist = { playlistTarget = item.song },
                                roles = state.rolesBySongId[item.song.id]
                            )
                        }
                    }
                }
            }
        }
    }
    playlistTarget?.let { song ->
        Dialog(onDismissRequest = { playlistTarget = null }) {
            AddToPlaylistSheet(song = song, onDismiss = { playlistTarget = null })
        }
    }
}
