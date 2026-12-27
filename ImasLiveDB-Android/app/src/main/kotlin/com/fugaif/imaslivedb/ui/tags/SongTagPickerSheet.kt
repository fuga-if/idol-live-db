package com.fugaif.imaslivedb.ui.tags

import uniffi.imas_core.songTagCategoryGroups
import com.fugaif.imaslivedb.ui.components.rememberSearchFiltered
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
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
import com.fugaif.imaslivedb.data.auth.startCommunityEdit
import com.fugaif.imaslivedb.data.community.CommunityApi
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.designsystem.ImasActionRow
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasChipFlow
import com.fugaif.imaslivedb.ui.designsystem.ImasFormPage
import com.fugaif.imaslivedb.ui.designsystem.ImasInlineLoading
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasNotice
import com.fugaif.imaslivedb.ui.designsystem.ImasNoticeKind
import com.fugaif.imaslivedb.ui.designsystem.ImasSearchField
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeaderStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbar
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbarKind
import com.fugaif.imaslivedb.ui.share.TagShareCompletionPane
import com.fugaif.imaslivedb.ui.theme.DS
import kotlinx.coroutines.launch

/**
 * 曲へのタグ追加ピッカー。iOS SongTagPicker の移植。
 * 既存タグを検索して複数選択 → まとめて適用、または検索語からその場で新規タグを作成できる。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SongTagPickerSheet(
    songId: String,
    alreadyAppliedTagIds: Set<String>,
    onDismiss: () -> Unit,
    onApplied: () -> Unit
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)

    var query by remember { mutableStateOf("") }
    var tags by remember { mutableStateOf<List<CommunityApi.CommunityTag>>(emptyList()) }
    var selected by remember { mutableStateOf<Set<String>>(emptySet()) }
    var isLoading by remember { mutableStateOf(true) }
    var isApplying by remember { mutableStateOf(false) }
    var showCreateSheet by remember { mutableStateOf(false) }
    var errorMessage by remember { mutableStateOf<String?>(null) }
    // 適用に成功したタグ。非 null になるとシート内容が「完了 + カードでシェア」へ切り替わる。
    // シートを重ねずに中身を差し替えるのは、シートが 2 枚積み上がるのを避けるため (iOS も同じ形)。
    var appliedTags by remember { mutableStateOf<List<CommunityApi.CommunityTag>?>(null) }

    val trimmedQuery = query.trim()
    val exactMatchExists = tags.any { it.name == trimmedQuery }

    // 全件を 1 回だけ取り、検索欄は手元で絞る (照合はコア)。打鍵ごとに取り直すと、古い語の応答が
    // 後から届いて消した後の一覧を上書きしていた (取り消された取得が空の一覧を書くこともあった)。
    LaunchedEffect(Unit) {
        val api = AppModule.from(context).communityApi
        tags = runCatching { api.tags(sort = "popular") }.getOrDefault(emptyList())
        isLoading = false
    }
    val candidates = rememberSearchFiltered(tags, trimmedQuery) { listOf(it.name, it.description) }

    fun submit() {
        errorMessage = null
        val module = AppModule.from(context)
        // 権限判定はコア (edit_permission_rules) に集約。未ログインは誘導、
        // BAN 済みは何も起きない (押せる導線自体が出ていない)。
        module.authService.state.value.startCommunityEdit(
            promptLogin = {
                errorMessage = L10n.Tags.pickerSignIn.text()
            }
        ) {
            isApplying = true
            scope.launch {
                val api = module.communityApi
                val ok = runCatching { api.applySongTags(songId, selected.toList()) }.getOrNull()
                isApplying = false
                if (ok != null) {
                    onApplied()
                    appliedTags = tags.filter { it.id in selected }
                } else {
                    errorMessage = L10n.Tags.pickerFailed.text()
                }
            }
        }
    }

    ModalBottomSheet(onDismissRequest = onDismiss, sheetState = sheetState) {
        val applied = appliedTags
        if (applied != null) {
            TagShareCompletionPane(songId = songId, appliedTags = applied, onClose = onDismiss)
            return@ModalBottomSheet
        }
        Column(Modifier.fillMaxWidth()) {
            ImasSheetToolbar(
                kind = ImasSheetToolbarKind.Submit(
                    canSubmit = selected.isNotEmpty() && !isApplying,
                    isSubmitting = isApplying,
                    onCancel = onDismiss,
                    onSubmit = { submit() }
                ),
                title = L10n.Tags.pickerTitle.resolve()
            )
            ImasFormPage(Modifier.weight(1f)) {
                ImasSearchField(prompt = L10n.Tags.pickerSearch.resolve(), text = query, onTextChange = { query = it })

                if (trimmedQuery.isNotEmpty() && !exactMatchExists) {
                    ImasCardList {
                        ImasActionRow(title = L10n.Tags.pickerCreateNamed(name = trimmedQuery).resolve(), icon = Icons.Filled.Add, onClick = { showCreateSheet = true })
                    }
                }

                @Composable
                fun chips(list: List<CommunityApi.CommunityTag>) = ImasChipFlow {
                    list.forEach { tag ->
                        TagSelectChip(
                            tag = tag,
                            isApplied = alreadyAppliedTagIds.contains(tag.id),
                            isSelected = selected.contains(tag.id),
                            onClick = {
                                selected = if (selected.contains(tag.id)) selected - tag.id else selected + tag.id
                            }
                        )
                    }
                }

                if (trimmedQuery.isEmpty() && !isLoading && tags.isNotEmpty()) {
                    // 検索していないときはカテゴリ (ムード・シーン …) ごとに見出しを分ける。中はよく使われる順。まとめ方はコア。
                    val groups = remember(tags) { tags.groupedByCategory(::songTagCategoryGroups) }
                    groups.forEach { group ->
                        Column(verticalArrangement = Arrangement.spacedBy(DS.Space.header)) {
                            ImasSectionHeader(title = group.label, style = ImasSectionHeaderStyle.SMALL)
                            chips(group.tags)
                        }
                    }
                } else {
                    Column(verticalArrangement = Arrangement.spacedBy(DS.Space.header)) {
                        ImasSectionHeader(title = if (trimmedQuery.isEmpty()) L10n.Tags.pickerPopular.resolve() else L10n.Tags.pickerCandidates.resolve(), style = ImasSectionHeaderStyle.SMALL)
                        when {
                            isLoading -> ImasInlineLoading()
                            candidates.isEmpty() -> ImasNote(L10n.Tags.pickerNoResults.resolve())
                            else -> chips(candidates)
                        }
                    }
                }

                ImasActionRow(title = L10n.Tags.pickerCreateFull.resolve(), icon = Icons.Filled.Add, onClick = { showCreateSheet = true })

                if (errorMessage != null) {
                    ImasNotice(kind = ImasNoticeKind.ERROR, message = errorMessage)
                }
            }
        }
    }

    if (showCreateSheet) {
        TagCreateSheet(
            initialName = trimmedQuery,
            onDismiss = { showCreateSheet = false },
            onCreated = { newTag ->
                tags = listOf(newTag) + tags.filterNot { it.id == newTag.id }
                selected = selected + newTag.id
            }
        )
    }
}
