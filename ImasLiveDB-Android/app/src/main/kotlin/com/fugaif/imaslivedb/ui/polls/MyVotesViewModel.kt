package com.fugaif.imaslivedb.ui.polls

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.fugaif.imaslivedb.data.community.CommunityApi
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.text
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import uniffi.imas_core.PollMyStanding

/**
 * 1つの選択肢 (自分が投票した曲/アイドル) の表示用。
 * [standing] はいまの順位と票数。伏せているお題・候補から消えたものは null (何も出さない)。
 */
data class MyVoteChoice(val entityId: String, val label: String, val standing: PollMyStanding? = null)

/** 1お題ぶんの表示行。 */
data class MyVoteEntry(val poll: CommunityApi.PollDetail, val choices: List<MyVoteChoice>)

data class MyVotesUiState(
    val entries: List<MyVoteEntry> = emptyList(),
    val isLoading: Boolean = true
)

/** マイ投票履歴。iOS MyVotesView の移植 (ローカル LocalPollVoteLog に積んだ pollId/entityId から
 *  お題詳細と投票先の曲/アイドル名を解決して並べる)。 */
class MyVotesViewModel(app: Application) : AndroidViewModel(app) {

    private val api = AppModule.from(app).communityApi
    private val resolver = PollCandidateResolver(AppModule.from(app))
    private val voteLog = AppModule.from(app).localPollVoteLog

    private val _uiState = MutableStateFlow(MyVotesUiState())
    val uiState: StateFlow<MyVotesUiState> = _uiState.asStateFlow()

    init { load() }

    private fun load() {
        viewModelScope.launch {
            val log = voteLog.votes.value
            if (log.isEmpty()) {
                _uiState.value = MyVotesUiState(entries = emptyList(), isLoading = false)
                return@launch
            }
            val entries = log.mapNotNull { (pollId, entityIds) ->
                val detail = runCatching { api.pollDetail(pollId) }.getOrNull() ?: return@mapNotNull null
                // 候補の名前は種類ごとに PollCandidateResolver で引く (ペア・ライブ・公演・披露も同じ道)。
                val found = runCatching { resolver.resolve(entityIds.toList(), detail.target) }.getOrDefault(emptyMap())
                val standings = detail.myStandings(entityIds).associateBy { it.entityId }
                val choices = entityIds.sorted().map { id -> MyVoteChoice(id, found[id]?.title ?: L10n.Polls.deleted.text(), standings[id]) }
                MyVoteEntry(detail, choices)
            }
            // 開催中→終了 の順、内部は締切新しい順。
            val sorted = entries.sortedWith(
                compareByDescending<MyVoteEntry> { it.poll.isActive }.thenByDescending { it.poll.endsAtMs }
            )
            _uiState.value = MyVotesUiState(entries = sorted, isLoading = false)
        }
    }
}
