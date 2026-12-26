package com.fugaif.imaslivedb.ui.tags

import android.content.Context
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.fugaif.imaslivedb.data.community.CommunityApi
import com.fugaif.imaslivedb.data.model.Song
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.text
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import uniffi.imas_core.TagTargetKind

data class TagSongRankRow(val songId: String, val voteCount: Int, val song: Song?)

data class TagDetailUiState(
    val isLoading: Boolean = true,
    val tag: CommunityApi.CommunityTag? = null,
    val songs: List<TagSongRankRow> = emptyList(),
    val reportSubmitted: Boolean = false,
    val reportError: String? = null
)

/** タグ詳細。iOS TagDetailView の移植 (説明 + 付いた曲ランキング + 編集/履歴/通報)。 */
class TagDetailViewModel : ViewModel() {

    private val _uiState = MutableStateFlow(TagDetailUiState())
    val uiState: StateFlow<TagDetailUiState> = _uiState.asStateFlow()

    private var api: CommunityApi? = null
    private var appModule: AppModule? = null
    private var tagId: String? = null

    /** タグ詳細から探して付ける (iOS `TagAttachModel`)。付けた直後は読み直さずに自分の票を足し引きする
     *  (詳細の応答は数分キャッシュされるので、読み直すと付けたものが出てこない)。 */
    val attacher = TagAttacher(
        TagTargetKind.SONG,
        attachOne = { id ->
            val a = api
            val t = tagId
            if (a == null || t == null) null else a.applySongTags(id, listOf(t))?.contains(t)
        },
        detachOne = { id ->
            val a = api
            val t = tagId
            a != null && t != null && a.removeTag(id, t)
        },
    )

    fun attach(ids: List<String>) {
        viewModelScope.launch {
            val added = attacher.attach(ids)
            if (added.isNotEmpty()) applyVotes(added, emptyList())
        }
    }

    fun undoAttach() {
        viewModelScope.launch {
            val removed = attacher.undo()
            if (removed.isNotEmpty()) applyVotes(emptyList(), removed)
        }
    }

    private suspend fun applyVotes(added: List<String>, removed: List<String>) {
        val module = appModule ?: return
        val rows = _uiState.value.songs
        val next = rows.withVotes(added, removed, { it.songId }, { it.voteCount })
        val known = rows.associateBy { it.songId }
        val missing = next.map { it.targetId }.filter { known[it]?.song == null }
        val fetched = if (missing.isEmpty()) emptyMap() else module.songRepository.fetchSongsByIds(missing).associateBy { it.id }
        _uiState.value = _uiState.value.copy(
            songs = next.map { TagSongRankRow(it.targetId, it.voteCount.toInt(), known[it.targetId]?.song ?: fetched[it.targetId]) }
        )
    }

    fun load(context: Context, tagId: String) {
        this.tagId = tagId
        val module = AppModule.from(context)
        appModule = module
        api = module.communityApi
        viewModelScope.launch { reload() }
    }

    private suspend fun reload() {
        val id = tagId ?: return
        val a = api ?: return
        val module = appModule ?: return
        _uiState.value = _uiState.value.copy(isLoading = true)
        val detail = runCatching { a.tagDetail(id) }.getOrNull()
        if (detail == null) {
            _uiState.value = _uiState.value.copy(isLoading = false)
            return
        }
        val songs = module.songRepository.fetchSongsByIds(detail.songs.map { it.songId })
        val songsById = songs.associateBy { it.id }
        val songRows = detail.songs.map { TagSongRankRow(it.songId, it.voteCount, songsById[it.songId]) }
        _uiState.value = _uiState.value.copy(isLoading = false, tag = detail.tag, songs = songRows)
    }

    fun onTagUpdated(tag: CommunityApi.CommunityTag) {
        _uiState.value = _uiState.value.copy(tag = tag)
    }

    fun reportTag(reason: String? = null) {
        val id = tagId ?: return
        val a = api ?: return
        viewModelScope.launch {
            val ok = runCatching { a.reportTag(id, reason) }.getOrDefault(false)
            _uiState.value = if (ok) {
                _uiState.value.copy(reportSubmitted = true, reportError = null)
            } else {
                _uiState.value.copy(reportError = L10n.Tags.reportErrorFailed.text())
            }
        }
    }

    fun clearReportState() {
        _uiState.value = _uiState.value.copy(reportSubmitted = false, reportError = null)
    }
}
