package com.fugaif.imaslivedb.ui.tags

import androidx.compose.material.icons.filled.Edit
import com.fugaif.imaslivedb.ui.designsystem.ImasSegmented
import com.fugaif.imaslivedb.ui.articles.rememberArticleModel
import com.fugaif.imaslivedb.ui.articles.ArticleSections
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Flag
import androidx.compose.material.icons.filled.History
import androidx.compose.material.icons.filled.MoreVert
import androidx.compose.material.icons.filled.Sell
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import com.fugaif.imaslivedb.data.model.Idol
import com.fugaif.imaslivedb.ui.designsystem.ImasAvatar
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasConfirmDestructive
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasListSection
import com.fugaif.imaslivedb.ui.designsystem.ImasLoadingState
import com.fugaif.imaslivedb.ui.designsystem.ImasRankBadge
import com.fugaif.imaslivedb.ui.designsystem.ImasRankingRow
import com.fugaif.imaslivedb.ui.designsystem.ImasRow
import com.fugaif.imaslivedb.ui.designsystem.ImasRowEmphasis
import com.fugaif.imaslivedb.ui.designsystem.ImasRowTrailing
import com.fugaif.imaslivedb.ui.designsystem.ImasTagHeaderCard
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.data.auth.startCommunityEdit
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.components.CommunityLoginPromptDialog
import com.fugaif.imaslivedb.ui.polls.IdolPollCandidatePicker
import com.fugaif.imaslivedb.ui.designsystem.ImasActionRow
import com.fugaif.imaslivedb.ui.designsystem.ImasSavingOverlay

/** アイドルタグ詳細。TagDetailScreen (曲タグ) と同じ構成の別プール (idol_tag_master) 版。 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun IdolTagDetailScreen(
    tagId: String,
    onBack: () -> Unit,
    onIdolClick: (String) -> Unit,
    viewModel: IdolTagDetailViewModel = viewModel(key = tagId)
) {
    val context = LocalContext.current
    val uiState by viewModel.uiState.collectAsState()
    var showMenu by remember { mutableStateOf(false) }
    var showReportConfirm by remember { mutableStateOf(false) }
    var showEditSheet by remember { mutableStateOf(false) }
    var showHistorySheet by remember { mutableStateOf(false) }
    var showAttachPicker by remember { mutableStateOf(false) }
    val attachState by viewModel.attacher.state.collectAsState()
    var showLoginPrompt by remember { mutableStateOf(false) }
    val authState by AppModule.from(context).authService.state.collectAsState()
    // タグを付けるのは曲・アイドル詳細と同じくログインが要る (BAN 済みは無反応。優先順はコア)。
    fun openAttachPicker() =
        authState.startCommunityEdit(promptLogin = { showLoginPrompt = true }, present = { showAttachPicker = true })

    LaunchedEffect(tagId) { viewModel.load(context, tagId) }
    // 記事を先に読ませる (iOS TagDetailTab)。0 = 記事、1 = 付いた数のランキング。
    var tab by rememberSaveable(tagId) { mutableIntStateOf(0) }
    val article = rememberArticleModel("idol_tag", tagId)

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(uiState.tag?.name ?: "", maxLines = 1, overflow = TextOverflow.Ellipsis) },
                navigationIcon = {
                    IconButton(onClick = onBack) {
                        Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = L10n.Common.actionBack.resolve())
                    }
                },
                actions = {
                    IconButton(onClick = { openAttachPicker() }) {
                        Icon(Icons.Filled.Add, contentDescription = L10n.Tags.detailAttachIdol.resolve())
                    }
                    Box {
                        IconButton(onClick = { showMenu = true }) {
                            Icon(Icons.Filled.MoreVert, contentDescription = L10n.Mypage.menuA11y.resolve())
                        }
                        DropdownMenu(expanded = showMenu, onDismissRequest = { showMenu = false }) {
                            // タグの説明 (1 行の説明文) の編集と履歴。記事の「記事を編集・編集履歴」と
                            // 取り違えないよう、本文の前に並べずここに置く。
                            DropdownMenuItem(
                                text = { Text(L10n.Tags.detailEdit.resolve(), color = DS.ink) },
                                leadingIcon = { Icon(Icons.Filled.Edit, contentDescription = null, tint = DS.ink) },
                                onClick = { showMenu = false; showEditSheet = true }
                            )
                            DropdownMenuItem(
                                text = { Text(L10n.Tags.detailHistory.resolve(), color = DS.ink) },
                                leadingIcon = { Icon(Icons.Filled.History, contentDescription = null, tint = DS.ink) },
                                onClick = { showMenu = false; showHistorySheet = true }
                            )
                            DropdownMenuItem(
                                text = { Text(L10n.Tags.detailReport.resolve(), color = DS.danger) },
                                leadingIcon = { Icon(Icons.Filled.Flag, contentDescription = null, tint = DS.danger) },
                                onClick = { showMenu = false; showReportConfirm = true }
                            )
                        }
                    }
                }
            )
        },
        bottomBar = {
            TagAttachUndoBar(
                state = attachState,
                onUndo = { viewModel.undoAttach() },
                onDismiss = { viewModel.attacher.dismissOutcome() }
            )
        }
    ) { padding ->
        Box(Modifier.fillMaxSize().padding(padding)) {
            if (uiState.isLoading) {
                ImasLoadingState()
            } else {
                val tag = uiState.tag
                LazyColumn(modifier = Modifier.fillMaxSize()) {
                    if (tag != null) {
                        item {
                            ImasListSection {
                                ImasTagHeaderCard(
                                    name = tag.name,
                                    colorHex = tag.color,
                                    categoryLabel = tag.category?.takeIf { it.isNotEmpty() }?.let { idolTagCategoryLabel(it) },
                                    description = tag.description
                                )
                            }
                        }
                        item {
                            ImasSegmented(
                                labels = listOf(L10n.Articles.tab.resolve(), L10n.Tags.detailTabIdols(n = uiState.idols.size).resolve()),
                                selection = tab,
                                onSelect = { tab = it },
                                modifier = Modifier.padding(horizontal = DS.Space.screen, vertical = DS.Space.gap)
                            )
                        }
                        if (tab == 0) {
                            item { ArticleSections(article, tag.name) }
                        } else {
                            item {
                                // 見出しは 0 人でも出す (前の版と同じ)。
                                ImasListSection(title = L10n.Tags.detailRankingIdolsList(tag = tag.name, n = uiState.idols.size).resolve()) {
                                    if (uiState.idols.isEmpty()) {
                                        ImasEmptyState(icon = Icons.Filled.Sell, title = L10n.Tags.detailEmptyIdols.resolve())
                                    } else {
                                        uiState.idols.forEachIndexed { idx, row -> IdolRankRow(row, idx + 1, onIdolClick) }
                                    }
                                    ImasActionRow(title = L10n.Tags.detailFindIdol.resolve(), onClick = { openAttachPicker() }, icon = Icons.Filled.Add)
                                }
                            }
                        }
                    } else if (uiState.idols.isEmpty()) {
                        // タグの読み込みに失敗 (tag が null) した時も、前と同じ案内を出す (真っ白にしない)。
                        item {
                            ImasListSection {
                                ImasEmptyState(icon = Icons.Filled.Sell, title = L10n.Tags.detailEmptyIdols.resolve())
                            }
                        }
                    }
                }
            }
            ImasSavingOverlay(attachState.isWorking, label = L10n.Common.statusSending.resolve())
        }
    }

    if (showAttachPicker) {
        IdolPollCandidatePicker(
            alreadySelected = emptySet(),
            remaining = Int.MAX_VALUE,
            title = L10n.Tags.attachTitle.resolve(),
            onDismiss = { showAttachPicker = false },
            onConfirm = { ids ->
                showAttachPicker = false
                tab = 1
                viewModel.attach(ids)
            }
        )
    }
    if (showLoginPrompt) {
        CommunityLoginPromptDialog(onDismiss = { showLoginPrompt = false })
    }
    TagAttachErrorAlert(attachState, onDismiss = { viewModel.attacher.clearError() })

    if (showEditSheet && uiState.tag != null) {
        TagEditSheet(
            tag = uiState.tag!!,
            domain = TagDomain.IDOL,
            onDismiss = { showEditSheet = false },
            onSaved = { viewModel.onTagUpdated(it) }
        )
    }
    if (showHistorySheet) {
        TagHistorySheet(tagId = tagId, domain = TagDomain.IDOL, onDismiss = { showHistorySheet = false })
    }
    ImasConfirmDestructive(
        title = L10n.Tags.reportTitle.resolve(),
        message = L10n.Tags.reportMessage.resolve(),
        isPresented = showReportConfirm,
        onDismiss = { showReportConfirm = false },
        onConfirm = { viewModel.reportTag() },
        actionTitle = L10n.Tags.reportAction.resolve()
    )
    if (uiState.reportSubmitted) {
        ImasErrorAlert(
            message = L10n.Tags.reportDoneMessage.resolve(),
            onDismiss = { viewModel.clearReportState() },
            title = L10n.Tags.reportDoneTitle.resolve()
        )
    }
    if (uiState.reportError != null) {
        ImasErrorAlert(
            message = uiState.reportError,
            onDismiss = { viewModel.clearReportState() },
            title = L10n.Tags.reportErrorTitle.resolve()
        )
    }
}

/** アイドルランキング 1 行。アイコンは写真があれば写真、無ければ判子 (`ImasAvatar` 自身が出す)。
 * 未解決ならタイトルの代わりに ID を薄字で出す。 */
@Composable
private fun IdolRankRow(row: IdolTagRankRow, rank: Int, onIdolClick: (String) -> Unit) {
    val idol: Idol? = row.idol
    if (idol != null) {
        ImasRankingRow(
            rank = rank,
            title = idol.name,
            metric = "${row.voteCount}",
            unit = L10n.Tags.unitVotes.resolve(),
            seed = idol.color,
            brand = idol.brandId,
            onClick = { onIdolClick(idol.id) }
        ) {
            ImasAvatar(label = idol.shortName, seed = idol.color, brand = idol.brandId, size = 32.dp)
        }
    } else {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(DS.Space.gapTight)) {
            ImasRankBadge(rank)
            ImasRow(
                title = row.idolId,
                modifier = Modifier.weight(1f),
                trailing = ImasRowTrailing.Metric("${row.voteCount}", unit = L10n.Tags.unitVotes.resolve()),
                emphasis = ImasRowEmphasis.DIMMED
            )
        }
    }
}
