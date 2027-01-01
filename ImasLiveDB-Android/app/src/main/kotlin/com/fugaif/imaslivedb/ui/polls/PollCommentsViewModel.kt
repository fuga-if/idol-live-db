package com.fugaif.imaslivedb.ui.polls

import androidx.lifecycle.ViewModel
import com.fugaif.imaslivedb.data.community.PollCommentFailure
import com.fugaif.imaslivedb.data.community.PollCommenting
import com.fugaif.imaslivedb.data.local.PollCommentHideStoring
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.text
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import uniffi.imas_core.PollComment
import uniffi.imas_core.PollCommentDraftView
import uniffi.imas_core.PollCommentEntityName
import uniffi.imas_core.PollCommentInlineInput
import uniffi.imas_core.PollCommentInlineView
import uniffi.imas_core.PollCommentLocalHides
import uniffi.imas_core.PollCommentMine
import uniffi.imas_core.PollCommentOp
import uniffi.imas_core.PollCommentPage
import uniffi.imas_core.PollCommentRejection
import uniffi.imas_core.PollCommentRow
import uniffi.imas_core.PollCommentSectionInput
import uniffi.imas_core.PollCommentSectionView
import uniffi.imas_core.PollCommentSort
import uniffi.imas_core.PollCommentStatus
import uniffi.imas_core.PollCommentTop
import uniffi.imas_core.pollCommentCanComposeInline
import uniffi.imas_core.pollCommentDefaultEntity
import uniffi.imas_core.pollCommentDraft
import uniffi.imas_core.pollCommentInline
import uniffi.imas_core.pollCommentLikeFromJson
import uniffi.imas_core.pollCommentLimits
import uniffi.imas_core.pollCommentMineFromJson
import uniffi.imas_core.pollCommentPageFromJson
import uniffi.imas_core.pollCommentRejection
import uniffi.imas_core.pollCommentRequest
import uniffi.imas_core.pollCommentSection
import uniffi.imas_core.pollCommentTopFromJson
import uniffi.imas_core.pollCommentWrittenFromJson

/** お題のひとことの状態。画面はこれを集めて描き、見せ方 ([pollCommentsSection]・[draftView]) はこの値から算出する。 */
data class PollCommentsUiState(
    val sort: PollCommentSort = PollCommentSort.POPULAR,
    val comments: List<PollComment> = emptyList(),
    val total: UInt = 0u,
    val nextOffset: UInt? = null,
    /** 投票先ごとの数件 (ランキングの行の下に置く分)。お題の詳細だけが `loadTop()` で読む。 */
    val top: PollCommentTop? = null,
    /** 自分の分 (サインインしていなければ null)。 */
    val mine: PollCommentMine? = null,
    /** 端末に覚えた非表示 (読むたびに取り直す。一覧で隠したものを詳細にも効かせるため)。 */
    val hides: PollCommentLocalHides = PollCommentLocalHides(emptyList(), emptyList()),
    /** 押して開いた「通報が多いため隠しています」。 */
    val revealedIds: Set<String> = emptySet(),
    val isLoading: Boolean = false,
    val didLoad: Boolean = false,
    val likeBusyIds: Set<String> = emptySet(),
    /** 失敗の一言 (♥・通報・消す・送れない)。 */
    val errorMessage: String? = null,

    // 書くシート
    val draft: String = "",
    val draftEntityId: String? = null,
    val rejection: PollCommentRejection? = null,
    val isSending: Boolean = false,

    // 画面の出し入れ (詳細の区画と一覧で同じシートを使う)
    val isComposing: Boolean = false,
    val reportTarget: PollComment? = null,
    val hideTarget: PollComment? = null,
    val isConfirmingWithdraw: Boolean = false,

    // 投票した行の真下の欄
    /** 欄を置く投票先 (投票した直後に入る)。null なら出さない。 */
    val inlineComposeEntityId: String? = null,
    /** 欄を開いているか。×で閉じると 1 行の入口に縮む。 */
    val isInlineComposeOpen: Boolean = false
) {
    /** 行の真下に欄を出せるか (まだ書いておらず、書ける人)。 */
    val canComposeInline: Boolean get() = pollCommentCanComposeInline(mine)

    val votedEntityIds: List<String> get() = mine?.votedEntityIds ?: emptyList()

    /** 書いている本文の字数・✓ を押せるか・下線と言葉 (コア)。 */
    val draftView: PollCommentDraftView get() = pollCommentDraft(draft, rejection)
}

/**
 * お題のひとこと (公開コメント) の状態 (iOS `PollCommentsViewModel`)。
 *
 * 規則 (並び・隠す判定・断りの出し分け・字数) はコアの `pollCommentSection` / `pollCommentDraft` /
 * `pollCommentRejection`、送る中身は `pollCommentRequest`。ここは状態を持ち、1 操作 = 1 回の FFI と 1 回の通信にする。
 * お題の詳細の区画と「すべて見る」の一覧で別々に持つ (一覧は並び替えるので)。
 */
class PollCommentsViewModel(
    val pollId: String,
    /** 一覧の画面も同じ口で読む。 */
    val api: PollCommenting,
    private val hideStore: PollCommentHideStoring,
    /** 絞る投票先 (ランキングの行の下の「ほか2件」から開いた一覧)。null なら全部。 */
    val entityId: String? = null
) : ViewModel() {
    private val _state = MutableStateFlow(PollCommentsUiState())
    val state: StateFlow<PollCommentsUiState> = _state.asStateFlow()

    private val current get() = _state.value

    // MARK: - 読む

    /** 読み込みの世代。並びを素早く替えたとき、遅れて返った古い読み込みを捨てる。 */
    private var generation = 0

    suspend fun load(signedIn: Boolean) {
        _state.update { it.copy(hides = hideStore.load(), isLoading = true) }
        generation += 1
        val started = generation
        try {
            val (page, me) = coroutineScope {
                val p = async { fetchPage(0u, limits.pageSize) }
                val m = async { if (signedIn) fetchMine() else null }
                p.await() to m.await()
            }
            if (started != generation) return
            _state.update {
                var next = it.copy(mine = me)
                if (page != null) next = next.copy(comments = page.comments, total = page.total, nextOffset = page.nextOffset)
                next
            }
        } finally {
            if (started == generation) _state.update { it.copy(isLoading = false, didLoad = true) }
        }
    }

    suspend fun loadMore() {
        val offset = current.nextOffset ?: return
        if (current.isLoading) return
        val started = generation
        _state.update { it.copy(isLoading = true) }
        try {
            val page = fetchPage(offset, limits.pageSize) ?: return
            if (started != generation) return
            _state.update {
                val known = it.comments.map { c -> c.id }.toSet()
                it.copy(
                    comments = it.comments + page.comments.filter { c -> c.id !in known },
                    total = page.total,
                    nextOffset = page.nextOffset
                )
            }
        } finally {
            if (started == generation) _state.update { it.copy(isLoading = false) }
        }
    }

    suspend fun setSort(sort: PollCommentSort, signedIn: Boolean) {
        if (sort == current.sort) return
        _state.update { it.copy(sort = sort) }
        load(signedIn)
    }

    /** 結果のシェアで全体の画像に載せるコメント (♥ の多い上位 1 件)。いまの並びに関わらず人気順の先頭を読む。 */
    suspend fun shareComment(): uniffi.imas_core.PollShareCommentPick? {
        val request = pollCommentRequest(PollCommentOp.List(pollId, PollCommentSort.POPULAR, 0u, limits.pageSize, null))
        val page = sendOrNull(request)?.let { pollCommentPageFromJson(it) } ?: return null
        return uniffi.imas_core.pollShareComment(uniffi.imas_core.PollShareCommentInput(page.comments, hideStore.load()))
    }

    private suspend fun fetchPage(offset: UInt, limit: UInt): PollCommentPage? {
        val request = pollCommentRequest(PollCommentOp.List(pollId, current.sort, offset, limit, entityId))
        val json = sendOrNull(request) ?: return null
        return pollCommentPageFromJson(json)
    }

    /** 投票先ごとの数件を読む (ランキングの行の下に置く分)。読めなければ前のまま。 */
    suspend fun loadTop() {
        _state.update { it.copy(hides = hideStore.load()) }
        val top = sendOrNull(pollCommentRequest(PollCommentOp.Top(pollId)))?.let { pollCommentTopFromJson(it) } ?: return
        _state.update { it.copy(top = top) }
    }

    private suspend fun fetchMine(): PollCommentMine? {
        val json = sendOrNull(pollCommentRequest(PollCommentOp.Mine(pollId))) ?: return null
        return pollCommentMineFromJson(json)
    }

    private suspend fun sendOrNull(request: uniffi.imas_core.PollCommentRequest): String? =
        try {
            api.send(request)
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            null
        }

    // MARK: - ♥

    suspend fun toggleLike(id: String) {
        val me = current.mine ?: return
        if (id in current.likeBusyIds) return
        // 一覧と行の下の両方を見る (行の下の分は一覧に無いことがある)。
        val before = current.comments.firstOrNull { it.id == id }
            ?: current.top?.groups?.firstNotNullOfOrNull { g -> g.comments.firstOrNull { it.id == id } }
            ?: return
        val on = id !in me.likedIds
        // 先に見た目を変える (押した手応えをすぐ返す)。
        _state.update {
            it.withLikeCount(id, if (on) before.likeCount + 1u else maxOf(before.likeCount, 1u) - 1u).copy(
                mine = me.copy(likedIds = if (on) me.likedIds + id else me.likedIds.filter { x -> x != id }),
                likeBusyIds = it.likeBusyIds + id
            )
        }
        try {
            val json = api.send(pollCommentRequest(PollCommentOp.Like(id, on)))
            pollCommentLikeFromJson(json)?.let { result ->
                _state.update { it.withLikeCount(id, result.likeCount) }
            }
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            _state.update {
                it.withLikeCount(id, before.likeCount).copy(
                    mine = me,
                    errorMessage = L10n.Polls.commentLikeFailed.text()
                )
            }
        } finally {
            _state.update { it.copy(likeBusyIds = it.likeBusyIds - id) }
        }
    }

    // MARK: - Bad

    /** Bad を付ける・取り消す。付けたものは自分の画面で畳まれる (コアの BAD_BY_ME)。 */
    suspend fun toggleBad(id: String) {
        val me = current.mine ?: return
        if (id in current.likeBusyIds) return
        val on = id !in me.badIds
        _state.update {
            it.copy(
                mine = me.copy(
                    badIds = if (on) me.badIds + id else me.badIds.filter { x -> x != id },
                    reportedIds = if (on) me.reportedIds + id else me.reportedIds.filter { x -> x != id }
                ),
                likeBusyIds = it.likeBusyIds + id
            )
        }
        try {
            api.send(pollCommentRequest(PollCommentOp.Bad(id, on)))
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            _state.update { it.copy(mine = me, errorMessage = L10n.Polls.commentBadFailed.text()) }
        } finally {
            _state.update { it.copy(likeBusyIds = it.likeBusyIds - id) }
        }
    }

    // MARK: - 投票した行の真下の欄

    /** 投票した直後に、その行の真下に欄を開く (もう書いた・書けない人には開かない)。 */
    fun openInlineCompose(entityId: String) {
        if (!current.canComposeInline) return
        _state.update {
            it.copy(
                draft = if (it.inlineComposeEntityId != entityId) "" else it.draft,
                rejection = null,
                draftEntityId = entityId,
                inlineComposeEntityId = entityId,
                isInlineComposeOpen = true
            )
        }
    }

    /** ×。欄を 1 行の入口に縮める (入口を押せばまた開く)。 */
    fun closeInlineCompose() = _state.update { it.copy(isInlineComposeOpen = false) }

    /** 投票を取り消したなど、その行に欄を出さなくなったとき。 */
    fun dropInlineCompose() = _state.update { it.copy(inlineComposeEntityId = null, isInlineComposeOpen = false) }

    /** 欄から送る。送れたら欄は自分のコメントに置き換わる。 */
    suspend fun sendInline() {
        if (send()) dropInlineCompose()
    }

    // MARK: - 非表示 (端末だけ)

    fun hide(comment: PollComment, wholeAuthor: Boolean) {
        val hides = current.hides
        val author = comment.authorPublicId
        val next = if (wholeAuthor && author != null) {
            if (author in hides.authorPublicIds) hides else hides.copy(authorPublicIds = hides.authorPublicIds + author)
        } else if (comment.id !in hides.commentIds) {
            hides.copy(commentIds = hides.commentIds + comment.id)
        } else {
            hides
        }
        _state.update { it.copy(hides = next) }
        hideStore.save(next)
    }

    /** 「戻す」。書き手ごと隠していれば書き手の非表示を外す。 */
    fun restore(row: PollCommentRow) {
        val hides = current.hides
        val author = row.comment.authorPublicId
        val next = hides.copy(
            commentIds = hides.commentIds.filter { it != row.comment.id },
            authorPublicIds = if (row.hiddenByAuthor && author != null) hides.authorPublicIds.filter { it != author } else hides.authorPublicIds
        )
        _state.update { it.copy(hides = next) }
        hideStore.save(next)
    }

    /** 「表示」(通報が多いため畳んだもの)。 */
    fun reveal(id: String) {
        _state.update { it.copy(revealedIds = it.revealedIds + id) }
    }

    // MARK: - 通報

    suspend fun report(id: String, reason: String): Boolean =
        try {
            api.send(pollCommentRequest(PollCommentOp.Report(id, reason)))
            // 通報したものは自分の画面からすぐ消す。
            _state.update {
                val me = it.mine
                if (me != null && id !in me.reportedIds) it.copy(mine = me.copy(reportedIds = me.reportedIds + id)) else it
            }
            true
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            _state.update { it.copy(errorMessage = L10n.Polls.commentReportFailedRetry.text()) }
            false
        }

    // MARK: - 書く・直す・消す

    /** 書くシートを開く。直すときは今の本文と投票先から始める。 */
    fun startCompose() {
        val me = current.mine ?: return
        _state.update {
            it.copy(
                draft = me.comment?.body.orEmpty(),
                draftEntityId = pollCommentDefaultEntity(me),
                rejection = null,
                isComposing = true
            )
        }
    }

    fun setDraft(text: String) = _state.update { it.copy(draft = text) }
    fun setDraftEntity(id: String) = _state.update { it.copy(draftEntityId = id) }
    fun setComposing(on: Boolean) = _state.update { it.copy(isComposing = on) }
    fun setReportTarget(comment: PollComment?) = _state.update { it.copy(reportTarget = comment) }
    fun setHideTarget(comment: PollComment?) = _state.update { it.copy(hideTarget = comment) }
    fun setConfirmingWithdraw(on: Boolean) = _state.update { it.copy(isConfirmingWithdraw = on) }
    fun clearError() = _state.update { it.copy(errorMessage = null) }

    /** 送る。送れたら true (シートを閉じる)。断られたら `rejection` に入れて欄の下に出す。 */
    suspend fun send(): Boolean {
        if (!current.draftView.canSend || current.isSending) return false
        _state.update { it.copy(isSending = true) }
        val body = current.draft
        try {
            val json = api.send(pollCommentRequest(PollCommentOp.Write(pollId, current.draftEntityId, body)))
            _state.update { it.copy(rejection = null) }
            pollCommentWrittenFromJson(json)?.let { written ->
                _state.update { s ->
                    val me = s.mine?.copy(comment = written)
                    val index = s.comments.indexOfFirst { it.id == written.id }
                    when {
                        index >= 0 -> s.copy(mine = me ?: s.mine, comments = s.comments.toMutableList().also { it[index] = written })
                        written.status == PollCommentStatus.PUBLISHED -> s.copy(mine = me ?: s.mine, total = s.total + 1u)
                        else -> s.copy(mine = me ?: s.mine)
                    }
                }
            }
            if (current.top != null) loadTop()
            return true
        } catch (e: CancellationException) {
            throw e
        } catch (e: PollCommentFailure) {
            if (e.status == 0) {
                _state.update { it.copy(rejection = null, errorMessage = L10n.Polls.commentOffline.text()) }
            } else {
                val rejection = pollCommentRejection(e.status.coerceIn(0, 0xFFFF).toUShort(), e.body, body)
                _state.update { it.copy(rejection = rejection) }
            }
            return false
        } catch (e: Exception) {
            _state.update { it.copy(errorMessage = L10n.Polls.commentSendFailed.text()) }
            return false
        } finally {
            _state.update { it.copy(isSending = false) }
        }
    }

    /** 自分のひとことを取り下げる。 */
    suspend fun withdraw() {
        val mineComment = current.mine?.comment ?: return
        try {
            api.send(pollCommentRequest(PollCommentOp.Withdraw(pollId)))
            _state.update { s ->
                val removed = s.comments.any { it.id == mineComment.id }
                s.copy(
                    mine = s.mine?.copy(comment = null),
                    comments = if (removed) s.comments.filter { it.id != mineComment.id } else s.comments,
                    total = if (removed && mineComment.status == PollCommentStatus.PUBLISHED && s.total > 0u) s.total - 1u else s.total
                )
            }
            if (current.top != null) loadTop()
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            _state.update { it.copy(errorMessage = L10n.Polls.commentDeleteFailed.text()) }
        }
    }

    companion object {
        val limits = pollCommentLimits()
    }
}

private fun List<PollComment>.withLikeCount(id: String, count: UInt): List<PollComment> =
    map { if (it.id == id) it.copy(likeCount = count) else it }

/** 一覧と行の下の分の両方で、♥ の数を置き換える。 */
private fun PollCommentsUiState.withLikeCount(id: String, count: UInt): PollCommentsUiState = copy(
    comments = comments.withLikeCount(id, count),
    top = top?.let { t -> t.copy(groups = t.groups.map { g -> g.copy(comments = g.comments.withLikeCount(id, count)) }) }
)

/**
 * ランキングの行の下に置くもの (コア `pollCommentInline`)。読めていなければ null。
 * `enabled` が false (順位を伏せるお題の開催中) のときは、自分のコメントだけが入る。
 */
fun pollCommentsInline(
    state: PollCommentsUiState,
    signedIn: Boolean,
    nowMs: Long = System.currentTimeMillis()
): PollCommentInlineView? {
    val top = state.top ?: return null
    return pollCommentInline(PollCommentInlineInput(top, state.mine, state.hides, signedIn, nowMs))
}

/**
 * 区画・一覧の行と書く入口 (コア `pollCommentSection`)。収集した [state] から純粋に算出する
 * (1 回の描画で 1 回呼ぶ)。
 *
 * @param limit 詳細の区画なら件数を絞る。一覧なら null。
 */
fun pollCommentsSection(
    state: PollCommentsUiState,
    limit: UInt?,
    signedIn: Boolean,
    votedNames: List<PollCommentEntityName>,
    nowMs: Long = System.currentTimeMillis(),
    entityId: String? = null
): PollCommentSectionView = pollCommentSection(
    PollCommentSectionInput(
        comments = state.comments,
        total = state.total,
        hasMore = state.nextOffset != null,
        // 投票先で絞った一覧には、ほかの投票先に書いた自分のコメントを出さない。
        mine = state.mine?.let { m -> if (entityId != null && m.comment?.entityId != entityId) m.copy(comment = null) else m },
        hides = state.hides,
        revealedIds = state.revealedIds.toList(),
        signedIn = signedIn,
        nowMs = nowMs,
        votedNames = votedNames,
        limit = limit
    )
)
