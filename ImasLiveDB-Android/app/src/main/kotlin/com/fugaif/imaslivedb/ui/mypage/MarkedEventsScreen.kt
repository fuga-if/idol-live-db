package com.fugaif.imaslivedb.ui.mypage

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.outlined.Album
import androidx.compose.material.icons.outlined.OndemandVideo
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
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import com.fugaif.imaslivedb.data.model.EventWithDateRange
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasEventRow
import com.fugaif.imaslivedb.ui.designsystem.ImasFormBackdrop
import com.fugaif.imaslivedb.ui.designsystem.ImasListSection
import com.fugaif.imaslivedb.ui.designsystem.ImasLoadingState

/** 「視聴したライブ」「円盤を持っているライブ」のどちらか。 */
enum class MarkedEventsKind(
    val title: String,
    val emptyIcon: ImageVector,
    val emptyTitle: String,
    val emptyMessage: String
) {
    WATCHED(
        "視聴したライブ", Icons.Outlined.OndemandVideo, "視聴したライブはまだありません",
        "公演の画面の「視聴」で記録できます。アーカイブ・円盤・レンタル、見た手段は問いません。"
    ),
    DISC_OWNED(
        "円盤を持っているライブ", Icons.Outlined.Album, "円盤の記録はまだありません",
        "ライブの画面の「円盤」で記録できます。"
    )
}

/**
 * 視聴したライブ / 円盤を持っているライブの一覧 (公演日の新しい順)。iOS `MarkedEventsListView` 相当。
 * 参加したライブ ([AttendedEventsScreen]) とは別の記録で、回収には数えない。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun MarkedEventsScreen(
    kind: MarkedEventsKind,
    onBack: () -> Unit,
    onEventClick: (String) -> Unit
) {
    val events = AppModule.from(LocalContext.current).eventRepository
    var list by remember { mutableStateOf<List<EventWithDateRange>?>(null) }
    LaunchedEffect(kind) {
        list = when (kind) {
            MarkedEventsKind.WATCHED -> events.fetchWatchedEvents()
            MarkedEventsKind.DISC_OWNED -> events.fetchDiscOwnedEvents()
        }
    }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(kind.title) },
                navigationIcon = {
                    IconButton(onClick = onBack) {
                        Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "戻る")
                    }
                }
            )
        }
    ) { padding ->
        val items = list
        if (items == null) {
            ImasLoadingState(Modifier.fillMaxSize().padding(padding))
        } else {
            Box(Modifier.fillMaxSize().padding(padding)) {
                ImasFormBackdrop(modifier = Modifier.fillMaxSize()) {
                    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
                        ImasListSection(if (items.isEmpty()) null else "${items.size}件") {
                            items.forEach { ew ->
                                ImasEventRow(
                                    event = ew.event,
                                    date = ew.firstDate,
                                    subtitle = ew.dateRange,
                                    rainbow = ew.isJoint,
                                    onClick = { onEventClick(ew.event.id) }
                                )
                            }
                        }
                    }
                }
                if (items.isEmpty()) {
                    ImasEmptyState(
                        icon = kind.emptyIcon,
                        title = kind.emptyTitle,
                        message = kind.emptyMessage,
                        modifier = Modifier.align(Alignment.Center)
                    )
                }
            }
        }
    }
}
