package com.fugaif.imaslivedb.ui.tags

import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasUndoBar
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import uniffi.imas_core.TagTargetKind
import uniffi.imas_core.TagVote
import uniffi.imas_core.tagAttachSummary
import uniffi.imas_core.tagDetachSummary

/** 付け終わったあとの帯。[undoIds] が空なら「元に戻す」の代わりに閉じるだけ。 */
data class TagAttachOutcome(val message: String, val undoIds: List<String>)

data class TagAttachState(
    val isWorking: Boolean = false,
    val outcome: TagAttachOutcome? = null,
    val errorTitle: String = L10n.Tags.attachFailed.text(),
    val errorMessage: String? = null,
)

/**
 * タグ詳細から逆向きに「このタグを曲・アイドル・ユニットに付ける」ときの送信と取り消し
 * (iOS `TagAttachModel`)。付ける通信は選んだ対象ごとに 1 回ずつ。結果の数え方と知らせの 1 行・
 * ランキングの票の足し引きはコア (`tagAttachSummary` / `tagVotesAfter`) が決める。
 *
 * @param attachOne 1 件付ける。票が新しく増えたら true、前から付けていたら false、失敗は null。
 * @param detachOne 1 件外す (自分の票だけ)。外せたら true。
 */
class TagAttacher(
    private val kind: TagTargetKind,
    private val attachOne: suspend (String) -> Boolean?,
    private val detachOne: suspend (String) -> Boolean,
) {
    private val _state = MutableStateFlow(TagAttachState())
    val state: StateFlow<TagAttachState> = _state.asStateFlow()

    /** 選んだ対象に付ける。新しく票が増えた ID を返す (ランキングに足す分)。 */
    suspend fun attach(ids: List<String>): List<String> {
        if (ids.isEmpty() || _state.value.isWorking) return emptyList()
        _state.value = _state.value.copy(isWorking = true)
        val attached = mutableListOf<String>()
        var already = 0
        var failed = 0
        for (id in ids) {
            when (runCatching { attachOne(id) }.getOrNull()) {
                true -> attached += id
                false -> already += 1
                null -> failed += 1
            }
        }
        val summary = tagAttachSummary(kind, attached.size.toUInt(), already.toUInt(), failed.toUInt())
        _state.value = if (summary.isError) {
            _state.value.copy(isWorking = false, errorTitle = L10n.Tags.attachFailed.text(), errorMessage = summary.message)
        } else {
            _state.value.copy(
                isWorking = false,
                outcome = TagAttachOutcome(summary.message, if (summary.undoable) attached.toList() else emptyList())
            )
        }
        return attached
    }

    /** 直前に付けたものを外す。外せた ID を返す (ランキングから引く分)。 */
    suspend fun undo(): List<String> {
        val current = _state.value.outcome
        if (current == null || current.undoIds.isEmpty() || _state.value.isWorking) {
            dismissOutcome()
            return emptyList()
        }
        _state.value = _state.value.copy(isWorking = true)
        val detached = current.undoIds.filter { runCatching { detachOne(it) }.getOrDefault(false) }
        val failed = current.undoIds.size - detached.size
        val summary = tagDetachSummary(kind, detached.size.toUInt(), failed.toUInt())
        _state.value = if (summary.isError) {
            _state.value.copy(isWorking = false, outcome = null, errorTitle = L10n.Tags.attachDetachFailed.text(), errorMessage = summary.message)
        } else {
            _state.value.copy(isWorking = false, outcome = TagAttachOutcome(summary.message, emptyList()))
        }
        return detached
    }

    fun dismissOutcome() {
        _state.value = _state.value.copy(outcome = null)
    }

    fun clearError() {
        _state.value = _state.value.copy(errorMessage = null)
    }
}

/** ランキングの行の (ID, 票数) から票を足し引きした並びを作る。並べ方はコア。 */
fun <R> List<R>.withVotes(
    added: List<String>,
    removed: List<String>,
    id: (R) -> String,
    votes: (R) -> Int,
): List<TagVote> =
    uniffi.imas_core.tagVotesAfter(
        map { TagVote(id(it), votes(it).coerceAtLeast(0).toUInt()) },
        added,
        removed,
    )

/**
 * 付けたあとの帯 (Scaffold の bottomBar に置く)。少し置いてから消える (iOS と同じ 6 秒)。
 */
@Composable
fun TagAttachUndoBar(state: TagAttachState, onUndo: () -> Unit, onDismiss: () -> Unit) {
    val outcome = state.outcome ?: return
    LaunchedEffect(outcome) {
        delay(6_000)
        onDismiss()
    }
    ImasUndoBar(
        label = outcome.message,
        onUndo = { if (outcome.undoIds.isEmpty()) onDismiss() else onUndo() },
        actionTitle = if (outcome.undoIds.isEmpty()) L10n.Common.actionClose.resolve() else L10n.Tags.attachUndo.resolve(),
    )
}

/** 1 つも付けられなかった (外せなかった) ときの警告。 */
@Composable
fun TagAttachErrorAlert(state: TagAttachState, onDismiss: () -> Unit) {
    ImasErrorAlert(message = state.errorMessage, onDismiss = onDismiss, title = state.errorTitle)
}
