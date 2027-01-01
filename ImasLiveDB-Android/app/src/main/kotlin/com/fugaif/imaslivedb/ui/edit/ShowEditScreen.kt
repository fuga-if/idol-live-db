package com.fugaif.imaslivedb.ui.edit

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import com.fugaif.imaslivedb.data.edit.EditApi
import com.fugaif.imaslivedb.data.edit.putClearable
import com.fugaif.imaslivedb.data.model.Show
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import kotlinx.coroutines.launch
import uniffi.imas_core.venueModeOptions

/** 出演形態。iOS `ShowEditView.performerTypes` と同じ 4 択 (空 = 未指定)。 */
private val PERFORMER_TYPES: List<Pair<String, String>>
    get() = listOf(
        "" to L10n.Events.editUnset.text(),
        "character" to "character",
        "cast" to "cast",
        "mixed" to "mixed",
        // MV 上映会など、誰も歌わない公演 (披露回数に数えない)。
        "screening" to "screening"
    )

/**
 * 公演 (Show) の新規作成 / 編集。iOS `ShowEditView` の移植。
 *
 * 新規作成は必ず親イベントの詳細画面から開く ([eventId] が必須のため)。
 * recordName はサーバ採番に任せる。
 *
 * @param original null なら新規作成。
 * @param eventId 親イベント ID。編集時は original.eventId と同じ値を渡すこと。
 * @param suggestedSortOrder 新規作成時の並び順初期値 (既存公演数を渡す想定)。
 */
@Composable
fun ShowEditScreen(
    original: Show? = null,
    eventId: String,
    suggestedSortOrder: Int = 0,
    onDismiss: () -> Unit,
    onSaved: (String) -> Unit
) {
    val master = original?.let { shown ->
        rememberMasterRow(shown, shown.id) { db, id -> db.showDao().masterShowsByIds(listOf(id)).firstOrNull() } ?: return
    }
    ShowEditForm(master, eventId, suggestedSortOrder, onDismiss, onSaved)
}

@Composable
private fun ShowEditForm(
    original: Show?,
    eventId: String,
    suggestedSortOrder: Int,
    onDismiss: () -> Unit,
    onSaved: (String) -> Unit
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val isCreate = original == null
    val key = original?.id ?: "new"

    var name by rememberSaveable(key) { mutableStateOf(original?.name ?: "") }
    var date by rememberSaveable(key) { mutableStateOf(original?.date ?: "") }
    var venue by rememberSaveable(key) { mutableStateOf(original?.venue ?: "") }
    var venueCity by rememberSaveable(key) { mutableStateOf(original?.venueCity ?: "") }
    var startTime by rememberSaveable(key) { mutableStateOf(original?.startTime ?: "") }
    var sortOrder by rememberSaveable(key) { mutableIntStateOf(original?.sortOrder ?: suggestedSortOrder) }
    var performerType by rememberSaveable(key) { mutableStateOf(original?.performerType ?: "") }
    var venueMode by rememberSaveable(key) { mutableStateOf(original?.venueMode ?: "") }

    var isSaving by remember { mutableStateOf(false) }
    var errorMessage by remember { mutableStateOf<String?>(null) }
    var requestedIssueUrl by remember { mutableStateOf<String?>(null) }
    var requestSent by remember { mutableStateOf(false) }

    // 会場の形態の選択肢 (保存値と文言は imas-core)。
    val venueModes = remember { venueModeOptions().map { it.raw to it.label } }

    fun save() {
        // 保存ボタンが無効に描き直される前の連打で 2 本目を送らない (追加だとサーバに 2 件できる)。
        if (isSaving) return
        val trimmedName = name.trim()
        val trimmedDate = date.trim()
        // iOS ShowEditView.save() と同条件: 公演名と日付が必須、日付は YYYY-MM-DD。
        if (trimmedName.isEmpty() || trimmedDate.isEmpty()) {
            errorMessage = L10n.Events.editNeedShowFields.text(); return
        }
        if (!isValidShowDate(trimmedDate)) {
            errorMessage = L10n.Events.editBadDate.text(); return
        }

        val fields = mutableMapOf<String, Any?>(
            "eventId" to eventId,
            "name" to trimmedName,
            "date" to trimmedDate,
            "sortOrder" to sortOrder
        )
        fields.putClearable("venue", venue, original?.venue)
        fields.putClearable("venueCity", venueCity, original?.venueCity)
        fields.putClearable("startTime", startTime, original?.startTime)
        fields.putClearable("performerType", performerType, original?.performerType)
        fields.putClearable("venueMode", venueMode, original?.venueMode)

        val op = EditApi.EditOperation(
            op = if (isCreate) EditApi.EditOp.CREATE else EditApi.EditOp.UPDATE,
            recordType = "Show",
            recordName = original?.id,
            fields = fields
        )

        isSaving = true
        scope.launch {
            val result = submitMasterEdit(
                context = context,
                ops = listOf(op),
                summary = if (isCreate) "公演追加" else "公演編集",
                fallbackRecordName = original?.id
            ) { resolvedId ->
                // venueId / hall / streamPlatform はフォームに無い列。copy で引き継がないと
                // Room の REPLACE で消え、会場の同一性 (venue_id) まで失われる。
                val saved = (original ?: emptyShow(resolvedId, eventId)).copy(
                    id = resolvedId,
                    eventId = eventId,
                    name = trimmedName,
                    date = trimmedDate,
                    venue = venue.nonEmptyTrimmed(),
                    venueCity = venueCity.nonEmptyTrimmed(),
                    startTime = startTime.nonEmptyTrimmed(),
                    sortOrder = sortOrder,
                    performerType = performerType.nonEmptyTrimmed(),
                    venueMode = venueMode.nonEmptyTrimmed()
                )
                AppModule.from(context).masterEditRepository.applyShow(saved)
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

    MasterEditScaffold(
        title = if (isCreate) L10n.Events.menuAddShow.resolve() else L10n.Events.editShowUpdate.resolve(),
        canSave = name.trim().isNotEmpty() && date.trim().isNotEmpty(),
        isSaving = isSaving,
        onCancel = onDismiss,
        onSave = { save() }
    ) {
        EditSection(L10n.Events.editBasic.resolve()) {
            if (original != null) EditReadonlyRow("ID", original.id)
            EditTextField(L10n.Events.editShowName.resolve(), name, { name = it })
            EditTextField(L10n.Events.editShowDate.resolve(), date, { date = it })
            EditTextField(L10n.Events.infoVenue.resolve(), venue, { venue = it })
            EditTextField(L10n.Events.editVenueCity.resolve(), venueCity, { venueCity = it })
            EditTextField(L10n.Events.editStartTime.resolve(), startTime, { startTime = it })
            EditStepperRow(L10n.Events.editSortOrder.resolve(), sortOrder, 0..999) { sortOrder = it }
            EditDropdownField(L10n.Events.editPerformerType.resolve(), PERFORMER_TYPES, performerType) { performerType = it }
            EditDropdownField(L10n.Events.editVenueMode.resolve(), venueModes, venueMode) { venueMode = it }
        }
    }

    errorMessage?.let { EditErrorDialog(it) { errorMessage = null } }

    if (requestSent) {
        EditRequestSentDialog(requestedIssueUrl) { requestSent = false; onDismiss() }
    }
}

/** 新規作成時の土台。フォームで埋める列以外は既定値にする。 */
private fun emptyShow(id: String, eventId: String) = Show(
    id = id,
    eventId = eventId,
    name = "",
    date = "",
    venue = null,
    venueCity = null,
    startTime = null,
    sortOrder = 0,
    performerType = null
)
