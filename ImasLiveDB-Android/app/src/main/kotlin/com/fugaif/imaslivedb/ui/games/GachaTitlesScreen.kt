package com.fugaif.imaslivedb.ui.games

import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.ConfirmationNumber
import androidx.compose.material.icons.filled.MilitaryTech
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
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
import com.fugaif.imaslivedb.data.gacha.GachaRepository
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasChoiceDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaTitleGroupCard
import com.fugaif.imaslivedb.ui.designsystem.ImasLoadingState
import com.fugaif.imaslivedb.ui.designsystem.ImasPage
import com.fugaif.imaslivedb.ui.designsystem.ImasSelectableRow
import com.fugaif.imaslivedb.ui.designsystem.ImasSetupHeader
import kotlinx.coroutines.launch
import uniffi.imas_core.GachaTitleRow
import uniffi.imas_core.gachaKindTag
import uniffi.imas_core.gachaRarityLabel

// 集めた称号 (iOS `GachaTitlesView`) と、P名刺に付ける称号を選ぶ画面 (iOS `GachaTitlePickerView`)。

private fun GachaRepository.owned(row: GachaTitleRow): GachaOwnedTitle? =
    titles.value.firstOrNull { it.id == row.id && it.rarity == gachaRarityLabel(row.rarity) && gachaKindTag(it.kind) == row.kindTag }

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun GachaTitlesScreen(onBack: () -> Unit) {
    val context = LocalContext.current
    val repo = remember(context) { AppModule.from(context).gachaRepository }
    val titles by repo.titles.collectAsStateWithLifecycle()
    val worn by repo.worn.collectAsStateWithLifecycle()
    val loaded by repo.titlesLoaded.collectAsStateWithLifecycle()
    val scope = rememberCoroutineScope()
    var target by remember { mutableStateOf<GachaTitleRow?>(null) }
    var error by remember { mutableStateOf<String?>(null) }
    LaunchedEffect(Unit) { repo.refresh() }
    val groups = remember(titles, worn) { repo.titleGroups() }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("称号", fontWeight = FontWeight.Bold) },
                navigationIcon = { IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, "戻る") } }
            )
        }
    ) { padding ->
        ImasPage(modifier = Modifier.padding(padding)) {
            ImasSetupHeader(icon = Icons.Filled.MilitaryTech, title = "称号")
            when {
                !loaded -> ImasLoadingState()
                titles.isEmpty() -> ImasEmptyState(
                    icon = Icons.Filled.ConfirmationNumber, title = "まだ称号がありません",
                    message = "ガチャを引くと、曲・アイドル・ユニット・公演の称号が当たります"
                )
                else -> groups.forEach { g -> ImasGachaTitleGroupCard(g) { target = it } }
            }
        }
    }

    val row = target
    ImasChoiceDialog(
        title = row?.title ?: "",
        isPresented = row != null,
        options = listOf("wear" to if (row?.isWorn == true) "名刺から外す" else "名刺に付ける"),
        onPick = {
            val r = row ?: return@ImasChoiceDialog
            target = null
            scope.launch {
                val ok = if (r.isWorn) repo.wear(null) else repo.owned(r)?.let { repo.wear(it) } ?: false
                if (!ok) error = "名刺に付けられませんでした"
            }
        },
        onDismiss = { target = null },
        dismissTitle = "やめる"
    )
    ImasErrorAlert(message = error, onDismiss = { error = null }, title = "付けられませんでした")
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun GachaTitlePickerScreen(onBack: () -> Unit) {
    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("称号", fontWeight = FontWeight.Bold) },
                navigationIcon = { IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, "戻る") } }
            )
        }
    ) { padding ->
        ImasPage(modifier = Modifier.padding(padding)) { GachaTitlePickerContent(onDone = onBack) }
    }
}

/** P名刺に付ける称号を選ぶ中身 (「付けない」と、集めた称号をレア度ごとに)。名刺の編集シートからも開く。 */
@Composable
fun GachaTitlePickerContent(onDone: () -> Unit) {
    val context = LocalContext.current
    val repo = remember(context) { AppModule.from(context).gachaRepository }
    val titles by repo.titles.collectAsStateWithLifecycle()
    val worn by repo.worn.collectAsStateWithLifecycle()
    val loaded by repo.titlesLoaded.collectAsStateWithLifecycle()
    val scope = rememberCoroutineScope()
    LaunchedEffect(Unit) { repo.refresh() }
    val groups = remember(titles, worn) { repo.titleGroups() }
    androidx.compose.foundation.layout.Column(verticalArrangement = androidx.compose.foundation.layout.Arrangement.spacedBy(com.fugaif.imaslivedb.ui.theme.DS.Space.gapLoose)) {
        ImasCardList {
            ImasSelectableRow(title = "付けない", isSelected = worn == null, onClick = {
                scope.launch { repo.wear(null); onDone() }
            })
        }
        if (loaded && titles.isEmpty()) {
            ImasEmptyState(
                icon = Icons.Filled.ConfirmationNumber, title = "まだ称号がありません",
                message = "ガチャを引くと、曲・アイドル・ユニット・公演の称号が当たります"
            )
        }
        groups.forEach { g ->
            ImasGachaTitleGroupCard(g) { row ->
                val t = repo.owned(row) ?: return@ImasGachaTitleGroupCard
                scope.launch { repo.wear(t); onDone() }
            }
        }
    }
}
