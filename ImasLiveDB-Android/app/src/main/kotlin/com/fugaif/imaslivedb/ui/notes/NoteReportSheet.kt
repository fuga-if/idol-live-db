package com.fugaif.imaslivedb.ui.notes

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import com.fugaif.imaslivedb.data.community.NoteApi
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasFormCard
import com.fugaif.imaslivedb.ui.designsystem.ImasFormPage
import com.fugaif.imaslivedb.ui.designsystem.ImasFormTextArea
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasSelectableRow
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbar
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbarKind
import kotlinx.coroutines.launch
import uniffi.imas_core.noteModerationRejectionMessage
import uniffi.imas_core.noteModerationTexts
import uniffi.imas_core.noteReportReasons

/**
 * ブログの通報シート。理由を 1 つ選び、詳しく書くのは任意 (お題の通報シートと同じ形)。iOS `NoteReportSheet` と対。
 * 理由の並び・言葉・断られたときの言い方はコア。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun NoteReportSheet(noteId: String, onDismiss: () -> Unit, onReported: () -> Unit) {
    val context = LocalContext.current
    val api = remember { AppModule.from(context).noteApi }
    val reasons = remember { noteReportReasons() }
    val texts = remember { noteModerationTexts() }
    var reason by remember { mutableStateOf(reasons.firstOrNull()?.wire ?: "other") }
    var detail by remember { mutableStateOf("") }
    var isSending by remember { mutableStateOf(false) }
    var alreadyReported by remember { mutableStateOf(false) }
    var errorMessage by remember { mutableStateOf<String?>(null) }
    val scope = rememberCoroutineScope()

    // 一覧で自分のものと分からなかったときのため、サーバにも訊く。
    LaunchedEffect(noteId) {
        val state = runCatching { api.viewerState(noteId) }.getOrNull() ?: return@LaunchedEffect
        if (state.mine) {
            errorMessage = noteModerationRejectionMessage(400u, """{"error":"cannot report your own note"}""")
        }
        alreadyReported = state.reported || state.mine
    }

    ModalBottomSheet(
        onDismissRequest = { if (!isSending) onDismiss() },
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    ) {
        Column(Modifier.fillMaxWidth()) {
            ImasSheetToolbar(kind = ImasSheetToolbarKind.Read(onClose = onDismiss), title = texts.reportTitle)
            ImasErrorAlert(message = errorMessage, onDismiss = { errorMessage = null }, title = texts.reportFailedTitle)
            ImasFormPage(Modifier.weight(1f, fill = false)) {
                ImasSectionHeader(title = texts.reportLead, tight = true)
                ImasCardList(items = reasons, key = { it.wire }) { item ->
                    ImasSelectableRow(title = item.label, isSelected = reason == item.wire, isSingle = true, onClick = { reason = item.wire })
                }
                ImasFormCard {
                    ImasFormTextArea(
                        label = texts.reportDetailLabel, text = detail, onTextChange = { detail = it },
                        prompt = texts.reportDetailPlaceholder, imprint = null, icon = null, limit = DETAIL_LIMIT
                    )
                }
                if (alreadyReported) ImasNote(texts.alreadyReported)
                ImasButton(
                    title = texts.reportButton,
                    onClick = {
                        isSending = true
                        scope.launch {
                            try {
                                api.report(noteId, reason, detail)
                                onDismiss()
                                onReported()
                            } catch (e: NoteApi.Failure) {
                                errorMessage = e.message
                            } finally {
                                isSending = false
                            }
                        }
                    },
                    role = ImasButtonRole.DESTRUCTIVE,
                    size = ImasButtonSize.LARGE,
                    isLoading = isSending,
                    enabled = !alreadyReported
                )
                ImasNote(texts.reportRule)
            }
        }
    }
}

/** 詳しく書く欄の字数 (iOS と同じ)。 */
private const val DETAIL_LIMIT = 500
