package com.fugaif.imaslivedb.ui.events

import android.app.Application
import android.content.Context
import android.util.Log
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import com.fugaif.imaslivedb.data.auth.AuthState
import com.fugaif.imaslivedb.data.community.SetlistLikeService
import com.fugaif.imaslivedb.data.local.localWrite
import com.fugaif.imaslivedb.data.model.AttendanceType
import com.fugaif.imaslivedb.data.model.Idol
import com.fugaif.imaslivedb.data.model.JstDay
import com.fugaif.imaslivedb.data.model.PerformerRow
import com.fugaif.imaslivedb.data.model.SetlistRow
import com.fugaif.imaslivedb.data.model.Show
import com.fugaif.imaslivedb.data.model.ShowTicket
import com.fugaif.imaslivedb.data.model.UserMark
import com.fugaif.imaslivedb.data.model.VenueDirectory
import com.fugaif.imaslivedb.data.repository.SetlistRowMetaResult
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.text
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.drop
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import uniffi.imas_core.GlowstickCount
import uniffi.imas_core.GlowstickShowSummary
import uniffi.imas_core.PerformerNameMode
import uniffi.imas_core.glowstickQuickKind
import uniffi.imas_core.SeenKind
import uniffi.imas_core.seenKind
import uniffi.imas_core.seenRemoteAttendanceType
import uniffi.imas_core.seenVenueAttendanceType
import uniffi.imas_core.SetlistDisplayMode
import uniffi.imas_core.SetlistDisplayModeOption
import uniffi.imas_core.SetlistRowMetaRecord
import uniffi.imas_core.ShowCollectionRecord
import uniffi.imas_core.setlistDisplayModeFromStored

data class SetlistSection(
    val sectionName: String,
    val items: List<SetlistRow>
)

data class SetlistUiState(
    val isLoading: Boolean = true,
    val show: Show? = null,
    /** キャラクターが出演する公演か (名義の出し方が変わる)。判定はコア。 */
    val isCharacterLive: Boolean = false,
    val brandId: String? = null,
    val setlist: List<SetlistRow> = emptyList(),
    /** 出演者が歌った行の id (音源再生の行は入らない。規則はコア)。 */
    val sungItemIds: Set<String> = emptySet(),
    val performersByItemId: Map<String, List<PerformerRow>> = emptyMap(),
    /**
     * 歌唱者のアイドル実体 (id → Idol)。セトリの行がアイコンの束 (写真か判子) を出すための
     * 略称 ([Idol.shortName]) を引く。歌唱者の判定・表示名そのものはコア/[PerformerRow] が正で、
     * ここはアイコン描画に要る実体を添えるだけ。
     */
    val idolsById: Map<String, Idol> = emptyMap(),
    /**
     * この公演の券種 (マスタ・生の行)。「どんな価格の券があったか」を出す。
     * 絞り込み・並び・価格帯の判断は画面側で共有コア (`ticketsForKind` 等) へ委ねる。
     */
    val tickets: List<ShowTicket> = emptyList(),
    /**
     * setlist_items.id → 行の添え物 (名義・ユニットの札・全員・何回目・いつぶり・自分の回収)。
     * **中身を決めるのは共有コア。** 画面はキーで引いて出すだけ。
     */
    val rowMetaByItemId: Map<String, SetlistRowMetaRecord> = emptyMap(),
    /**
     * 公演の頭に出す「自分の回収」の要約 (この公演で N 曲回収 / 未回収 N 曲)。
     * **出すかどうかも文言も共有コアが決める。** null なら何も出さない
     * (参加記録が無い人・回収の対象でない催し・シンプル表示)。
     */
    val collectionSummary: ShowCollectionRecord? = null,
    /** 公演が属するイベントの名前。パンくずの 2 段目と、セトリ編集の見出しに使う。 */
    val eventName: String = "",
    /** パンくずの 1 段目 (ブランドの短縮名)。 */
    val brandShortName: String? = null,
    /** 会場名を「公演日時点の名前」で出すための会場マスタ (改名前の公演は当時名)。 */
    val venues: VenueDirectory = VenueDirectory.EMPTY
) {
    /**
     * 区切りの塊。**どこで塊を切るかも見出しの文言も共有コアが決める**
     * (`rowMetaByItemId[id].startsSection` / `sectionHeading`)。ここは true の行で
     * 新しい塊を始めるだけで、`section` の生の値を隣と比べない。
     * 添え物が無い (まだ読めていない) ときは全体を 1 つの「本編」にする。
     */
    val sections: List<SetlistSection>
        get() {
            val result = mutableListOf<SetlistSection>()
            for (item in setlist) {
                val meta = rowMetaByItemId[item.id]
                if (result.isEmpty() || meta?.startsSection == true) {
                    result.add(SetlistSection(sectionName = meta?.sectionHeading ?: L10n.Events.setlistMainSection.text(), items = listOf(item)))
                } else {
                    val last = result.last()
                    result[result.lastIndex] = last.copy(items = last.items + item)
                }
            }
            return result
        }
}

/** 折ったサイリウムの本数 (参加レポのタブ)。 */
data class GlowstickState(
    /** 記録できる公演か (見た記録があり、始まった公演で、セトリがある)。 */
    val records: Boolean = false,
    val byItemId: Map<String, List<GlowstickCount>> = emptyMap(),
    val summary: GlowstickShowSummary? = null
)

/** この公演に付けた自分の記録 (見た記録・座席)。 */
data class ShowMarks(
    /** 参加マークの保存値そのまま。未参加は null、形態の無い旧データは空文字 (読み方はコアの `seenKind`)。 */
    val attendanceText: String? = null,
    /** 付いている参加形態 (複数可。空 = 不参加)。 */
    val attendance: List<AttendanceType> = emptyList(),
    /** 視聴済み (参加とは別の印で、回収に数えない。見た記録としては「配信・LVで見た」に読む)。 */
    val watchedOn: Boolean = false,
    val seat: String? = null
) {
    /** 参加と視聴済みを 1 つに読んだ見た記録 (読み方はコア)。 */
    val seen: SeenKind? get() = seenKind(attendanceText, watchedOn)
}

/**
 * 公演の画面の、1 日ぶん (1 公演) の読み込みと書き込み。読み込み (セトリ・出演者・添え物・会場マスタ・
 * 見た記録・👍・折ったサイリウム) と、見た記録・👍・本数の書き込みをここに集める。画面はこれを呼んで出すだけ。
 * 日 (DAY1・DAY2) を行き来しても読み直さないよう、公演ごとに 1 つ持つ。
 *
 * 書き込み (マーク・👍) はアプリのスコープで行う。画面のスコープだと、押した直後に
 * 画面を離れると途中で止まることがある。
 */
class SetlistViewModel(app: Application, private val showId: String) : AndroidViewModel(app) {

    private val module = AppModule.from(app)
    private val events = module.eventRepository
    private val marks = module.userMarkRepository
    private val likeService = module.setlistLikeService

    private val _uiState = MutableStateFlow(SetlistUiState())
    val uiState: StateFlow<SetlistUiState> = _uiState.asStateFlow()

    private val _marks = MutableStateFlow(ShowMarks())
    val showMarks: StateFlow<ShowMarks> = _marks.asStateFlow()

    /** セトリ行ごとに折ったサイリウムの本数と合計 (見た記録のある公演だけ読む)。 */
    private val _glowsticks = MutableStateFlow(GlowstickState())
    val glowsticks: StateFlow<GlowstickState> = _glowsticks.asStateFlow()

    /** 曲 ID → 👍 の集計と自分の 👍。 */
    private val _likes = MutableStateFlow<Map<String, SetlistLikeService.LikeEntry>>(emptyMap())
    val likes: StateFlow<Map<String, SetlistLikeService.LikeEntry>> = _likes.asStateFlow()

    /**
     * 表示の詳しさ。公演をまたいで端末に残す。「1 枚のスクショに収めたい」人は
     * 次の公演でも同じ見方をするので、画面を離れるたびに戻ると毎回押し直しになる。
     * 日ごとの ViewModel が同じ値を見るよう、持ち主は [SetlistViewPrefs] (アプリに 1 つ)。
     */
    val displayMode: StateFlow<SetlistDisplayMode> = SetlistViewPrefs.displayMode(app)

    /** ログイン誘導を出しているか (編集・👍 の導線、または 👍 がサーバに断られたとき)。 */
    private val _loginPrompt = MutableStateFlow(false)
    val loginPrompt: StateFlow<Boolean> = _loginPrompt.asStateFlow()

    val authState: StateFlow<AuthState> = module.authService.state

    /** 最後に頼まれた読み込みの設定。参加の付け外しや編集の保存の後に同じ設定で読み直す。 */
    private var lastRequest: LoadRequest? = null
    private var loadJob: Job? = null
    /** 会場マスタは小さく公演で変わらないので、この画面で 1 回だけ読む。 */
    private var venues: VenueDirectory? = null
    private val rowMetaCache = RowMetaCache()

    init {
        // 履歴の札・回収の札・要約を出すかどうかはコアが表示の詳しさで決めるので、変わったら読み直す
        // (ほかの日の画面で切り替えたときも)。
        viewModelScope.launch { displayMode.drop(1).collect { reload() } }
    }

    private data class LoadRequest(val nameMode: PerformerNameMode, val includeStreamInCollection: Boolean)

    /**
     * @param nameMode 歌唱者をどの名前で出すか。**行の添え物の中身が変わる**ので、
     *   設定が変わったら呼び直すこと (画面側が設定を鍵にした LaunchedEffect で呼ぶ)。
     * @param includeStreamInCollection 設定「配信参加も回収に含める」の現在値。
     *   **回収の答えが変わる**ので、変わったら呼び直すこと。
     *
     * 表示の詳しさ ([displayMode]) はこの ViewModel が持ち、変えたら自分で読み直す。
     * 履歴の札・回収の札・要約を出すかどうかもコアがこれで決める。
     */
    fun load(nameMode: PerformerNameMode, includeStreamInCollection: Boolean) {
        val request = LoadRequest(nameMode, includeStreamInCollection)
        lastRequest = request
        // 後から頼まれた読み込みが勝つ (先の読み込みが後から終わって古い値で上書きしない)。
        loadJob?.cancel()
        loadJob = viewModelScope.launch { fetch(request, displayMode.value) }
    }

    /** 最後と同じ設定で読み直す (参加の付け外し・セトリ編集の保存の後)。 */
    fun reload() {
        lastRequest?.let { load(it.nameMode, it.includeStreamInCollection) }
    }

    fun setDisplayMode(option: SetlistDisplayModeOption) = SetlistViewPrefs.setDisplayMode(getApplication(), option)

    private suspend fun fetch(request: LoadRequest, displayMode: SetlistDisplayMode) {
        val showInfo = events.fetchShowInfo(showId)
        val show = showInfo?.show
        val event = show?.eventId?.let { events.fetchEvent(it) }
        val brandId = event?.brandId
        // 画面の 2 つの半分 (曲と出演者) は同じ所有者から読む。DAO を直接叩くと
        // どちらの経路がいつ更新されるかがリポジトリの外に散り、片方だけ古い値を
        // 表示する事故に戻る。
        val setlist = events.fetchSetlist(showId)
        val sungItemIds = events.fetchSungItemIds(showId)
        // 曲ごとのグループ化と並びは共有コア (showSetlistPerformers) が持つ。
        val performersByItemId = events.fetchPerformersByItem(showId)
        // 歌唱者のアイコン (写真か判子) に要る略称 (Idol.shortName)。判断はしない単なる hydration。
        val performerIdolIds = performersByItemId.values.flatten().mapNotNull { it.idolId }.distinct()
        val idolsById = if (performerIdolIds.isEmpty()) {
            emptyMap()
        } else {
            module.idolRepository.fetchIdolsByIds(performerIdolIds).associateBy { it.id }
        }
        val tickets = module.showTicketRepository.forShow(showId)
        // 名義も「いつぶりか」も「自分の回収」も共有コアが決める。ここは受け取って配るだけ。
        // 読み直し (設定の切り替え等) が落ちても、同じ公演なら前の答えを残す
        // (消すと区切りの見出しが全部「本編」に潰れ、落ちたことが画面の形の変化として出る)。
        val rowMeta = try {
            rowMetaCache.loaded(showId, events.fetchSetlistRowMeta(
                showId, request.nameMode, displayMode, request.includeStreamInCollection
            ))
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            Log.e(TAG, "load_failed setlist_row_meta", e)
            rowMetaCache.failed(showId)
        }
        val brandShortName = brandId?.let { events.fetchBrand(it)?.shortName }
        val venueDirectory = venues ?: events.fetchVenueDirectory().also { venues = it }
        loadMarks()

        _uiState.value = SetlistUiState(
            isLoading = false,
            show = show,
            isCharacterLive = showInfo?.isCharacterLive == true,
            brandId = brandId,
            setlist = setlist,
            sungItemIds = sungItemIds,
            performersByItemId = performersByItemId,
            idolsById = idolsById,
            tickets = tickets,
            rowMetaByItemId = rowMeta.rowsByItemId,
            collectionSummary = rowMeta.collection,
            eventName = event?.name.orEmpty(),
            brandShortName = brandShortName,
            venues = venueDirectory
        )
        loadGlowsticks()
    }

    /** 本数と合計を読み直す。記録できるのは、見た記録があり、始まった公演で、セトリがあるとき (iOS `recordsGlowsticks`)。 */
    private suspend fun loadGlowsticks() {
        val state = _uiState.value
        val show = state.show
        val records = show != null && show.date <= JstDay.today() && _marks.value.seen != null && state.setlist.isNotEmpty()
        if (!records) {
            _glowsticks.value = GlowstickState()
            return
        }
        val byItem = marks.glowstickCounts(state.setlist.map { it.id })
        val summary = try {
            module.statsRepository.fetchGlowstickShowSummary(showId, marks.glowstickMarks())
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            Log.e(TAG, "load_failed glowstick_summary", e)
            null
        }
        _glowsticks.value = GlowstickState(records = true, byItemId = byItem, summary = summary)
    }

    /** 押して足す色 (コアの `glowstickQuickKind`) を [delta] 本だけ増減する。 */
    fun addQuickGlowstick(setlistItemId: String, delta: Int = 1) = write {
        localWrite(L10n.Events.writeGlowsticks.text()) { marks.addGlowstick(setlistItemId, glowstickQuickKind(), delta) } ?: return@write
        loadGlowsticks()
    }

    /** 色ごとの本数をまとめて書く (シートの ✓)。変わった色だけ渡す。 */
    fun setGlowsticks(setlistItemId: String, counts: Map<String, Int>, onSaved: () -> Unit) = write {
        localWrite(L10n.Events.writeGlowsticks.text()) {
            counts.forEach { (kind, count) -> marks.setGlowstick(setlistItemId, kind, count) }
        } ?: return@write
        loadGlowsticks()
        withContext(Dispatchers.Main) { onSaved() }
    }

    private suspend fun loadMarks() {
        _marks.value = ShowMarks(
            attendanceText = marks.attendanceText(UserMark.SHOW, showId),
            attendance = marks.attendedTypes(UserMark.SHOW, showId),
            watchedOn = marks.isOn(UserMark.SHOW, showId, UserMark.WATCHED),
            seat = marks.seat(UserMark.SHOW, showId)
        )
    }

    // 見た記録。保存の形は今の参加マークと視聴済みのまま (行を書き換える移行はしない)。
    // 何を書くかはコア (`seenVenueAttendanceType` / `seenRemoteAttendanceType`)。iOS `ShowReportController` と対。

    /** 「会場で見た」。座席は空でもよい。配信・LV の形態が付いていても残す (会場で見て配信も見た)。 */
    fun recordVenue(seat: String, onSaved: () -> Unit = {}) = writeRecord(L10n.Events.writeSeen.text(), onSaved) {
        val venue = AttendanceType.from(seenVenueAttendanceType()) ?: AttendanceType.LIVE
        marks.setAttendance(UserMark.SHOW, showId, venue, true)
        marks.setSeat(UserMark.SHOW, showId, seat)
    }

    /** 座席だけ直す。 */
    fun saveSeat(seat: String, onSaved: () -> Unit = {}) = writeRecord(L10n.Events.writeSeat.text(), onSaved) {
        marks.setSeat(UserMark.SHOW, showId, seat)
    }

    /** 「配信・LVで見た」。書く形態はコアが決める。会場の記録から替えるときは現地を外す。 */
    fun recordRemote(hasStreaming: Boolean?, hasLiveViewing: Boolean?) = writeRecord(L10n.Events.writeSeen.text()) {
        val remote = AttendanceType.from(seenRemoteAttendanceType(hasStreaming, hasLiveViewing)) ?: AttendanceType.STREAM
        val venue = AttendanceType.from(seenVenueAttendanceType()) ?: AttendanceType.LIVE
        val current = marks.attendedTypes(UserMark.SHOW, showId)
        // すでに配信か LV が付いていれば足さない (どちらで見たかの記録を上書きしない)。
        if (current.all { it == venue }) marks.setAttendance(UserMark.SHOW, showId, remote, true)
        if (venue in current) marks.setAttendance(UserMark.SHOW, showId, venue, false)
    }

    /** 見た記録を取り消す (参加の形態をすべて外し、視聴済みも外す)。座席と本数は残す。 */
    fun clearRecord() = writeRecord(L10n.Events.writeSeen.text()) {
        marks.clearAttendance(UserMark.SHOW, showId)
        if (marks.isOn(UserMark.SHOW, showId, UserMark.WATCHED)) marks.setOn(UserMark.SHOW, showId, UserMark.WATCHED, false)
    }

    /** 見た記録を変えると回収の札と要約・本数を残せるかが変わるので、書いたあとに読み直す。 */
    private fun writeRecord(action: String, onSaved: () -> Unit = {}, block: suspend () -> Unit) = write {
        localWrite(action) { block() } ?: return@write
        loadMarks()
        withContext(Dispatchers.Main) { onSaved() }
        // 読み直しは画面のスコープ (メインスレッド) で。画面を離れていれば読み直すものも無い。
        viewModelScope.launch { reload() }
    }

    /** 👍 の集計を取る。セトリが埋まっている公演だけ (画面がセトリの有無を鍵に呼ぶ)。 */
    fun refreshLikes() {
        viewModelScope.launch {
            _likes.value = likeService.fetch(showId).associateBy { it.songId }
        }
    }

    /**
     * 👍 のトグル。押した瞬間の状態から反転を決め、サーバが返した確定値で行を更新する。
     *
     * 送信前に「ログインしているか」を見て弾かないのは意図的 — セッション更新中の一瞬に
     * トークンが空になることがあり、そこで先回りして落とすと投票が無言で失敗する。
     * 認証が要るという判断はサーバの 401 に任せ、返ってきたときだけログイン誘導を出す。
     */
    fun toggleLike(songId: String) {
        val liked = _likes.value[songId]?.hasUserLiked == true
        write {
            try {
                val result = if (liked) likeService.unlike(showId, songId) else likeService.like(showId, songId)
                _likes.update { it + (result.songId to result) }
            } catch (e: SetlistLikeService.Unauthorized) {
                _loginPrompt.value = true
            } catch (e: Exception) {
                // 通信断などは黙る。次回 fetch で正しい状態に戻る。
            }
        }
    }

    fun requestLogin() {
        _loginPrompt.value = true
    }

    fun dismissLoginPrompt() {
        _loginPrompt.value = false
    }

    private fun write(block: suspend () -> Unit) {
        module.appScope.launch { block() }
    }

    companion object {
        private const val TAG = "SetlistViewModel"

        /** 公演ごとに 1 つ (画面は `viewModel(key = showId, factory = factory(showId))` で取る)。 */
        fun factory(showId: String): ViewModelProvider.Factory = viewModelFactory {
            initializer {
                SetlistViewModel(checkNotNull(this[ViewModelProvider.AndroidViewModelFactory.APPLICATION_KEY]), showId)
            }
        }
    }
}

/**
 * セトリの詳しさを端末に残す。画面をまたいで見方を保つためだけの設定。
 *
 * 3 値にする前は [KEY_SIMPLE] という Bool 1 つだった。新しい鍵がまだ無い端末は
 * その Bool から移行するが、**その判断はコア (setlistDisplayModeFromStored) が持つ**
 * — iOS と Android で別々に書くと片方だけ移行しそこねる。
 */
internal object SetlistViewPrefs {
    private const val PREFS_NAME = "setlist_view_prefs"
    private const val KEY_SIMPLE = "simple_mode"
    private const val KEY_MODE = "display_mode"

    @Volatile
    private var flow: MutableStateFlow<SetlistDisplayMode>? = null

    private fun prefs(context: Context) =
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    /** いまの表示の詳しさ (アプリに 1 つ。どの公演の画面も同じ値を見る)。 */
    fun displayMode(context: Context): StateFlow<SetlistDisplayMode> = state(context)

    private fun state(context: Context): MutableStateFlow<SetlistDisplayMode> =
        flow ?: synchronized(this) {
            flow ?: MutableStateFlow(
                prefs(context).let { setlistDisplayModeFromStored(it.getString(KEY_MODE, null), it.getBoolean(KEY_SIMPLE, false)) }
            ).also { flow = it }
        }

    /** 選ばれた保存値をそのまま書く (**序数で保存しない**。解釈はコア)。 */
    fun setDisplayMode(context: Context, option: SetlistDisplayModeOption) {
        prefs(context).edit().putString(KEY_MODE, option.raw).apply()
        state(context).value = option.mode
    }
}

/**
 * 行の添え物の最後の答えと、それがどの公演のものか (iOS `SetlistViewModel.rowMetaShowId` と同じ)。
 * 読み直しが落ちたとき、同じ公演なら前の答えを残し、別の公演なら持ち越さない (空にする)。
 */
internal class RowMetaCache {
    private var showId: String? = null
    private var result = SetlistRowMetaResult()

    /** 読めた答えを覚えて返す。 */
    fun loaded(showId: String, result: SetlistRowMetaResult): SetlistRowMetaResult {
        this.showId = showId
        this.result = result
        return result
    }

    /** 読み直しが落ちたときに出す答え。 */
    fun failed(showId: String): SetlistRowMetaResult {
        if (this.showId != showId) {
            this.showId = null
            result = SetlistRowMetaResult()
        }
        return result
    }
}

