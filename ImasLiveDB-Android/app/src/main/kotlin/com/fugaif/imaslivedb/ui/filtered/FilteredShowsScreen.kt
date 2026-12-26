package com.fugaif.imaslivedb.ui.filtered

import android.app.Application
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.ConfirmationNumber
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.style.TextOverflow
import androidx.lifecycle.viewmodel.compose.viewModel
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.components.AttendanceSwipeRow
import com.fugaif.imaslivedb.ui.designsystem.ImasDateHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasListSummary
import com.fugaif.imaslivedb.ui.designsystem.ImasLoadingState
import com.fugaif.imaslivedb.ui.theme.DS

/**
 * 「この会場での公演」「この日の公演」の一覧 (iOS `FilteredShowsView` の移植)。
 *
 * 会場での一覧は数年ぶんが並ぶので年で束ねる。見出しはライブ一覧と同じ [ImasDateHeader] を使う
 * — 同じ「年の区切り」が画面ごとに別の見た目になると、束ね方が違うように見える。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun FilteredShowsScreen(
    kind: String,
    value: String,
    onBack: () -> Unit,
    onShowClick: (String) -> Unit,
    viewModel: FilteredShowsViewModel = viewModel(
        key = "$kind/$value",
        factory = FilteredShowsViewModel.Factory(
            LocalContext.current.applicationContext as Application, kind, value
        )
    )
) {
    val state by viewModel.uiState.collectAsState()

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(state.title, maxLines = 1, overflow = TextOverflow.Ellipsis) },
                navigationIcon = {
                    IconButton(onClick = onBack) {
                        Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = L10n.Common.actionBack.resolve())
                    }
                }
            )
        }
    ) { padding ->
        Box(Modifier.fillMaxSize().padding(padding)) {
            when {
                state.isLoading -> ImasLoadingState()
                state.groups.isEmpty() -> FilteredEmptyState(Icons.Filled.ConfirmationNumber, L10n.Components.filteredNoShows.resolve())
                else -> LazyColumn(Modifier.fillMaxSize()) {
                    item(key = "count") { ImasListSummary<Nothing>(count = state.showCount, unit = L10n.Songs.historyShowsUnit.resolve()) }
                    state.groups.forEach { group ->
                        item(key = "year_${group.label}") {
                            ImasDateHeader(big = group.label, modifier = Modifier.padding(horizontal = DS.Space.screen))
                        }
                        items(group.rows, key = { it.showId }) { row ->
                            // 行の右スワイプで参加登録 (ライブ一覧・イベント詳細の公演一覧と同じ規則)。
                            AttendanceSwipeRow(showId = row.showId, showName = row.title) {
                                FilteredShowRow(
                                    date = row.date,
                                    title = row.title,
                                    subtitle = row.subtitle,
                                    brandId = row.brandId,
                                    rainbow = row.rainbow
                                ) { onShowClick(row.showId) }
                            }
                        }
                    }
                }
            }
        }
    }
}
