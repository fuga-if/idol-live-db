package com.fugaif.imaslivedb.ui.search

import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.outlined.ChatBubbleOutline
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import com.fugaif.imaslivedb.ui.chatgpt.AssistantSheet
import com.fugaif.imaslivedb.ui.chatgpt.NaturalSearchSheet
import uniffi.imas_core.assistantAccepts
import uniffi.imas_core.naturalSearchAccepts
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import com.fugaif.imaslivedb.data.core.SnapshotUnavailableException
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.designsystem.ImasChipRow
import com.fugaif.imaslivedb.ui.designsystem.ImasFilterChip
import com.fugaif.imaslivedb.ui.navigation.TopLevelTab
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasText
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import androidx.compose.runtime.mutableIntStateOf
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve

/**
 * タブを跨いだ検索の引き継ぎ。iOS `Views/Search/CrossTabSearch.swift` の移植。
 *
 * ## なぜこれがあるか
 *
 * 以前は虫眼鏡 1 つで横断検索 ([SearchScreen]) を開いていた。検索を各一覧の中に
 * 入れてから、横断検索が単独で提供するものは「すべて」スコープだけになっていた —
 * 曲・アイドル・ライブ・歌詞は全部それぞれの一覧が持っている。しかも一覧側の方が
 * 強い (ブランド絞り込みや並び順と組み合わせられる)。
 *
 * 残っていた価値は「どのタブにあるか分からないものを探せる」ことだけなので、
 * 画面ごと畳んで、各一覧が「他のタブに N 件」を出す形に移した。
 */
object CrossTabSearch {
    // **Compose の状態で持つこと。** ただの `var` にしていたら、値は変わるのに
    // 再コンポーズが起きず、チップを押してもタブが切り替わらなかった
    // (iOS は @Observable なので動いていて、移植で落ちた差分)。
    private var _target by mutableStateOf<TopLevelTab?>(null)
    private var _generation by mutableIntStateOf(0)

    /** 移動先のタブ。ナビが拾って切り替え、受け取った一覧が null に戻す。 */
    val target: TopLevelTab? get() = _target

    /** 世代カウンタ。同じタブへ続けて渡したときも受け側が気づけるようにする。 */
    val generation: Int get() = _generation

    private var query: String = ""

    fun hand(query: String, to: TopLevelTab) {
        this.query = query
        _target = to
        _generation++
    }

    /**
     * 自分宛なら語を受け取る (受け取ったら消す)。
     * 消さないと、そのタブへ戻るたびに同じ語が入り直して、利用者が消した検索欄が
     * 勝手に復活する。
     */
    fun take(tab: TopLevelTab): String? {
        if (_target != tab) return null
        _target = null
        return query
    }
}

/**
 * 「他のタブに N 件」のチップ列。
 *
 * 件数はコアが数える (各一覧の絞り込みと同じ索引を通るので、押した先で数が変わらない)。
 * 0 件の種別は出さない。
 *
 * @param offersNaturalSearch 「文で探す」を出すか。楽曲の一覧は拾えない文のときだけ一覧の最後に
 *   「ChatGPTに聞く」を出すので、ここでは出さない (同じ行き先が 2 つ並ぶ)。
 */
@Composable
fun CrossTabCountChips(query: String, from: TopLevelTab, offersNaturalSearch: Boolean = true) {
    val context = LocalContext.current
    val repo = remember { AppModule.from(context).searchRepository }
    var counts by remember { mutableStateOf<CrossTabSearchCounts?>(null) }

    LaunchedEffect(query) {
        val needle = query.trim()
        if (needle.isEmpty()) {
            counts = null
            return@LaunchedEffect
        }
        // 数えるのはスナップショットの読み込みを待ってから。読み込めなければ出さない。
        counts = try {
            repo.crossTabCounts(needle)
        } catch (e: SnapshotUnavailableException) {
            null
        }
    }

    val suggestions = remember(counts, from) {
        val c = counts ?: return@remember emptyList()
        listOf(
            TopLevelTab.Events to c.events,
            TopLevelTab.Songs to c.songs,
            TopLevelTab.Idols to c.idols
        ).filter { (tab, n) -> tab != from && n > 0 }
    }
    // 語の一致で届かないもの (「去年の合同ライブに出たアイドル」) の行き先。ChatGPT とつないである人にだけ出す。
    // 受ける長さかどうかはコアが決める。
    val chatGpt by AppModule.from(context).chatGptPlanService.state.collectAsState()
    val showsNaturalSearch = offersNaturalSearch && chatGpt.canUsePlan && naturalSearchAccepts(query)
    var naturalSearch by remember { mutableStateOf<String?>(null) }
    // シートは早期 return より前に置く (検索中に 401 でトークンが消えても、シートは黙って消えない)。
    naturalSearch?.let { NaturalSearchSheet(initialQuery = it, onDismiss = { naturalSearch = null }) }
    // 「チャットで聞く」。文で探すと同じ条件 (つないである・受ける長さ) で、コアの assistantAccepts が決める。
    val offersAssistant = chatGpt.canUsePlan && assistantAccepts(query)
    var assistantOrder by remember { mutableStateOf<String?>(null) }
    assistantOrder?.let { AssistantSheet(initialOrder = it, onDismiss = { assistantOrder = null }) }
    if (suggestions.isEmpty() && !showsNaturalSearch && !offersAssistant) return

    ImasChipRow(modifier = Modifier.padding(vertical = DS.Space.gapTight)) {
        if (suggestions.isNotEmpty()) {
            // 上のスコープ列と同じ形の見出し。見出しが無いと、同じ見た目のチップ列が
            // 2 段あるだけになり、「絞り込む対象を変える」のか「別の画面へ移る」のかが読めない。
            ImasText(L10n.Search.crossTabTitle.resolve(), role = ImasTextRole.NOTE)
            suggestions.forEach { (tab, n) ->
                ImasFilterChip(label = L10n.Search.crossTabCount(tab = tab.label, count = n).resolve(), selected = false, onClick = {
                    CrossTabSearch.hand(query, tab)
                })
            }
        }
        if (showsNaturalSearch) {
            ImasFilterChip(label = L10n.Assistant.searchTitle.resolve(), selected = false, icon = Icons.Filled.Search, onClick = { naturalSearch = query })
        }
        if (offersAssistant) {
            ImasFilterChip(label = L10n.Search.askChat.resolve(), selected = false, icon = Icons.Outlined.ChatBubbleOutline, onClick = { assistantOrder = query })
        }
    }
}

/** 種別ごとの一致件数。コアの `SearchCounts` をアプリ側の型に写したもの。 */
data class CrossTabSearchCounts(
    val songs: Int = 0,
    val idols: Int = 0,
    val events: Int = 0
)
