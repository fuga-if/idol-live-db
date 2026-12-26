package com.fugaif.imaslivedb.ui.songs

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.Undo
import androidx.compose.material.icons.filled.Flag
import androidx.compose.material.icons.filled.Visibility
import androidx.compose.material.icons.filled.VisibilityOff
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import com.fugaif.imaslivedb.data.lyrics.LyricsCredit
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.designsystem.ImasActionRow
import com.fugaif.imaslivedb.ui.designsystem.ImasActionRowKind
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasChoiceDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasCompletionAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasRowDivider
import com.fugaif.imaslivedb.ui.designsystem.ImasValueRow
import com.fugaif.imaslivedb.ui.theme.DS
import kotlinx.coroutines.launch
import uniffi.imas_core.ShowCreditInput
import uniffi.imas_core.ShowCreditLine
import uniffi.imas_core.lyricsCreditLine

/** 報告の理由 (サーバの LYRICS_REPORT_REASONS と同じ鍵)。 */
private val REPORT_REASONS: List<Pair<String, String>> get() = listOf(
    "copied" to L10n.Models.lyricsReportCopied.text(),
    "wrong" to L10n.Models.lyricsReportWrong.text(),
    "rights" to L10n.Models.lyricsReportRights.text(),
    "other" to L10n.Models.lyricsReportOther.text(),
)

/**
 * 歌詞の末尾の奥付と、報告・モデレーターの操作 (iOS LyricsColophon の移植)。
 * - 歌詞入力: 投稿で公開した人 (名前は本人が載せると選んだ人だけ。並びと「ほか N 人」はコア)。
 * - この歌詞を報告: 転載・誤り・削除の求めを運営に送る (本文は送らない)。
 * - モデレーター: 非公開 ⇄ 公開、投稿で上書きされる前の版に戻す。どれも本文は消さない。
 */
@Composable
fun LyricsColophon(
    songId: String,
    credit: LyricsCredit?,
    isDraft: Boolean,
    isSignedIn: Boolean,
    canModerate: Boolean,
    onChanged: () -> Unit,
    modifier: Modifier = Modifier
) {
    val api = AppModule.from(LocalContext.current).lyricsApi
    val scope = rememberCoroutineScope()
    var showReasons by remember { mutableStateOf(false) }
    var reportSent by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    var isWorking by remember { mutableStateOf(false) }

    fun run(action: suspend () -> Unit, after: () -> Unit = onChanged) {
        isWorking = true
        scope.launch {
            try {
                action()
                after()
            } catch (e: Exception) {
                error = e.message ?: L10n.Songs.colophonSendFailed.text()
            } finally {
                isWorking = false
            }
        }
    }

    val line = credit?.let { lyricsCreditLine(ShowCreditInput(it.names, it.total.coerceAtLeast(0).toUInt())) }

    Column(modifier, verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
        if (line != null) {
            ImasCardList { ImasValueRow(key = L10n.Events.creditRoleLyrics.resolve(), value = creditNames(line)) }
        }
        ImasCardList {
            ImasActionRow(
                title = L10n.Songs.colophonReport.resolve(),
                icon = Icons.Filled.Flag,
                isLoading = isWorking,
                onClick = { if (isSignedIn && !isWorking) showReasons = true }
            )
            if (canModerate) {
                ImasRowDivider()
                ImasActionRow(
                    title = if (isDraft) L10n.Songs.colophonPublish.resolve() else L10n.Songs.colophonUnpublish.resolve(),
                    icon = if (isDraft) Icons.Filled.Visibility else Icons.Filled.VisibilityOff,
                    kind = if (isDraft) ImasActionRowKind.STANDARD else ImasActionRowKind.DESTRUCTIVE,
                    onClick = { if (!isWorking) run({ api.setPublished(songId, isDraft) }) }
                )
                ImasRowDivider()
                ImasActionRow(
                    title = L10n.Songs.colophonRestore.resolve(),
                    icon = Icons.AutoMirrored.Filled.Undo,
                    onClick = { if (!isWorking) run({ api.restorePrevious(songId) }) }
                )
            }
        }
        ImasNote(L10n.Songs.colophonNote.resolve())
    }

    ImasChoiceDialog(
        title = L10n.Songs.colophonReport.resolve(),
        isPresented = showReasons,
        options = REPORT_REASONS,
        message = L10n.Songs.colophonReportMessage.resolve(),
        onPick = { key -> run({ api.report(songId, key) }, after = { reportSent = true }) },
        onDismiss = { showReasons = false }
    )
    ImasCompletionAlert(
        title = L10n.Songs.colophonSent.resolve(),
        message = if (reportSent) L10n.Songs.colophonSentMessage.resolve() else null,
        onDismiss = { reportSent = false }
    )
    ImasErrorAlert(error, onDismiss = { error = null }, title = L10n.Songs.colophonSendFailed.resolve())
}

/** 「A・B ほか 2 人」。名前を載せる人がいなければ「3 人」。 */
private fun creditNames(line: ShowCreditLine): String {
    val names = line.names.joinToString("・")
    val unnamed = line.unnamedCount.toInt()
    if (unnamed == 0) return names
    return if (names.isEmpty()) L10n.Design.peopleA11y(count = unnamed).text() else L10n.Events.creditNamesAnd(names = names, count = unnamed).text()
}
