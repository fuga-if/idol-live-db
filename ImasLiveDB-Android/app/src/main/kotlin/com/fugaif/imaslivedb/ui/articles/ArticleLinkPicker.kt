package com.fugaif.imaslivedb.ui.articles

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.MenuBook
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import com.fugaif.imaslivedb.data.community.CommunityApi
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.components.rememberSearchFiltered
import com.fugaif.imaslivedb.ui.designsystem.ImasListBackdrop
import com.fugaif.imaslivedb.ui.designsystem.ImasListSection
import com.fugaif.imaslivedb.ui.designsystem.ImasRow
import com.fugaif.imaslivedb.ui.designsystem.ImasRowLeading
import com.fugaif.imaslivedb.ui.designsystem.ImasRowTrailing
import com.fugaif.imaslivedb.ui.designsystem.ImasSearchField
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbar
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbarKind
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.imasRowPress
import uniffi.imas_core.articleTermId

private val POOLS = listOf("song_tag" to "曲のタグ", "idol_tag" to "アイドルのタグ", "unit_tag" to "ユニットのタグ")

/**
 * 本文の文字をリンクにするとき、行き先を選ぶ画面。iOS `ArticleLinkPicker` の移植。
 *
 * 選んだ文字を検索欄に入れて開く。候補は、その言葉のページ (まだ無くてもよい) と、
 * 曲・アイドル・ユニットのタグ。タグの絞り込みはコアの照合 ([rememberSearchFiltered])。
 */
@Composable
fun ArticleLinkPicker(
    text: String,
    onDismiss: () -> Unit,
    onPick: (kind: String, id: String, display: String) -> Unit
) {
    val context = LocalContext.current
    val module = remember(context) { AppModule.from(context) }
    var query by remember { mutableStateOf(text) }
    var pools by remember { mutableStateOf<Map<String, List<CommunityApi.CommunityTag>>>(emptyMap()) }
    LaunchedEffect(Unit) {
        pools = POOLS.associate { (kind, _) -> kind to ArticleNameBook.tags(module, kind) }
    }
    val term = remember(query) { articleTermId(query) }
    val hits = POOLS.map { (kind, label) ->
        Triple(kind, label, rememberSearchFiltered(pools[kind].orEmpty(), query) { listOf(it.name, it.description) }.take(30))
    }

    ImasListBackdrop(Modifier.fillMaxSize()) {
        Column(Modifier.fillMaxSize()) {
            ImasSheetToolbar(ImasSheetToolbarKind.Read(onClose = onDismiss), title = "リンク先を選ぶ")
            ImasSearchField(
                prompt = "言葉やタグを探す",
                text = query,
                onTextChange = { query = it },
                modifier = Modifier.fillMaxWidth().padding(horizontal = DS.Space.screen, vertical = DS.Space.gap)
            )
            LazyColumn(Modifier.fillMaxSize()) {
                if (term != null) {
                    item {
                        ImasListSection(title = "言葉のページ") {
                            ImasRow(
                                title = "「$term」のページ",
                                subtitle = "まだ記事が無くてもリンクできます",
                                leading = ImasRowLeading.Icon(Icons.AutoMirrored.Outlined.MenuBook),
                                trailing = ImasRowTrailing.Chevron,
                                modifier = Modifier.background(DS.surface).imasRowPress {
                                    onPick("term", term, text.ifEmpty { term })
                                }
                            )
                        }
                    }
                }
                hits.forEach { (kind, label, tags) ->
                    if (tags.isNotEmpty()) {
                        item(key = kind) {
                            ImasListSection(title = label, count = "${tags.size}") {
                                tags.forEach { tag ->
                                    ImasRow(
                                        title = tag.name,
                                        subtitle = tag.description,
                                        trailing = ImasRowTrailing.Chevron,
                                        modifier = Modifier.background(DS.surface).imasRowPress {
                                            onPick(kind, tag.id, text.ifEmpty { tag.name })
                                        }
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
