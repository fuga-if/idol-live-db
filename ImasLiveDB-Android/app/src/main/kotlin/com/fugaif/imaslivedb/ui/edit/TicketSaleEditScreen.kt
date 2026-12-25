package com.fugaif.imaslivedb.ui.edit

import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import com.fugaif.imaslivedb.data.edit.EditApi
import com.fugaif.imaslivedb.data.edit.putClearable
import com.fugaif.imaslivedb.data.model.Show
import com.fugaif.imaslivedb.data.model.Vocab
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.designsystem.ImasActionRow
import com.fugaif.imaslivedb.ui.designsystem.ImasActionRowKind
import com.fugaif.imaslivedb.ui.designsystem.ImasConfirmDestructive
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasSelectableRow
import kotlinx.coroutines.launch
import uniffi.imas_core.TicketSale
import uniffi.imas_core.TicketSaleDraft
import uniffi.imas_core.TicketSaleKind
import uniffi.imas_core.normalizeTicketSaleMoment
import uniffi.imas_core.ticketSaleIssueMessage
import uniffi.imas_core.ticketSaleKindRaw
import uniffi.imas_core.validateTicketSaleDraft

/**
 * チケット受付 (TicketSale) の新規作成 / 編集 / 削除。iOS `TicketSaleEditView` の移植。
 *
 * 判定・並び・検査の文言は一切ここに持たせない。入力検査 ([validateTicketSaleDraft]) と
 * その文言 ([ticketSaleIssueMessage]) は共有コアが持ち、ここは材料を集めて 1 回呼ぶだけ。
 * 新規作成は必ず親イベントの編集画面から開く ([eventId] が必須のため)。
 *
 * @param original null なら新規作成。
 * @param eventId 親イベント ID。編集時は original.eventId と同じ値を渡すこと。
 * @param suggestedSortOrder 新規作成時の並び順初期値 (既存受付数を渡す想定)。
 */
@Composable
fun TicketSaleEditScreen(
    eventId: String,
    original: TicketSale? = null,
    suggestedSortOrder: Int = 0,
    onDismiss: () -> Unit,
    onSaved: (String) -> Unit,
    onDeleted: () -> Unit = {}
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val isCreate = original == null
    val key = original?.id ?: "new"

    // TicketSaleKind の raw 値はコアが決める (lottery / first_come / resale / same_day)。
    // 表示名だけコアの vocabulary から引き、選択肢の並びは enum の宣言順に揃える。
    val kindByRaw = remember { TicketSaleKind.entries.associateBy { ticketSaleKindRaw(it) } }
    val kindOptions = remember {
        TicketSaleKind.entries.map { k ->
            val raw = ticketSaleKindRaw(k)
            raw to (Vocab.ticketSaleKind(raw)?.label ?: raw)
        }
    }
    fun kindOf(raw: String): TicketSaleKind = kindByRaw[raw] ?: TicketSaleKind.LOTTERY

    var kindRaw by rememberSaveable(key) { mutableStateOf(original?.let { ticketSaleKindRaw(it.kind) } ?: kindOptions.first().first) }
    var name by rememberSaveable(key) { mutableStateOf(original?.name ?: "") }
    var startsAt by rememberSaveable(key) { mutableStateOf(original?.startsAt ?: "") }
    var endsAt by rememberSaveable(key) { mutableStateOf(original?.endsAt ?: "") }
    var resultAt by rememberSaveable(key) { mutableStateOf(original?.resultAt ?: "") }
    var url by rememberSaveable(key) { mutableStateOf(original?.url ?: "") }
    var note by rememberSaveable(key) { mutableStateOf(original?.note ?: "") }
    var sourceUrl by rememberSaveable(key) { mutableStateOf(original?.sourceUrl ?: "") }
    var sortOrder by rememberSaveable(key) { mutableStateOf(original?.sortOrder?.toInt() ?: suggestedSortOrder) }
    // 空 = 全公演対象。Set は既定の Saver が無いので rememberSaveable ではなく remember にする
    // (設定変更での復元は諦めるが、公演の選び直しは軽い操作なので実害は小さい)。
    var selectedShowIds by remember(key) { mutableStateOf(original?.showIds?.toSet() ?: emptySet()) }

    var shows by remember { mutableStateOf<List<Show>>(emptyList()) }
    var isSaving by remember { mutableStateOf(false) }
    var errorMessage by remember { mutableStateOf<String?>(null) }
    var requestedIssueUrl by remember { mutableStateOf<String?>(null) }
    var requestSent by remember { mutableStateOf(false) }
    var showDeleteConfirm by remember { mutableStateOf(false) }

    // 渡された行の名前は表示言語の表記のことがある。送るのは DB の表記なので読み直す。
    LaunchedEffect(key) {
        if (original == null || name != original.name) return@LaunchedEffect
        val master = runCatching { AppModule.from(context).database.showTicketDao().masterSaleName(original.id) }.getOrNull()
        if (master != null && name == original.name) name = master
    }

    LaunchedEffect(eventId) {
        shows = runCatching { AppModule.from(context).eventRepository.fetchShows(eventId) }.getOrDefault(emptyList())
    }

    /** ゆるい表記 ("2026/4/12 23:59" 等) をコアの正規形に直す。直せなければそのまま渡し、検査に任せる。 */
    fun normalizedMoment(raw: String): String? {
        val trimmed = raw.trim()
        if (trimmed.isEmpty()) return null
        return normalizeTicketSaleMoment(trimmed) ?: trimmed
    }

    // Set は保存のたびに並びが変わりうる (L6)。公演の並び順 (shows の取得順) で並べてから送る。
    fun orderedShowIds(): List<String> = shows.map { it.id }.filter { selectedShowIds.contains(it) }

    fun buildDraft(): TicketSaleDraft = TicketSaleDraft(
        eventId = eventId,
        showIds = orderedShowIds(),
        kind = kindOf(kindRaw),
        name = name.trim(),
        startsAt = normalizedMoment(startsAt),
        endsAt = normalizedMoment(endsAt),
        resultAt = normalizedMoment(resultAt),
        url = url.trim().ifEmpty { null },
        note = note.trim().ifEmpty { null },
        sourceUrl = sourceUrl.trim(),
        sortOrder = sortOrder.toLong()
    )

    fun save() {
        // 保存ボタンが無効に描き直される前の連打で 2 本目を送らない (追加だとサーバに 2 件できる)。
        if (isSaving) return
        val draft = buildDraft()
        val issues = validateTicketSaleDraft(draft, shows.map { it.id })
        if (issues.isNotEmpty()) {
            errorMessage = issues.joinToString("\n") { ticketSaleIssueMessage(it) }
            return
        }

        val fields = mutableMapOf<String, Any?>(
            "eventId" to draft.eventId,
            "kind" to ticketSaleKindRaw(draft.kind),
            "name" to draft.name,
            "sourceUrl" to draft.sourceUrl,
            "sortOrder" to draft.sortOrder
        )
        fields.putClearable(
            "showIds",
            draft.showIds.joinToString(","),
            original?.showIds?.takeIf { it.isNotEmpty() }?.joinToString(",")
        )
        fields.putClearable("startsAt", draft.startsAt.orEmpty(), original?.startsAt)
        fields.putClearable("endsAt", draft.endsAt.orEmpty(), original?.endsAt)
        fields.putClearable("resultAt", draft.resultAt.orEmpty(), original?.resultAt)
        fields.putClearable("url", draft.url.orEmpty(), original?.url)
        fields.putClearable("note", draft.note.orEmpty(), original?.note)

        val op = EditApi.EditOperation(
            op = if (isCreate) EditApi.EditOp.CREATE else EditApi.EditOp.UPDATE,
            recordType = "TicketSale",
            recordName = original?.id,
            fields = fields
        )

        isSaving = true
        scope.launch {
            val result = submitMasterEdit(
                context = context,
                ops = listOf(op),
                summary = if (isCreate) "チケット受付追加" else "チケット受付編集",
                fallbackRecordName = original?.id
            ) { resolvedId ->
                val row = com.fugaif.imaslivedb.data.model.TicketSale(
                    id = resolvedId,
                    eventId = draft.eventId,
                    showIds = draft.showIds.takeIf { it.isNotEmpty() }?.joinToString(","),
                    kind = ticketSaleKindRaw(draft.kind),
                    name = draft.name,
                    startsAt = draft.startsAt,
                    endsAt = draft.endsAt,
                    resultAt = draft.resultAt,
                    url = draft.url,
                    note = draft.note,
                    sourceUrl = draft.sourceUrl,
                    sortOrder = draft.sortOrder
                )
                AppModule.from(context).masterEditRepository.applyTicketSale(row)
            }
            isSaving = false
            when (result) {
                is MasterEditSubmitResult.Applied -> onSaved(result.recordName)
                is MasterEditSubmitResult.Requested -> {
                    requestedIssueUrl = result.issueUrl
                    requestSent = true
                }
                is MasterEditSubmitResult.Failed -> errorMessage = result.message
            }
        }
    }

    fun delete() {
        val id = original?.id ?: return
        val op = EditApi.EditOperation(op = EditApi.EditOp.DELETE, recordType = "TicketSale", recordName = id)
        isSaving = true
        scope.launch {
            val result = submitMasterEdit(
                context = context,
                ops = listOf(op),
                summary = "チケット受付削除",
                fallbackRecordName = id
            ) {
                AppModule.from(context).masterEditRepository.deleteTicketSale(id)
            }
            isSaving = false
            when (result) {
                is MasterEditSubmitResult.Applied -> onDeleted()
                is MasterEditSubmitResult.Requested -> {
                    requestedIssueUrl = result.issueUrl
                    requestSent = true
                }
                is MasterEditSubmitResult.Failed -> errorMessage = result.message
            }
        }
    }

    MasterEditScaffold(
        title = if (isCreate) L10n.Events.infoSalesAdd.resolve() else L10n.Events.saleEditUpdate.resolve(),
        canSave = name.trim().isNotEmpty() && sourceUrl.trim().isNotEmpty(),
        isSaving = isSaving,
        onCancel = onDismiss,
        onSave = { save() }
    ) {
        EditSection(L10n.Events.editBasic.resolve()) {
            if (original != null) EditReadonlyRow("ID", original.id)
            EditDropdownField(L10n.Events.editKind.resolve(), kindOptions, kindRaw) { kindRaw = it }
            EditTextField(L10n.Events.saleEditNameField.resolve(), name, { name = it })
        }
        EditSection(
            L10n.Events.saleEditShows.resolve(),
            footer = L10n.Events.saleEditAllShowsFooter.resolve()
        ) {
            if (shows.isEmpty()) {
                ImasNote(L10n.Events.saleEditShowsFailed.resolve())
            } else {
                shows.forEach { show ->
                    ImasSelectableRow(
                        title = "${show.name} ・ ${show.date.take(10)}",
                        isSelected = selectedShowIds.contains(show.id),
                        onClick = {
                            selectedShowIds = if (selectedShowIds.contains(show.id)) {
                                selectedShowIds - show.id
                            } else {
                                selectedShowIds + show.id
                            }
                        }
                    )
                }
            }
        }
        EditSection(
            L10n.Events.saleEditDates.resolve(),
            footer = L10n.Events.saleEditDatesFormat.resolve()
        ) {
            EditTextField(L10n.Events.saleEditStarts.resolve(), startsAt, { startsAt = it })
            EditTextField(L10n.Events.saleEditEnds.resolve(), endsAt, { endsAt = it })
            EditTextField(L10n.Events.saleEditResultField.resolve(), resultAt, { resultAt = it })
        }
        EditSection(L10n.Design.cardLinks.resolve()) {
            EditTextField(L10n.Events.saleEditUrl.resolve(), url, { url = it })
            EditTextField(L10n.Events.saleEditSourceUrl.resolve(), sourceUrl, { sourceUrl = it })
            EditTextField(L10n.Components.note.resolve(), note, { note = it }, singleLine = false, minLines = 2)
        }
        EditSection(L10n.Events.editSortOrder.resolve()) {
            EditStepperRow(L10n.Events.editSortOrder.resolve(), sortOrder, 0..999) { sortOrder = it }
        }
        if (!isCreate) {
            EditSection(L10n.Community.opDelete.resolve()) {
                ImasActionRow(
                    title = L10n.Events.saleEditDelete.resolve(),
                    onClick = { showDeleteConfirm = true },
                    kind = ImasActionRowKind.DESTRUCTIVE
                )
            }
        }
    }

    errorMessage?.let { EditErrorDialog(it) { errorMessage = null } }

    if (requestSent) {
        EditRequestSentDialog(requestedIssueUrl) { requestSent = false; onDismiss() }
    }

    ImasConfirmDestructive(
        title = L10n.Events.saleEditDeleteAskTitle.resolve(),
        isPresented = showDeleteConfirm,
        onDismiss = { showDeleteConfirm = false },
        onConfirm = { delete() },
        actionTitle = L10n.Community.opDelete.resolve(),
        message = L10n.Events.saleEditDeleteAskMessage.resolve()
    )
}
