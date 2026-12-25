package com.fugaif.imaslivedb.ui.produce

import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.ui.theme.ImasText
import android.app.Application
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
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
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.compose.viewModel
import com.fugaif.imaslivedb.data.model.Song
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.components.ImasSongRow
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasListSummary
import com.fugaif.imaslivedb.ui.designsystem.ImasLoadingState
import com.fugaif.imaslivedb.ui.designsystem.ImasRowDensity
import com.fugaif.imaslivedb.ui.designsystem.ImasRowPosition
import com.fugaif.imaslivedb.ui.designsystem.LocalImasRowPosition
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

/**
 * 「回収した楽曲」一覧。参加マークの付いたライブのセトリから自動判定した曲だけを並べる
 * (iOS の `FilteredSongsView(criterion: .songIds(collected, title: "回収した楽曲"))` にあたる)。
 *
 * 絞り込み一覧 (FilteredSongs) に相乗りしていないのは、あちらの条件が「CDシリーズ」
 * 「リリース年」のような**マスタ由来の条件**で、id の集合を経路に載せる形を持たないため。
 * 回収済みは端末ローカルのマークから毎回導出するので、条件を URL に焼けない。
 *
 * 行は曲一覧と同じ [ImasSongRow] (`ui.components` の共有アダプタ) を使う —
 * 「同じものは同じ見た目」でないと別のリストに見える。件数が伸びうるので LazyColumn のまま
 * ([ImasCardList] は非遅延) にし、行の上線だけ [LocalImasRowPosition] で手動管理する。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun CollectedSongsScreen(
    onBack: () -> Unit,
    onSongClick: (String) -> Unit,
    viewModel: CollectedSongsViewModel = viewModel(
        factory = CollectedSongsViewModel.Factory(LocalContext.current.applicationContext as Application)
    )
) {
    val state by viewModel.uiState.collectAsState()

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(L10n.Produce.collectedSongs.resolve(), fontWeight = FontWeight.Bold) },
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
                state.songs.isEmpty() -> ImasEmptyState(
                    icon = Icons.Filled.MusicNote,
                    title = L10n.Produce.collectedEmptyTitle.resolve(),
                    message = L10n.Produce.collectedEmptyMessage.resolve()
                )
                else -> LazyColumn(Modifier.fillMaxSize()) {
                    item(key = "count") {
                        ImasListSummary<Unit>(count = state.songs.size, unit = L10n.Articles.glossaryTabSong.resolve())
                    }
                    itemsIndexed(state.songs, key = { _, song -> song.id }) { index, song ->
                        CompositionLocalProvider(
                            LocalImasRowPosition provides
                                if (index == 0) ImasRowPosition.FIRST else ImasRowPosition.FOLLOWING
                        ) {
                            ImasSongRow(
                                song = song,
                                showsBrandBar = true,
                                density = ImasRowDensity.COMPACT,
                                onClick = { onSongClick(song.id) }
                            ) {
                                // 配信日 (前の Android と同じく下段に)。
                                song.releaseDate?.takeIf { it.isNotEmpty() }?.let { ImasText(it, ImasTextRole.META) }
                            }
                        }
                    }
                }
            }
        }
    }
}

data class CollectedSongsUiState(
    val songs: List<Song> = emptyList(),
    val isLoading: Boolean = true
)

class CollectedSongsViewModel(app: Application) : AndroidViewModel(app) {

    private val module = AppModule.from(app)

    private val _uiState = MutableStateFlow(CollectedSongsUiState())
    val uiState: StateFlow<CollectedSongsUiState> = _uiState.asStateFlow()

    init {
        viewModelScope.launch {
            // 回収済みの判定 (どの参加形態を数えるか・リアルライブか) はコア。
            // ここで参加形態を見て絞り直すと、設定「配信も回収に含める」と食い違う。
            // 一覧は原曲単位 (ver 違いは原曲にまとめる。プロデュースの「回収」の数と同じ)。
            val ids = module.statsRepository.fetchCollectedOriginalSongIds(module.songRepository.fetchCollectedSongIds())
            val songs = module.songRepository.fetchSongsByIds(ids)
                .sortedBy { it.title }
            _uiState.value = CollectedSongsUiState(songs = songs, isLoading = false)
        }
    }

    class Factory(private val app: Application) : ViewModelProvider.Factory {
        @Suppress("UNCHECKED_CAST")
        override fun <T : ViewModel> create(modelClass: Class<T>): T =
            CollectedSongsViewModel(app) as T
    }
}
