package com.fugaif.imaslivedb.ui.games

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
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
import androidx.compose.ui.text.font.FontWeight
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.fugaif.imaslivedb.data.gacha.GachaOwnedTitle
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaTitleSummary
import com.fugaif.imaslivedb.ui.designsystem.ImasSelectableRow
import com.fugaif.imaslivedb.ui.theme.DS
import kotlinx.coroutines.launch
import uniffi.imas_core.GachaTitleEntry
import uniffi.imas_core.gachaKindId

// 集めた称号 (iOS `GachaTitlesView`) と、P名刺に付ける称号を選ぶ画面 (iOS `GachaTitlePickerView`)。

private fun GachaOwnedTitle?.isSame(e: GachaTitleEntry): Boolean = this != null && kind == gachaKindId(e.entry.kind) && id == e.entry.id

/** 集めた称号。押すと、その称号の中身と「名刺に付ける・外す」を下から出す。 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun GachaTitlesScreen(onBack: () -> Unit) {
    val context = LocalContext.current
    val repo = remember(context) { AppModule.from(context).gachaRepository }
    val worn by repo.worn.collectAsStateWithLifecycle()
    var selected by remember { mutableStateOf<GachaTitleEntry?>(null) }
    val wornMark = L10n.Design.gachaWorn.text()

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(L10n.Gacha.titlesCollected.resolve(), fontWeight = FontWeight.Bold) },
                navigationIcon = { IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, L10n.Common.actionBack.text()) } }
            )
        }
    ) { padding ->
        GachaTitleBrowser(Modifier.padding(padding), mark = { if (worn.isSame(it)) wornMark else null }, onSelect = { selected = it })
    }
    selected?.let { GachaTitleSheet(it, isWorn = worn.isSame(it)) { selected = null } }
}

/** 称号 1 つの中身。 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun GachaTitleSheet(title: GachaTitleEntry, isWorn: Boolean, onClose: () -> Unit) {
    val context = LocalContext.current
    val module = remember(context) { AppModule.from(context) }
    val repo = module.gachaRepository
    val scope = rememberCoroutineScope()
    var detail by remember(title.key) { mutableStateOf<String?>(null) }
    var sending by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    val entry = title.entry
    LaunchedEffect(title.key) {
        detail = runCatching { module.snapshotStoreProvider.query { it.gachaItemDetail(gachaKindId(entry.kind), entry.id) } }.getOrNull()
    }
    ModalBottomSheet(
        onDismissRequest = onClose, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true), containerColor = DS.bg
    ) {
        Column(
            Modifier.fillMaxWidth().padding(horizontal = DS.sp6).padding(bottom = DS.sp8), verticalArrangement = Arrangement.spacedBy(DS.sp6)
        ) {
            ImasGachaTitleSummary(
                title = entry.title, rarity = entry.rarity, art = remember(entry) { GachaArtStore.art(entry) }, detail = detail,
                note = (if (entry.rarity == null) L10n.Gacha.titlesMissing else L10n.Gacha.titlesCopies(count = title.count.toInt())).text()
            )
            repo.owned(entry.kind, entry.id)?.let { owned ->
                ImasButton(
                    title = (if (isWorn) L10n.Gacha.titlesTakeOff else L10n.Gacha.titlesWear).text(),
                    onClick = {
                        scope.launch {
                            sending = true
                            val ok = repo.wear(if (isWorn) null else owned)
                            sending = false
                            if (ok) onClose() else error = L10n.Gacha.errorWear.text()
                        }
                    },
                    role = if (isWorn) ImasButtonRole.SECONDARY else ImasButtonRole.PRIMARY, fillsWidth = true, isLoading = sending
                )
            }
        }
    }
    ImasErrorAlert(message = error, onDismiss = { error = null }, title = L10n.Gacha.errorWearTitle.text())
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun GachaTitlePickerScreen(onBack: () -> Unit) {
    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(L10n.Gacha.titlesTitle.resolve(), fontWeight = FontWeight.Bold) },
                navigationIcon = { IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, L10n.Common.actionBack.text()) } }
            )
        }
    ) { padding -> GachaTitlePickerContent(onDone = onBack, modifier = Modifier.padding(padding)) }
}

/** P名刺に付ける称号を選ぶ中身 (「付けない」と、集めた称号)。名刺の編集シートからも開く。一覧が自分で送るので、外側では送らない。 */
@Composable
fun GachaTitlePickerContent(onDone: () -> Unit, modifier: Modifier = Modifier) {
    val context = LocalContext.current
    val repo = remember(context) { AppModule.from(context).gachaRepository }
    val worn by repo.worn.collectAsStateWithLifecycle()
    val scope = rememberCoroutineScope()
    var error by remember { mutableStateOf<String?>(null) }
    val wornMark = L10n.Design.gachaWorn.text()
    fun wear(title: GachaOwnedTitle?) {
        scope.launch { if (repo.wear(title)) onDone() else error = L10n.Gacha.errorWear.text() }
    }
    Column(modifier.fillMaxSize()) {
        ImasCardList(Modifier.padding(horizontal = DS.sp6, vertical = DS.sp3)) {
            ImasSelectableRow(title = L10n.Gacha.titlesNone.resolve(), isSelected = worn == null, onClick = { wear(null) })
        }
        GachaTitleBrowser(
            Modifier.weight(1f), includesMissing = false, mark = { if (worn.isSame(it)) wornMark else null },
            onSelect = { e -> repo.owned(e.entry.kind, e.entry.id)?.let { wear(it) } }
        )
    }
    ImasErrorAlert(message = error, onDismiss = { error = null }, title = L10n.Gacha.errorWearTitle.text())
}
