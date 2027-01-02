package com.fugaif.imaslivedb.ui.polls

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.fugaif.imaslivedb.data.community.CommunityApi
import com.fugaif.imaslivedb.data.community.LocalPollVoteLog
import com.fugaif.imaslivedb.data.local.VoterAttributesStore
import com.fugaif.imaslivedb.data.model.Brand
import com.fugaif.imaslivedb.data.community.pollTargetOrSong
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.share.ShareMessage
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import uniffi.imas_core.PollCardTarget
import uniffi.imas_core.PollLive
import uniffi.imas_core.PollVoteTray
import uniffi.imas_core.pollGroupsByShow
import uniffi.imas_core.planVoteSelection
import uniffi.imas_core.PollModerationInput
import uniffi.imas_core.PollModerationView
import uniffi.imas_core.pollModerationView
import uniffi.imas_core.PollRating
import uniffi.imas_core.pollRatingAfterTap
import uniffi.imas_core.pollRatingTexts
import uniffi.imas_core.pollRatingWire
import uniffi.imas_core.pollVoteTray

data class PollDetailUiState(
    val isLoading: Boolean = true,
    val detail: CommunityApi.PollDetail? = null,
    /** 候補の名前・副題・顔・開く先。引けなかった id は入らない (画面は「(削除済み)」にする)。 */
    val candidates: Map<String, PollCandidate> = emptyMap(),
    /** 候補を公演で決めた披露のお題の、候補の公演 (ライブごと)。それ以外は空。 */
    val candidateLives: List<PollLive> = emptyList(),
    /** 候補のうち [candidateLives] に出せなかったもの (端末のマスタに公演がまだ無いなど)。ランキングに並べて投票できるようにする。 */
    val unplacedIds: Set<String> = emptySet(),
    /** 主役 (あれば)。 */
    val subject: PollCandidate? = null,
    val brands: List<Brand> = emptyList(),
    /** 締切後の区分の結果 (サーバの応答の JSON そのまま)。読めなかった・まだのときは null。 */
    val segmentsJson: String? = null,
    val isDeleting: Boolean = false,
    /** 投票/取消の通信中。多重に押されるのを弾く (iOS isVoting)。 */
    val isVoting: Boolean = false,
    /** 通信中の候補 (その行のボタンだけくるくるにする)。 */
    val votingEntityId: String? = null,
    /** 投票/取消に失敗したときの案内。次の操作で消す。 */
    val voteError: String? = null,
    val deleteError: String? = null,
    /** Good / Bad・運営の「戻す」の通信中 (連打防止)。 */
    val isModerating: Boolean = false,
    /** 「Xに投稿済み」の付け外しの通信中 (連打防止)。 */
    val isMarkingXPosted: Boolean = false,
    /** Good / Bad・戻すの失敗。 */
    val moderationError: String? = null
) {
    /** Good / Bad・隠したお題の帯・運営の「戻す」と件数。出し分けはコア (iOS `PollDetailViewModel.moderation`)。 */
    fun moderation(isAdmin: Boolean): PollModerationView? = detail?.let {
        pollModerationView(
            PollModerationInput(
                status = it.status, isOwnPoll = it.isOwnPoll, isAdmin = isAdmin,
                myRating = it.myRating, reportedByMe = it.reportedByMe,
                goodCount = it.goodCount?.coerceAtLeast(0)?.toUInt(), badCount = it.badCount?.coerceAtLeast(0)?.toUInt()
            )
        )
    }

    /** 開催中に順位を伏せているか (サーバの `votes_hidden`)。 */
    val isVotesHidden: Boolean get() = detail?.votesHidden == true

    /** 投票券の帯の中身 (コアの `pollVoteTray`)。 */
    val tray: PollVoteTray?
        get() = detail?.let {
            pollVoteTray(it.myVoteCount.coerceAtLeast(0).toUInt(), it.candidateScope == CommunityApi.PollCandidateScope.MANUAL)
        }

    /** 名前 (シェアの文面用)。引けない候補は入らない。 */
    val entityNames: Map<String, String> get() = candidates.mapValues { it.value.title }

    /** ブランド限定のお題で候補になるブランドの略称 (お題の並び順)。それ以外は空。 */
    val scopeBrandNames: List<String>
        get() {
            val d = detail ?: return emptyList()
            if (d.candidateScope != CommunityApi.PollCandidateScope.BRAND) return emptyList()
            val byId = brands.associateBy { it.id }
            return d.scopeBrandIds.map { byId[it]?.shortName ?: it }
        }

    /** ブランド限定のお題のシェア文に付ける注釈 (「学マス以外」)。それ以外は null。 */
    val scopeNote: String?
        get() = detail?.takeIf { it.candidateScope == CommunityApi.PollCandidateScope.BRAND }
            ?.let { ShareMessage.pollScopeNote(it.title, it.scopeBrandIds, brands) }
}

/**
 * 投票/取消の結果を詳細に楽観反映する (iOS `PollDetailViewModel.applyVote` と同じ)。
 * 順位を伏せたお題は票数を持たない (サーバは全部 0 で返す)。並びは entity_id の順のまま、取消した候補も消さない。
 */
internal fun applyVoteToDetail(
    detail: CommunityApi.PollDetail,
    entityId: String,
    result: CommunityApi.PollVoteResult,
    mine: Boolean
): CommunityApi.PollDetail {
    val hidden = detail.votesHidden
    val keepZeroVote = detail.candidateScope == CommunityApi.PollCandidateScope.MANUAL || hidden
    val entries = detail.entries.toMutableList()
    val idx = entries.indexOfFirst { it.entityId == entityId }
    val updated = CommunityApi.PollEntry(entityId, result.voteCount, mine)
    if (idx >= 0) {
        if (result.voteCount == 0 && !mine && !keepZeroVote) entries.removeAt(idx) else entries[idx] = updated
    } else if (result.voteCount > 0 || keepZeroVote) {
        entries.add(updated)
    }
    return if (hidden) {
        val zeroed = entries.map { it.copy(voteCount = 0) }.sortedBy { it.entityId }
        // 票の合計は出す (サーバと同じ)。自分の増減ぶんだけ動かす。
        val delta = if (mine && (idx < 0 || !detail.entries[idx].mine)) 1 else if (!mine && idx >= 0 && detail.entries[idx].mine) -1 else 0
        detail.copy(entries = zeroed, myVoteCount = result.myVoteCount, totalVotes = (detail.totalVotes + delta).coerceAtLeast(0))
    } else {
        entries.sortByDescending { it.voteCount }
        detail.copy(entries = entries, myVoteCount = result.myVoteCount, totalVotes = entries.sumOf { it.voteCount })
    }
}

/** 候補を公演で決めたか (平均して 1 公演 2 曲以上、規則はコア)。1 曲を公演ごとに比べるお題は今までの一覧のまま。 */
internal val CommunityApi.PollDetail.isGroupedByShow: Boolean
    get() = target == PollCardTarget.PERFORMANCE && candidateScope == CommunityApi.PollCandidateScope.MANUAL &&
        pollGroupsByShow(entries.map { it.entityId })

/** ランキングに出す候補。公演で決めたお題は候補が多いので、票の入ったもの (伏せているときは自分の票) だけ。[unplaced] は必ず並べる。 */
internal fun CommunityApi.PollDetail.rankedEntries(unplaced: Set<String> = emptySet()): List<CommunityApi.PollEntry> =
    if (!isGroupedByShow) entries
    else entries.filter { (if (votesHidden) it.mine else it.voteCount > 0) || it.entityId in unplaced }

/** お題詳細。iOS PollDetailView の移植 (単体お題の投票・候補追加)。 */
class PollDetailViewModel internal constructor(
    app: Application,
    private val api: CommunityApi,
    private val voteLog: LocalPollVoteLog,
    /** 候補の名前と顔を引く (テストでは差し替える)。 */
    private val resolveCandidates: suspend (List<String>, PollCardTarget) -> Map<String, PollCandidate>,
    private val resolveSubject: suspend (CommunityApi.PollSubject) -> PollCandidate?,
    private val loadBrands: suspend () -> List<Brand>,
    /** 投票に添える属性の JSON (コアの `voterAttrsPayload`)。テストでは差し替える。 */
    private val attrsProvider: suspend () -> String?,
    /** 指定候補の id をライブ → 公演にまとめる。テストでは差し替える。 */
    private val loadCandidateLives: suspend (List<String>) -> List<PollLive> = { emptyList() }
) : AndroidViewModel(app) {

    constructor(app: Application) : this(
        app,
        AppModule.from(app).communityApi,
        AppModule.from(app).localPollVoteLog,
        { ids, target -> PollCandidateResolver(AppModule.from(app)).resolve(ids, target) },
        { PollCandidateResolver(AppModule.from(app)).resolveSubject(it) },
        // 候補は曲にもライブにもなる (ブランド別の見出しに「合同」「アイマス他」が要る)。
        { AppModule.from(app).statsRepository.fetchSongBrands() },
        { VoterAttributesStore.payload(app) },
        { AppModule.from(app).eventRepository.fetchPollCandidateLives(it) }
    )

    private val _uiState = MutableStateFlow(PollDetailUiState())
    val uiState: StateFlow<PollDetailUiState> = _uiState.asStateFlow()

    private var pollId: String? = null

    fun load(pollId: String) {
        if (this.pollId == pollId && _uiState.value.detail != null) return
        this.pollId = pollId
        viewModelScope.launch { reload() }
    }

    /**
     * ログイン状態が変わったら読み直す。自分の票 (my_vote_count・has_user_voted) は認証付きで
     * 引かないと 0 のままなので、詳細を開いてからログインしても「残り3/3」と出続ける (iOS は onSignedIn で読み直す)。
     */
    fun reloadForAuthChange() {
        if (pollId == null || _uiState.value.detail == null) return
        viewModelScope.launch { reload() }
    }

    private suspend fun reload() {
        val id = pollId ?: return
        _uiState.value = _uiState.value.copy(isLoading = true)
        val detail = runCatching { api.pollDetail(id) }.getOrNull()
        if (detail == null) {
            _uiState.value = _uiState.value.copy(isLoading = false)
            return
        }
        val grouped = detail.isGroupedByShow
        val groupedIds = if (grouped) detail.scopeEntityIds.ifEmpty { detail.entries.map { it.entityId } } else emptyList()
        val candidateLives = if (grouped) runCatching { loadCandidateLives(groupedIds) }.getOrDefault(emptyList()) else emptyList()
        val unplacedIds = groupedIds.toSet() - candidateLives.flatMap { it.shows }.flatMap { it.entityIds }.toSet()
        // 公演で決めたお題は候補が多いので、ランキングに出るものと、表彰台・シェアの画像に出うる先頭だけ名前を引く。
        val named = if (grouped) (detail.rankedEntries(unplacedIds) + detail.entries.take(SHARE_ROWS_MAX)).distinct() else detail.entries
        val candidates = runCatching { resolveCandidates(named.map { it.entityId }, detail.target) }.getOrDefault(emptyMap())
        val subject = detail.subject?.let { runCatching { resolveSubject(it) }.getOrNull() }
        val brands = _uiState.value.brands.ifEmpty { runCatching { loadBrands() }.getOrDefault(emptyList()) }
        _uiState.value = PollDetailUiState(
            isLoading = false,
            detail = detail,
            candidates = candidates,
            candidateLives = candidateLives,
            unplacedIds = unplacedIds,
            subject = subject,
            brands = brands
        )
        loadSegments()
    }

    /** 締切後だけ区分の結果を読む (開催中はサーバが 409)。 */
    private suspend fun loadSegments() {
        val detail = _uiState.value.detail ?: return
        if (detail.isActive || _uiState.value.segmentsJson != null) return
        val json = runCatching { api.pollSegmentsJson(detail.id) }.getOrNull() ?: return
        _uiState.value = _uiState.value.copy(segmentsJson = json)
    }

    /** 削除に成功したら [onDeleted] (詳細を閉じる) を呼ぶ。失敗理由は uiState.deleteError に出す。 */
    fun delete(onDeleted: () -> Unit) {
        val id = pollId ?: return
        if (_uiState.value.isDeleting) return
        _uiState.value = _uiState.value.copy(isDeleting = true, deleteError = null)
        viewModelScope.launch {
            val ok = runCatching { api.deletePoll(id) }.getOrDefault(false)
            _uiState.value = _uiState.value.copy(
                isDeleting = false,
                deleteError = if (ok) null else L10n.Polls.deleteFailed.text()
            )
            if (ok) onDeleted()
        }
    }

    fun clearDeleteError() {
        _uiState.value = _uiState.value.copy(deleteError = null)
    }

    /**
     * Good / Bad を押す。同じほうで外し、違うほうで付け替える (どうなるかはコア)。
     * Bad を付けたお題は一覧から外れる (次に読むときサーバの印で)。iOS `PollDetailViewModel.rate`。
     */
    fun rate(tapped: PollRating, isAdmin: Boolean) {
        val id = pollId ?: return
        if (_uiState.value.isModerating) return
        val next = pollRatingAfterTap(_uiState.value.moderation(isAdmin)?.rating, tapped)
        _uiState.value = _uiState.value.copy(isModerating = true, moderationError = null)
        viewModelScope.launch {
            val ok = runCatching { api.ratePoll(id, next) }.getOrDefault(false)
            val s = _uiState.value
            _uiState.value = if (ok) {
                s.copy(
                    isModerating = false,
                    detail = s.detail?.copy(myRating = next?.let { pollRatingWire(it) }, reportedByMe = next == PollRating.BAD)
                )
            } else {
                s.copy(isModerating = false, moderationError = pollRatingTexts().ratingFailed)
            }
        }
    }

    /** 運営が隠したお題を戻す。戻したら読み直す。 */
    fun restore() {
        val id = pollId ?: return
        if (_uiState.value.isModerating) return
        _uiState.value = _uiState.value.copy(isModerating = true, moderationError = null)
        viewModelScope.launch {
            val ok = runCatching { api.moderatePoll(id, "active") }.getOrDefault(false)
            _uiState.value = _uiState.value.copy(isModerating = false, moderationError = if (ok) null else pollRatingTexts().restoreFailed)
            if (ok) reload()
        }
    }

    /** 運営が「結果を公式の X に投稿した」印を付ける・外す。失敗したら [onFailed] (印は変えない)。 */
    fun setXPosted(posted: Boolean, onFailed: () -> Unit) {
        val id = pollId ?: return
        if (_uiState.value.isMarkingXPosted) return
        _uiState.value = _uiState.value.copy(isMarkingXPosted = true)
        viewModelScope.launch {
            val result = runCatching { api.setPollXPosted(id, posted) }.getOrNull()
            val s = _uiState.value
            _uiState.value = s.copy(
                isMarkingXPosted = false,
                detail = if (result == null) s.detail else s.detail?.copy(xPostedAtMs = result.postedAtMs)
            )
            if (result == null) onFailed()
        }
    }

    fun clearModerationError() {
        _uiState.value = _uiState.value.copy(moderationError = null)
    }

    /** 既存候補へワンタップ投票/取消のトグル。 */
    fun toggleVote(entityId: String, currentlyMine: Boolean) {
        if (currentlyMine) unvote(entityId) else vote(entityId)
    }

    fun vote(entityId: String) {
        val id = pollId ?: return
        mutate(L10n.Polls.errorVoteFailed.text(), entityId) {
            val result = voteCall { api.votePoll(id, entityId, attrsProvider()) } ?: return@mutate false
            voteLog.recordVote(id, entityId)
            applyVoteResult(entityId, result, mine = true)
            true
        }
    }

    fun unvote(entityId: String) {
        val id = pollId ?: return
        mutate(L10n.Polls.errorUnvoteFailed.text(), entityId) {
            val result = voteCall { api.unvotePoll(id, entityId) } ?: return@mutate false
            voteLog.removeVote(id, entityId)
            applyVoteResult(entityId, result, mine = false)
            true
        }
    }

    /**
     * ピッカーの選択 (選択肢の表示順) からまとめて投票/取消する。何を入れて何を取り消すか・
     * 残りの票数での打ち切りはコア ([planVoteSelection])。取り消しを先に流す。
     * 1 件でも失敗したら残りは流さずに知らせる (黙って一部だけ入るのを避ける。iOS と同じ)。
     */
    fun applyPickerSelection(selectedInOrder: List<String>, unvoteDeselected: Boolean) {
        val id = pollId ?: return
        val detail = _uiState.value.detail ?: return
        val plan = planVoteSelection(
            detail.entries.filter { it.mine }.map { it.entityId },
            selectedInOrder,
            detail.myVoteCount.coerceAtLeast(0).toUInt(),
            unvoteDeselected
        )
        mutate(L10n.Polls.errorVoteFailed.text()) {
            val attrs = attrsProvider()
            for (entityId in plan.toUnvote) {
                val result = voteCall { api.unvotePoll(id, entityId) } ?: return@mutate false
                voteLog.removeVote(id, entityId)
                applyVoteResult(entityId, result, mine = false)
            }
            for (entityId in plan.toVote) {
                val result = voteCall { api.votePoll(id, entityId, attrs) } ?: return@mutate false
                voteLog.recordVote(id, entityId)
                applyVoteResult(entityId, result, mine = true)
            }
            true
        }
    }

    fun clearVoteError() {
        _uiState.value = _uiState.value.copy(voteError = null)
    }

    /**
     * 投票系の共通ガード。多重実行を弾き、[body] が false を返したら [errorText] を出す。
     * 1 日の枠を使い切ったとき ([CommunityApi.PollVoteRateLimited]) は、通信失敗と同じ文言にせず
     * 枠切れと言う (以前は「投票できませんでした」だけで、壊れているように見えた)。iOS の文言と同じ。
     */
    private fun mutate(errorText: String, entityId: String? = null, body: suspend () -> Boolean) {
        if (_uiState.value.isVoting) return
        _uiState.value = _uiState.value.copy(isVoting = true, votingEntityId = entityId, voteError = null)
        viewModelScope.launch {
            val error = try {
                if (body()) null else errorText
            } catch (_: CommunityApi.PollVoteRateLimited) {
                RATE_LIMITED_MESSAGE
            }
            _uiState.value = _uiState.value.copy(isVoting = false, votingEntityId = null, voteError = error)
        }
    }

    /** 投票・取消を 1 件送る。枠切れだけは投げ直して [mutate] に知らせ、それ以外の失敗は null。 */
    private suspend fun <T> voteCall(block: suspend () -> T?): T? = try {
        block()
    } catch (e: CommunityApi.PollVoteRateLimited) {
        throw e
    } catch (e: CancellationException) {
        throw e
    } catch (_: Exception) {
        null
    }

    /** 投票/取消の結果をローカルに楽観反映。新規候補は名前と顔を解決して追加する。 */
    private suspend fun applyVoteResult(entityId: String, result: CommunityApi.PollVoteResult, mine: Boolean) {
        val detail = _uiState.value.detail ?: return
        val next = applyVoteToDetail(detail, entityId, result, mine)
        var candidates = _uiState.value.candidates
        if (!candidates.containsKey(entityId)) {
            val found = runCatching { resolveCandidates(listOf(entityId), detail.target) }.getOrDefault(emptyMap())
            candidates = candidates + found
        }
        _uiState.value = _uiState.value.copy(detail = next, candidates = candidates)
    }

    private companion object {
        /** 結果の画像に出る候補の数より多い数 (票の無い候補も上から載るため)。 */
        const val SHARE_ROWS_MAX = 10
        val RATE_LIMITED_MESSAGE: String get() = L10n.Errors.apiRateLimited.text()
    }
}
