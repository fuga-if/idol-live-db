package com.fugaif.imaslivedb.ui.ledger

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.automirrored.filled.OpenInNew
import androidx.compose.material.icons.filled.ContentPaste
import androidx.compose.material.icons.filled.Mic
import androidx.compose.material.icons.filled.UnfoldMore
import androidx.compose.material3.Button
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.fugaif.imaslivedb.data.model.Expense
import com.fugaif.imaslivedb.data.repository.LedgerShowOption
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.designsystem.ImasFormCard
import com.fugaif.imaslivedb.ui.designsystem.ImasFormTextArea
import com.fugaif.imaslivedb.ui.designsystem.ImasMetric
import com.fugaif.imaslivedb.ui.theme.ImasNumeralSize
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasRowChevron
import com.fugaif.imaslivedb.ui.designsystem.ImasSelectionMark
import com.fugaif.imaslivedb.ui.designsystem.ImasStepper
import com.fugaif.imaslivedb.ui.designsystem.ImasStep
import com.fugaif.imaslivedb.ui.designsystem.ImasStepList
import com.fugaif.imaslivedb.ui.designsystem.ImasSwitch
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.ui.theme.ImasType
import java.time.LocalDate
import uniffi.imas_core.StoreExpenseDraft
import uniffi.imas_core.StoreOrder
import uniffi.imas_core.StoreOrderItem
import uniffi.imas_core.StoreShowCandidate
import uniffi.imas_core.asobiOrderHistoryUrl
import uniffi.imas_core.expenseCategories
import uniffi.imas_core.expenseCategoryLabel
import uniffi.imas_core.formatYen
import uniffi.imas_core.monthLabel
import uniffi.imas_core.parseStoreOrders
import uniffi.imas_core.storeOrderExpenses
import uniffi.imas_core.storeOrderItemAmount

/** 画面で直せる注文 1 件 (含めるか・紐づけ先・品目ごとの費目と含めるか)。iOS `DraftOrder` と対。 */
private data class DraftOrder(
    val order: StoreOrder,
    val include: Boolean,
    val showId: String?,
    val eventId: String?,
)

/**
 * 通販の購入明細 (アソビストアの「購入完了のご連絡」メール) を貼り付けて、
 * グッズ代・チケット代をまとめて帳簿に入れるシート。iOS `StoreOrderImportView` の移植。
 *
 * 明細の読み方・費目の推し方・送料や値引きの寄せ方・記録済みの判定・紐づけ先の推し方は
 * **共有コア** (`domain/store_order.rs`) 一本。ここは貼り付けを受けて、
 * 返ってきた注文を見せて、選んだ分を書くだけ。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun StoreOrderImportSheet(
    /** 帳簿にある支出のメモ (同じ注文を 2 度入れないための判定に渡す)。 */
    existingNotes: List<String>,
    showOptions: List<LedgerShowOption>,
    onSave: (List<Expense>) -> Unit,
    onDismiss: () -> Unit,
) {
    val clipboard = LocalClipboardManager.current
    var text by remember { mutableStateOf("") }
    val drafts = remember { mutableStateListOf<DraftOrder>() }
    var pickingIndex by remember { mutableStateOf<Int?>(null) }
    // 書き終わるまで閉じないので、その間の二度押しで同じ注文が 2 セット入らないように止める。
    var saving by remember { mutableStateOf(false) }

    fun parse(value: String) {
        text = value
        val candidates = showOptions.map {
            StoreShowCandidate(showId = it.id, eventId = it.eventId, eventName = it.eventName, date = it.date)
        }
        drafts.clear()
        parseStoreOrders(value, LocalDate.now().toString(), candidates, existingNotes).forEach { order ->
            // 記録済みの注文・チケットだけの注文は最初から外しておく (判断はコア)。
            drafts += DraftOrder(order, order.includeByDefault, order.suggestedShowId, order.suggestedEventId)
        }
    }

    val planned: List<StoreExpenseDraft> = drafts.filter { it.include }
        .flatMap { storeOrderExpenses(it.order, it.showId, it.eventId) }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        containerColor = DS.bg,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
    ) {
        Column(Modifier.padding(horizontal = DS.Space.screen).padding(bottom = DS.Space.section)) {
            Text(L10n.Ledger.storeTitle.resolve(), style = ImasType.heading(17.sp, FontWeight.Bold), color = DS.ink)
            Spacer(Modifier.height(DS.Space.card))

            if (drafts.isEmpty()) {
                Column(
                    Modifier.heightIn(max = 560.dp).verticalScroll(rememberScrollState()),
                    verticalArrangement = Arrangement.spacedBy(DS.Space.header)
                ) {
                    GuideCard()
                    ImasNote(L10n.Ledger.storeMailNote.resolve())
                    ImasFormCard {
                        Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                            // 下の貼り付け欄は欄の部品が自分で余白を持つので、ボタンだけ寄せる。
                            OutlinedButton(
                                onClick = { clipboard.getText()?.text?.let(::parse) },
                                modifier = Modifier.padding(start = DS.Space.rowH, end = DS.Space.rowH, top = DS.Space.rowV)
                            ) {
                                Icon(Icons.Filled.ContentPaste, contentDescription = null)
                                Spacer(Modifier.width(DS.Space.gapTight))
                                Text(L10n.Ledger.storePasteButton.resolve())
                            }
                            ImasFormTextArea(
                                label = L10n.Ledger.storePaste.resolve(),
                                imprint = "PASTE",
                                text = text,
                                onTextChange = { parse(it) },
                                prompt = L10n.Ledger.storePastePrompt.resolve()
                            )
                        }
                    }
                    Text(
                        if (text.isNotEmpty()) {
                            L10n.Ledger.storeParseFailed.resolve()
                        } else {
                            L10n.Ledger.storeAmountNote.resolve()
                        },
                        style = ImasTextRole.NOTE.style,
                        color = if (text.isNotEmpty()) DS.danger else ImasTextRole.NOTE.color
                    )
                }
            } else {
                LazyColumn(Modifier.fillMaxWidth().heightIn(max = 520.dp)) {
                    drafts.forEachIndexed { index, draft ->
                        item(key = "order_$index") {
                            OrderCard(
                                draft = draft,
                                showLabel = draft.showId?.let { id -> showOptions.firstOrNull { it.id == id }?.label },
                                onChange = { drafts[index] = it },
                                onPickShow = { pickingIndex = index },
                            )
                        }
                    }
                    item {
                        TextButton(onClick = { text = ""; drafts.clear() }) { Text(L10n.Ledger.storeReset.resolve()) }
                    }
                }
            }

            Spacer(Modifier.height(DS.Space.gapLoose))
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                if (planned.isNotEmpty()) {
                    Column(Modifier.weight(1f)) {
                        Text(L10n.Ledger.storeTotal.resolve(), style = ImasTextRole.META.style, color = ImasTextRole.META.color)
                        Text(
                            formatYen(planned.sumOf { it.amount }),
                            style = ImasType.heading(17.sp, FontWeight.Bold),
                            color = DS.ink
                        )
                    }
                } else {
                    Spacer(Modifier.weight(1f))
                }
                TextButton(onClick = onDismiss) { Text(L10n.Common.actionCancel.resolve()) }
                Spacer(Modifier.width(DS.Space.gap))
                Button(
                    onClick = {
                        saving = true
                        onSave(planned.map {
                            Expense.make(it.date, it.category, it.amount, it.showId, it.eventId, it.note)
                        })
                    },
                    enabled = planned.isNotEmpty() && !saving
                ) { Text(if (planned.isEmpty()) L10n.Ledger.record.resolve() else L10n.Ledger.recordCount(count = planned.size).resolve()) }
            }
        }
    }

    pickingIndex?.let { index ->
        LedgerShowPickerSheet(
            options = showOptions,
            onPick = { option ->
                drafts.getOrNull(index)?.let { drafts[index] = it.copy(showId = option?.id, eventId = option?.eventId) }
                pickingIndex = null
            },
            onDismiss = { pickingIndex = null }
        )
    }
}

/** 手順の案内。購入履歴一覧の表をコピーするのが一番手早い (1 画面で全注文が出る)。iOS `guideCard` と対。 */
@Composable
private fun GuideCard() {
    val uriHandler = LocalUriHandler.current
    ImasFormCard {
        Column(Modifier.padding(horizontal = DS.Space.rowH, vertical = DS.Space.rowV), verticalArrangement = Arrangement.spacedBy(DS.Space.gapLoose)) {
            Text(L10n.Ledger.storeGuide.resolve(), style = ImasTextRole.SECTION_LABEL.style, color = ImasTextRole.SECTION_LABEL.color)
            ImasStepList(
                steps = listOf(
                    ImasStep(
                        title = L10n.Ledger.storeStepOpen.resolve(),
                        media = {
                            OutlinedButton(onClick = { uriHandler.openUri(asobiOrderHistoryUrl()) }) {
                                Icon(Icons.AutoMirrored.Filled.OpenInNew, contentDescription = null)
                                Spacer(Modifier.width(DS.Space.gapTight))
                                Text(L10n.Ledger.storeOpenHistory.resolve())
                            }
                        }
                    ),
                    ImasStep(title = L10n.Ledger.storeStepCopy.resolve()),
                    ImasStep(title = L10n.Ledger.storeStepPaste.resolve())
                )
            )
        }
    }
}

@Composable
private fun OrderCard(
    draft: DraftOrder,
    showLabel: String?,
    onChange: (DraftOrder) -> Unit,
    onPickShow: () -> Unit,
) {
    val order = draft.order
    Column(Modifier.padding(bottom = DS.Space.card), verticalArrangement = Arrangement.spacedBy(DS.Space.header)) {
        Text(
            "${longDate(order.date)}　${order.store}",
            style = ImasTextRole.SECTION_LABEL.style,
            color = ImasTextRole.SECTION_LABEL.color
        )
        ImasFormCard {
            Column(Modifier.padding(horizontal = DS.Space.rowH, vertical = DS.Space.rowV), verticalArrangement = Arrangement.spacedBy(DS.Space.rowGap)) {
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)) {
                        Text(
                            formatYen(order.paidTotal),
                            style = ImasType.text(17.sp, FontWeight.Bold).copy(fontFeatureSettings = "tnum"),
                            color = DS.ink
                        )
                        if (order.alreadyRecorded) {
                            Text(L10n.Ledger.storeAlreadyRecorded.resolve(), style = ImasTextRole.NOTE.style, color = DS.danger)
                        }
                        if (order.hasUnreadItems) {
                            Text(L10n.Ledger.storeUnreadItems.resolve(), style = ImasTextRole.NOTE.style, color = DS.danger)
                        }
                    }
                    ImasSwitch(checked = draft.include, onCheckedChange = { onChange(draft.copy(include = it)) })
                }
                if (draft.include) {
                    order.items.forEachIndexed { i, item ->
                        ItemRow(item) { updated ->
                            onChange(draft.copy(order = order.copy(items = order.items.toMutableList().also { it[i] = updated })))
                        }
                    }
                    if (order.adjustment != 0L) {
                        AdjustmentRow(order)
                    }
                    ShowRow(showLabel, onPickShow)
                }
            }
        }
        if (order.orderNumber.isNotEmpty()) {
            ImasNote(L10n.Ledger.storeOrderNumber(number = order.orderNumber).resolve())
        }
    }
}

@Composable
private fun ItemRow(item: StoreOrderItem, onChange: (StoreOrderItem) -> Unit) {
    var menuOpen by remember { mutableStateOf(false) }
    val categories = remember { expenseCategories() }
    Row(
        Modifier.fillMaxWidth(),
        verticalAlignment = Alignment.Top,
        horizontalArrangement = Arrangement.spacedBy(DS.Space.gap)
    ) {
        Box(
            Modifier
                .clickable(onClickLabel = if (item.included) L10n.Ledger.storeExcludeA11y.resolve() else L10n.Ledger.storeIncludeA11y.resolve()) {
                    onChange(item.copy(included = !item.included))
                }
                .semantics { contentDescription = if (item.included) L10n.Ledger.storeExcludeA11y.text() else L10n.Ledger.storeIncludeA11y.text() }
        ) {
            ImasSelectionMark(isSelected = item.included)
        }
        Column(Modifier.weight(1f)) {
            Text(
                item.name,
                style = ImasType.text(13.sp),
                color = if (item.included) DS.ink else DS.ink3,
                maxLines = 3
            )
            Spacer(Modifier.height(DS.Space.gapTight))
            Row(verticalAlignment = Alignment.CenterVertically) {
                Row(
                    Modifier.clickable(enabled = item.included) { menuOpen = true },
                    horizontalArrangement = Arrangement.spacedBy(DS.Space.gapTight),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(expenseCategoryLabel(item.category), style = ImasTextRole.VALUE.style, color = DS.ink2)
                    Icon(
                        Icons.Filled.UnfoldMore,
                        contentDescription = L10n.Ledger.storeCategoryA11y(category = expenseCategoryLabel(item.category)).resolve(),
                        tint = DS.ink3
                    )
                }
                DropdownMenu(expanded = menuOpen, onDismissRequest = { menuOpen = false }) {
                    categories.forEach { info ->
                        DropdownMenuItem(
                            text = { Text(info.label) },
                            onClick = { onChange(item.copy(category = info.category)); menuOpen = false }
                        )
                    }
                }
                Spacer(Modifier.weight(1f))
                Text(
                    if (item.quantity > 1u) L10n.Ledger.storeQuantityAmount(quantity = item.quantity.toInt(), amount = formatYen(item.subtotal)).resolve() else formatYen(item.subtotal),
                    style = ImasType.text(13.sp, FontWeight.SemiBold).copy(fontFeatureSettings = "tnum"),
                    color = if (item.included) DS.ink else DS.ink3,
                    textDecoration = if (item.included && item.recordedQuantity >= item.quantity) null else TextDecoration.LineThrough
                )
            }
            if (item.included && item.quantity > 1u) {
                Spacer(Modifier.height(DS.Space.gapTight))
                QuantityRow(item, onChange)
            }
        }
    }
}

/**
 * 同じ品を複数点買ったとき、自分の分の点数だけを記録する (友人の分と合わせて買った場合)。
 * 額は単価 × 点数 (計算はコア)。iOS `quantityRow`。
 */
@Composable
private fun QuantityRow(item: StoreOrderItem, onChange: (StoreOrderItem) -> Unit) {
    Row(
        Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.spacedBy(DS.Space.gap),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(L10n.Ledger.storeRecordQuantity.resolve(), style = ImasTextRole.VALUE.style, color = DS.ink2)
        Spacer(Modifier.weight(1f))
        if (item.recordedQuantity < item.quantity) {
            Text(
                formatYen(storeOrderItemAmount(item)),
                style = ImasTextRole.SECTION_LABEL.style.copy(fontFeatureSettings = "tnum"),
                color = DS.ink
            )
        }
        ImasMetric("${item.recordedQuantity}", unit = L10n.Ledger.storeQuantityUnit.resolve(), size = ImasNumeralSize.MEDIUM, emphasized = true)
        ImasStepper(
            label = L10n.Ledger.storeRecordQuantity.resolve(),
            value = item.recordedQuantity.toInt(),
            onValueChange = { onChange(item.copy(recordedQuantity = it.toUInt())) },
            range = 1..item.quantity.toInt()
        )
    }
}

@Composable
private fun AdjustmentRow(order: StoreOrder) {
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)) {
            Text(
                when {
                    order.hasUnreadItems -> L10n.Ledger.storeAdjustmentUnread.resolve()
                    order.adjustment > 0 -> L10n.Ledger.storeAdjustmentFee.resolve()
                    else -> L10n.Ledger.storeAdjustmentDiscount.resolve()
                },
                style = ImasType.text(13.sp),
                color = DS.ink
            )
            Text(L10n.Ledger.storeAdjustmentNote.resolve(), style = ImasTextRole.META.style, color = ImasTextRole.META.color)
        }
        Text(
            (if (order.adjustment > 0) "+" else "") + formatYen(order.adjustment),
            style = ImasType.text(13.sp, FontWeight.SemiBold).copy(fontFeatureSettings = "tnum"),
            color = DS.ink2
        )
    }
}

@Composable
private fun ShowRow(showLabel: String?, onPickShow: () -> Unit) {
    Row(
        Modifier.fillMaxWidth().clickable(onClick = onPickShow),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(DS.Space.gap)
    ) {
        Icon(Icons.Filled.Mic, contentDescription = null, tint = DS.ink3)
        Text(
            showLabel ?: L10n.Ledger.showNone.resolve(),
            style = ImasType.text(13.sp),
            color = if (showLabel == null) DS.ink2 else DS.ink,
            maxLines = 2,
            modifier = Modifier.weight(1f)
        )
        ImasRowChevron()
    }
}

private fun longDate(date: String): String {
    val parts = date.split("-").mapNotNull { it.toIntOrNull() }
    return if (parts.size == 3) L10n.Ledger.storeDate(year = parts[0].toString(), month = monthLabel(parts[1]), day = parts[2]).text() else date
}
