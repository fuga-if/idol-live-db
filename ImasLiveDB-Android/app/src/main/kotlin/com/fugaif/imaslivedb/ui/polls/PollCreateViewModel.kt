package com.fugaif.imaslivedb.ui.polls

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.fugaif.imaslivedb.data.community.CommunityApi
import com.fugaif.imaslivedb.data.model.Brand
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.text
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import uniffi.imas_core.PollCardTarget
import uniffi.imas_core.PollCreateQuotaNote
import uniffi.imas_core.PollLive
import uniffi.imas_core.PollSubjectKind
import uniffi.imas_core.pollManualMax
import uniffi.imas_core.pollPerformanceKey
import uniffi.imas_core.pollTargetMeta
import uniffi.imas_core.pollCreateQuotaNote
import uniffi.imas_core.pollScopeBrandSelectable
import java.time.Instant
import java.time.ZoneId

data class PollCreateUiState(
    val brands: List<Brand> = emptyList(),
    /** 候補指定スコープで選んだ候補 (名前と顔つき)。対象種別を切り替えたら混在させないため空にする。 */
    val candidates: List<PollCandidate> = emptyList(),
    /**
     * 披露の指定候補 (`show_id|song_id`、選んだ順)。公演ごとのカードで出すので、1 曲ずつ名前は引かない。
     * 披露のときは [candidates] でなくこちらを使う。
     */
    val performanceIds: List<String> = emptyList(),
    /** 披露で選べるライブ (披露を選んだときに 1 度だけ読む)。 */
    val lives: List<PollLive> = emptyList(),
    /** 主役 (任意) とその名前・顔。 */
    val subject: CommunityApi.PollSubject? = null,
    val subjectCandidate: PollCandidate? = null,
    val isSubmitting: Boolean = false,
    val errorMessage: String? = null,
    /** 今日あと何件作れるか。読めなかったとき (古いサーバ・オフライン) は出さず、送信も止めない。 */
    val quotaNote: PollCreateQuotaNote? = null
)

/** 送る指定候補の id。披露だけは公演ごとに持つ [PollCreateUiState.performanceIds]。 */
internal fun PollCreateUiState.manualIds(target: PollCardTarget?): List<String> =
    if (target == PollCardTarget.PERFORMANCE) performanceIds else candidates.map { it.id }

/**
 * お題作成フォームのうち、ローカル master / サーバに触る部分だけを持つ ViewModel。
 * タイトル等の素の入力値はシート側の `remember` に置き、ここは
 * 「ブランド一覧の読み込み」「候補 ID → 表示名の解決」「作成リクエスト」に絞る。
 */
class PollCreateViewModel(app: Application) : AndroidViewModel(app) {

    private val module = AppModule.from(app)
    private val api = module.communityApi
    private val statsRepo = module.statsRepository
    private val resolver = PollCandidateResolver(module)

    private val _uiState = MutableStateFlow(PollCreateUiState())
    val uiState: StateFlow<PollCreateUiState> = _uiState.asStateFlow()

    init {
        viewModelScope.launch {
            // 「その他」は寄せ集めで限る意味が無いので並べない (規則はコア)。
            val brands = runCatching { statsRepo.fetchBrands() }.getOrDefault(emptyList())
                .filter { pollScopeBrandSelectable(it.id) }
            _uiState.value = _uiState.value.copy(brands = brands)
        }
    }

    /** 今日の作成枠を読み直す。シートを開くたびと、送信が弾かれたあとに呼ぶ (弾かれた送信も枠に数えられる)。 */
    fun loadQuota() {
        viewModelScope.launch {
            val quota = runCatching { api.pollCreateQuota() }.getOrNull() ?: return@launch
            _uiState.value = _uiState.value.copy(quotaNote = quotaNote(quota))
        }
    }

    /** 戻る時刻は端末の時刻で出す。文言はコア (`poll_create_quota_note`)。 */
    private fun quotaNote(quota: CommunityApi.PollCreateQuota): PollCreateQuotaNote {
        val reset = runCatching { Instant.parse(quota.resetAt).atZone(ZoneId.systemDefault()) }.getOrNull()
        return pollCreateQuotaNote(
            remaining = quota.remaining.coerceAtLeast(0).toUInt(),
            limit = quota.limit.coerceAtLeast(0).toUInt(),
            resetHour = (reset?.hour ?: 0).toUInt(),
            resetMinute = (reset?.minute ?: 0).toUInt(),
        )
    }

    /** ピッカーで選ばれた ID 群を、選択順を保ったまま候補リストへ反映する。 */
    fun setCandidates(target: PollCardTarget, entityIds: List<String>) {
        viewModelScope.launch {
            val found = resolver.resolve(entityIds, target)
            _uiState.value = _uiState.value.copy(candidates = entityIds.mapNotNull { found[it] })
        }
    }

    /** 候補を 1 つ足す (もうあれば何もしない)。ペア・ライブ・公演・披露を選んだとき。 */
    fun appendCandidate(target: PollCardTarget, entityId: String) {
        if (_uiState.value.candidates.any { it.id == entityId }) return
        viewModelScope.launch {
            val c = resolver.resolve(listOf(entityId), target)[entityId] ?: return@launch
            if (_uiState.value.candidates.none { it.id == entityId }) {
                _uiState.value = _uiState.value.copy(candidates = _uiState.value.candidates + c)
            }
        }
    }

    /** 主役を決める (null で外す)。名前と顔はマスタから引く。 */
    fun setSubject(subject: CommunityApi.PollSubject?) {
        _uiState.value = _uiState.value.copy(subject = subject, subjectCandidate = null)
        if (subject == null) return
        viewModelScope.launch {
            val c = runCatching { resolver.resolveSubject(subject) }.getOrNull()
            if (_uiState.value.subject == subject) _uiState.value = _uiState.value.copy(subjectCandidate = c)
        }
    }

    /**
     * 主役が公演で種類が披露なら、セトリ全曲 (歌った行) を指定候補にする。入れたら true (呼び出し側が範囲を「候補指定」にする)。
     */
    suspend fun fillSetlistIfNeeded(target: PollCardTarget): Boolean {
        val subject = _uiState.value.subject ?: return false
        if (target != PollCardTarget.PERFORMANCE || subject.kind != PollSubjectKind.SHOW) return false
        val songIds = runCatching { module.eventRepository.fetchSungSongIds(subject.id) }.getOrDefault(emptyList())
        setPerformances(songIds.map { pollPerformanceKey(subject.id, it) }.distinct())
        return true
    }

    /** 披露の候補を置き換える (上限を超える分は入れない)。 */
    fun setPerformances(ids: List<String>) {
        _uiState.value = _uiState.value.copy(performanceIds = ids.take(pollManualMax().toInt()))
    }

    /** 披露で選べるライブを読む (1 度だけ)。 */
    fun loadLives() {
        if (_uiState.value.lives.isNotEmpty()) return
        viewModelScope.launch {
            val lives = runCatching { module.eventRepository.fetchPollLives(null) }.getOrDefault(emptyList())
            _uiState.value = _uiState.value.copy(lives = lives)
        }
    }

    fun removeCandidate(entityId: String) {
        _uiState.value = _uiState.value.copy(
            candidates = _uiState.value.candidates.filterNot { it.id == entityId }
        )
    }

    /** 対象種別 (曲/アイドル/ユニット) を切り替えた時は候補を捨てる (種別をまたいだ候補は作れない)。 */
    fun clearCandidates() {
        _uiState.value = _uiState.value.copy(candidates = emptyList(), performanceIds = emptyList())
    }

    /** 作成に成功したら [onCreated] に新しいお題を渡す。失敗理由は uiState.errorMessage に出す。 */
    fun submit(
        title: String,
        description: String?,
        target: PollCardTarget,
        days: Int,
        scope: CommunityApi.PollCandidateScope,
        brandIds: Set<String>,
        hideInterim: Boolean,
        category: String?,
        onCreated: (CommunityApi.PollSummary) -> Unit
    ) {
        if (_uiState.value.isSubmitting) return
        _uiState.value = _uiState.value.copy(isSubmitting = true, errorMessage = null)
        viewModelScope.launch {
            val result = runCatching {
                api.createPoll(
                    title = title,
                    description = description,
                    targetType = pollTargetMeta(target).wire,
                    days = days,
                    candidateScope = scope,
                    // スコープ外の ID は送らない (サーバも無視するが、意図を body に出す)。
                    scopeBrandIds = brandIds.sorted(),
                    scopeEntityIds = _uiState.value.manualIds(target),
                    subject = _uiState.value.subject,
                    hideInterim = hideInterim,
                    category = category,
                )
            }.getOrElse { CommunityApi.PollCreateResult.Error(null) }

            when (result) {
                is CommunityApi.PollCreateResult.Success -> {
                    _uiState.value = _uiState.value.copy(isSubmitting = false)
                    onCreated(result.poll)
                }
                is CommunityApi.PollCreateResult.RateLimited -> _uiState.value = _uiState.value.copy(
                    isSubmitting = false,
                    errorMessage = L10n.Polls.createLimit.text()
                )
                is CommunityApi.PollCreateResult.Error -> _uiState.value = _uiState.value.copy(
                    isSubmitting = false,
                    errorMessage = result.message ?: L10n.Polls.createFailed.text()
                )
            }
            if (result !is CommunityApi.PollCreateResult.Success) loadQuota()
        }
    }
}
