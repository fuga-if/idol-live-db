package com.fugaif.imaslivedb.ui.edit

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.fugaif.imaslivedb.data.auth.AuthService
import com.fugaif.imaslivedb.data.auth.shouldPromptLogin
import com.fugaif.imaslivedb.data.edit.EditApi
import com.fugaif.imaslivedb.data.edit.friendlyMessage
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.text
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

data class RecentEditsUiState(
    val entries: List<EditApi.EditFeedEntry> = emptyList(),
    val recordTitles: Map<Int, String> = emptyMap(),
    /** batchId -> (gooded, count) の楽観更新オーバーレイ。未操作の行はここに無く entry の値をそのまま使う。 */
    val goodOverrides: Map<Int, Pair<Boolean, Int>> = emptyMap(),
    val page: Int = 1,
    val hasMore: Boolean = true,
    val isLoading: Boolean = false,
    val isLoadingMore: Boolean = false,
    val errorMessage: String? = null,
    val mineOnly: Boolean = false,
    val showLoginPrompt: Boolean = false,
    /** revert 実行中の batchId (二度押し防止 + スピナー表示)。 */
    val revertingId: Int? = null,
    /** 楽観的に revert 済みへ倒した batchId 群 (サーバ反映成功で確定。iOS `MyEditsView.locallyReverted` の移植)。 */
    val locallyReverted: Set<Int> = emptySet()
)

/**
 * 「最近の編集」フィード (`GET /edits` / `GET /me/edits`) + Good トグルの ViewModel。
 * iOS `RecentEditsView` の状態管理を移植。
 */
class RecentEditsViewModel(app: Application) : AndroidViewModel(app) {
    private val editApi = AppModule.from(app).editApi
    private val editFeedRepository = AppModule.from(app).editFeedRepository
    private val authService: AuthService = AppModule.from(app).authService

    private val _uiState = MutableStateFlow(RecentEditsUiState())
    val uiState: StateFlow<RecentEditsUiState> = _uiState.asStateFlow()

    private val limit = 20

    init {
        viewModelScope.launch { reload() }
    }

    fun setMineOnly(mine: Boolean) {
        if (_uiState.value.mineOnly == mine) return
        _uiState.value = _uiState.value.copy(mineOnly = mine)
        viewModelScope.launch { reload() }
    }

    fun refresh() {
        viewModelScope.launch { reload() }
    }

    private suspend fun reload() {
        val mine = _uiState.value.mineOnly
        _uiState.value = _uiState.value.copy(isLoading = true, errorMessage = null)
        try {
            val page = editApi.fetchEdits(page = 1, limit = limit, mine = mine)
            val titles = resolveTitles(page.items)
            _uiState.value = _uiState.value.copy(
                entries = page.items,
                recordTitles = titles,
                goodOverrides = emptyMap(),
                page = 1,
                hasMore = page.items.size >= limit,
                isLoading = false
            )
        } catch (e: Exception) {
            _uiState.value = _uiState.value.copy(isLoading = false, errorMessage = errorText(e))
        }
    }

    fun loadMore() {
        val state = _uiState.value
        if (!state.hasMore || state.isLoadingMore || state.isLoading) return
        viewModelScope.launch {
            _uiState.value = _uiState.value.copy(isLoadingMore = true)
            try {
                // 全件が既出のページ (fresh が空) でも次がある限り進める。一覧が変わらないと末尾の
                // 読み込みが再発火せず、無限スクロールが詰まる (iOS と同じループ)。
                while (true) {
                    val current = _uiState.value
                    val next = current.page + 1
                    val page = editApi.fetchEdits(page = next, limit = limit, mine = current.mineOnly)
                    val existingIds = current.entries.map { it.batchId }.toSet()
                    val fresh = page.items.filter { it.batchId !in existingIds }
                    val newTitles = resolveTitles(fresh)
                    // 「もう次が無い」は重複を除く前の受信件数で決める。
                    val more = page.items.size >= limit
                    _uiState.value = _uiState.value.copy(
                        entries = current.entries + fresh,
                        recordTitles = current.recordTitles + newTitles,
                        page = next,
                        hasMore = more
                    )
                    if (fresh.isNotEmpty() || !more) break
                }
                _uiState.value = _uiState.value.copy(isLoadingMore = false)
            } catch (e: Exception) {
                // 一過性の失敗でページ送りを止めない (hasMore は触らず、知らせて再試行の余地を残す)。
                _uiState.value = _uiState.value.copy(isLoadingMore = false, errorMessage = errorText(e))
            }
        }
    }

    /** 現在の (gooded, count) を返す (楽観更新オーバーレイ優先)。 */
    fun goodState(entry: EditApi.EditFeedEntry): Pair<Boolean, Int> =
        _uiState.value.goodOverrides[entry.batchId] ?: (entry.hasUserGood to entry.goodCount)

    fun toggleGood(entry: EditApi.EditFeedEntry) {
        // Good は編集ではないので BAN を見ない (iOS `RecentEditsView.toggleGood` と同じ)。
        // 未ログイン誘導を出すかの判定だけコアに委ねる。
        if (authService.state.value.shouldPromptLogin) {
            _uiState.value = _uiState.value.copy(showLoginPrompt = true)
            return
        }
        if (entry.isOwnEdit) return

        val current = goodState(entry)
        val newGooded = !current.first
        val newCount = (current.second + if (newGooded) 1 else -1).coerceAtLeast(0)
        _uiState.value = _uiState.value.copy(
            goodOverrides = _uiState.value.goodOverrides + (entry.batchId to (newGooded to newCount))
        )
        viewModelScope.launch {
            try {
                val result = if (newGooded) editApi.good(entry.batchId) else editApi.ungood(entry.batchId)
                _uiState.value = _uiState.value.copy(
                    goodOverrides = _uiState.value.goodOverrides + (entry.batchId to (result.gooded to result.goodCount))
                )
            } catch (e: Exception) {
                // ロールバック。
                _uiState.value = _uiState.value.copy(
                    goodOverrides = _uiState.value.goodOverrides + (entry.batchId to current)
                )
                if (e is EditApi.ApiException.NotAuthorized) {
                    _uiState.value = _uiState.value.copy(showLoginPrompt = true)
                } else {
                    _uiState.value = _uiState.value.copy(errorMessage = errorText(e))
                }
            }
        }
    }

    /** 現在の revert 済み状態 (サーバ値 or 楽観オーバーレイ)。iOS `MyEditsView.isReverted` の移植。 */
    fun isReverted(entry: EditApi.EditFeedEntry): Boolean =
        entry.reverted || entry.batchId in _uiState.value.locallyReverted

    /** 自分の編集 batch を巻き戻す。iOS `MyEditsView.revert` の移植。 */
    fun revert(entry: EditApi.EditFeedEntry) {
        if (_uiState.value.revertingId != null) return
        _uiState.value = _uiState.value.copy(revertingId = entry.batchId)
        viewModelScope.launch {
            try {
                when (editApi.revertBatch(entry.batchId)) {
                    EditApi.RevertOutcome.REVERTED, EditApi.RevertOutcome.ALREADY_REVERTED ->
                        _uiState.value = _uiState.value.copy(
                            locallyReverted = _uiState.value.locallyReverted + entry.batchId
                        )
                    EditApi.RevertOutcome.SKIPPED_CONFLICT ->
                        _uiState.value = _uiState.value.copy(
                            errorMessage = L10n.Mypage.editsRevertConflict.text()
                        )
                    else -> {}
                }
            } catch (e: EditApi.ApiException) {
                _uiState.value = _uiState.value.copy(errorMessage = e.friendlyMessage())
                if (e is EditApi.ApiException.NotAuthorized) {
                    _uiState.value = _uiState.value.copy(showLoginPrompt = true)
                }
            } finally {
                _uiState.value = _uiState.value.copy(revertingId = null)
            }
        }
    }

    fun clearError() {
        _uiState.value = _uiState.value.copy(errorMessage = null)
    }

    fun dismissLoginPrompt() {
        _uiState.value = _uiState.value.copy(showLoginPrompt = false)
    }

    fun requestLogin() {
        _uiState.value = _uiState.value.copy(showLoginPrompt = true)
    }

    private suspend fun resolveTitles(items: List<EditApi.EditFeedEntry>): Map<Int, String> {
        val map = mutableMapOf<Int, String>()
        for (e in items) {
            val title = runCatching { editFeedRepository.recordTitle(e.recordType, e.recordName) }.getOrNull()
            if (!title.isNullOrEmpty()) map[e.batchId] = title
        }
        return map
    }

    private fun errorText(e: Exception): String = when (e) {
        is EditApi.ApiException.RateLimited -> L10n.Community.editsTooMany.text()
        is EditApi.ApiException.NotAuthorized -> L10n.Community.editsNeedSignIn.text()
        is EditApi.ApiException.Banned -> L10n.Community.editsBanned.text()
        else -> L10n.Community.editsLoadFailedShort.text()
    }
}
