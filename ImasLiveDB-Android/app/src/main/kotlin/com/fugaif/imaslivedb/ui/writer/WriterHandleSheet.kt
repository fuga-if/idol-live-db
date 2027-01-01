package com.fugaif.imaslivedb.ui.writer

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.Undo
import androidx.compose.material.icons.filled.AlternateEmail
import androidx.compose.material.icons.filled.Link
import androidx.compose.material.icons.filled.Schedule
import androidx.compose.material.icons.filled.SyncAlt
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import com.fugaif.imaslivedb.data.auth.WriterHandleService
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasFormBackdrop
import com.fugaif.imaslivedb.ui.designsystem.ImasFormCard
import com.fugaif.imaslivedb.ui.designsystem.ImasFormTextField
import com.fugaif.imaslivedb.ui.designsystem.ImasPass
import com.fugaif.imaslivedb.ui.designsystem.ImasPoint
import com.fugaif.imaslivedb.ui.designsystem.ImasPointList
import com.fugaif.imaslivedb.ui.designsystem.ImasSetupHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbar
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbarKind
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import uniffi.imas_core.HandleCheck
import uniffi.imas_core.writerHandleChangeCaution
import uniffi.imas_core.writerHandleChangeNote
import uniffi.imas_core.writerHandleCheckNote
import uniffi.imas_core.writerHandleClampInput
import uniffi.imas_core.writerHandleLocalCheck
import uniffi.imas_core.writerHandlePageUrl

/** 書き手の @ID の画面が出る場面 (iOS `WriterHandleSheet.Mode`)。 */
sealed interface WriterHandleMode {
    /** ログイン直後のチュートリアル。あとで、もできる。 */
    data object Welcome : WriterHandleMode
    /** ブログを初めて公開するとき。決めないと公開しない。 */
    data object BeforePublish : WriterHandleMode
    /** 設定から変える。[changeableAt] はサーバの次に変えられる日時 (null = 今変えられる)。 */
    data class Change(val changeableAt: String?) : WriterHandleMode
}

/**
 * 書き手の @ID を決める・変える画面 (iOS `WriterHandleSheet` の移植)。
 * 打っている @ID を入場証 ([ImasPass]) にそのまま刷って見せ、下の 1 行で使えるかを返す。
 * 形・言い方・日付の規則はコア (`writer_handle.rs`)。
 *
 * @param onFinish 決まった @ID (閉じたら null)。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun WriterHandleSheet(mode: WriterHandleMode, onFinish: (String?) -> Unit) {
    val context = LocalContext.current
    val module = remember { AppModule.from(context) }
    val service = module.writerHandleService
    val authState by module.authService.state.collectAsState()
    val current = authState.writerHandle
    val scope = rememberCoroutineScope()
    val haptics = LocalHapticFeedback.current

    var handle by remember { mutableStateOf(if (mode is WriterHandleMode.Change) current.orEmpty() else "") }
    var check by remember { mutableStateOf(HandleCheck.EMPTY) }
    var isSaving by remember { mutableStateOf(false) }
    var saveError by remember { mutableStateOf<String?>(null) }

    val changeNote = (mode as? WriterHandleMode.Change)?.let {
        writerHandleChangeNote(it.changeableAt, System.currentTimeMillis() / 1000)
    }
    val isLocked = changeNote?.canChangeNow == false
    val note = writerHandleCheckNote(check, handle)
    val canDecide = note.canSubmit && !isLocked && !isSaving

    // 打つたびに確かめる。打ち終わるのを少し待ってからサーバに聞く (キーが変わると前の問い合わせは取り消される)。
    LaunchedEffect(handle) {
        val local = writerHandleLocalCheck(handle)
        check = when {
            local != null -> local
            handle == current -> HandleCheck.CURRENT
            else -> {
                check = HandleCheck.CHECKING
                delay(350)
                service.check(handle)
            }
        }
        if (check == HandleCheck.AVAILABLE) haptics.performHapticFeedback(HapticFeedbackType.LongPress)
    }

    fun decide() {
        if (!canDecide) return
        isSaving = true
        scope.launch {
            try {
                val mine = service.save(handle)
                onFinish(mine.handle)
            } catch (e: WriterHandleService.SaveFailure) {
                saveError = e.message
                // 先に取られた・伏せていた → 入力の下の行も合わせる。
                check = service.check(handle)
            } finally {
                isSaving = false
            }
        }
    }

    val title = when (mode) {
        WriterHandleMode.Welcome -> L10n.Songs.writerTitle.resolve()
        WriterHandleMode.BeforePublish -> L10n.Songs.writerTitlePublish.resolve()
        is WriterHandleMode.Change -> L10n.Songs.writerTitleChange.resolve()
    }
    val message = when (mode) {
        WriterHandleMode.Welcome -> L10n.Songs.writerMessage.resolve()
        WriterHandleMode.BeforePublish -> L10n.Songs.writerMessagePublish.resolve()
        is WriterHandleMode.Change -> changeNote?.text.orEmpty()
    }
    val points = buildList {
        add(ImasPoint(Icons.Filled.Link, L10n.Songs.writerPointUrl.resolve()))
        when (mode) {
            WriterHandleMode.Welcome -> {
                add(ImasPoint(Icons.Filled.SyncAlt, L10n.Songs.writerPointChange.resolve()))
                add(ImasPoint(Icons.Filled.Schedule, L10n.Songs.writerPointLater.resolve()))
            }
            WriterHandleMode.BeforePublish ->
                add(ImasPoint(Icons.Filled.SyncAlt, L10n.Songs.writerPointChange.resolve()))
            is WriterHandleMode.Change -> add(ImasPoint(Icons.AutoMirrored.Filled.Undo, writerHandleChangeCaution()))
        }
    }
    val toolbar = when (mode) {
        WriterHandleMode.Welcome -> ImasSheetToolbarKind.Decide(
            canDecide = canDecide, isDeciding = isSaving, onLater = { onFinish(null) }, onDecide = { decide() }
        )
        else -> ImasSheetToolbarKind.Submit(
            canSubmit = canDecide, isSubmitting = isSaving, onCancel = { onFinish(null) }, onSubmit = { decide() }
        )
    }
    val shown = handle.ifEmpty { current.orEmpty() }

    ModalBottomSheet(
        onDismissRequest = { if (!isSaving) onFinish(null) },
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = DS.bg
    ) {
        ImasFormBackdrop {
            Column(Modifier.fillMaxWidth().padding(bottom = DS.Space.section)) {
                ImasSheetToolbar(toolbar)
                Column(
                    Modifier.padding(horizontal = DS.Space.screen),
                    verticalArrangement = Arrangement.spacedBy(DS.Space.gapLoose)
                ) {
                    ImasSetupHeader(icon = Icons.Filled.AlternateEmail, title = title, message = message)
                    ImasPass(
                        leftImprint = "WRITER PASS",
                        rightImprint = L10n.Songs.writerBlog.resolve(),
                        title = if (shown.isEmpty()) "@" else "@$shown",
                        subtitle = shown.takeIf { it.isNotEmpty() }?.let { writerHandlePageUrl(it).removePrefix("https://") },
                        modifier = Modifier.semantics {
                            contentDescription = if (shown.isEmpty()) L10n.Songs.writerNoneA11y.text() else L10n.Songs.writerCurrentA11y(id = shown).text()
                        }
                    )
                    Column(verticalArrangement = Arrangement.spacedBy(DS.Space.note)) {
                        ImasFormCard {
                            ImasFormTextField(
                                label = L10n.Songs.writerId.resolve(),
                                imprint = "ID",
                                text = handle,
                                onTextChange = { handle = writerHandleClampInput(it) },
                                prompt = "p_haruka",
                                prefix = "@",
                                isIdentifier = true,
                                enabled = !isLocked,
                                autofocus = !isLocked,
                                onDone = { decide() }
                            )
                        }
                        if (!isLocked) {
                            Text(
                                note.text,
                                style = ImasTextRole.META.style.copy(fontWeight = FontWeight.SemiBold),
                                color = when {
                                    note.isProblem -> DS.danger
                                    note.isOk -> DS.successInk
                                    else -> DS.ink2
                                },
                                modifier = Modifier
                                    .padding(horizontal = DS.Space.rowH)
                                    .semantics { liveRegion = LiveRegionMode.Polite }
                            )
                        }
                    }
                    ImasPointList(points)
                }
            }
        }
    }
    ImasErrorAlert(saveError, onDismiss = { saveError = null }, title = L10n.Songs.writerFailed.resolve())
}

/**
 * アプリのルートに 1 度だけ置く。ログイン直後の @ID 決め ([com.fugaif.imaslivedb.data.auth.AuthService.writerHandlePrompt]) と、
 * ブログを公開する前の @ID 決め ([WriterHandleService.publishGate]) を出す。
 */
@Composable
fun WriterHandlePromptHost() {
    val context = LocalContext.current
    val module = remember { AppModule.from(context) }
    val welcome by module.authService.writerHandlePrompt.collectAsState()
    val publishGate by module.writerHandleService.publishGate.collectAsState()
    when {
        publishGate != null -> WriterHandleSheet(WriterHandleMode.BeforePublish) { handle ->
            module.writerHandleService.finishPublishGate(handle)
        }
        welcome -> WriterHandleSheet(WriterHandleMode.Welcome) { module.authService.consumeWriterHandlePrompt() }
    }
}
