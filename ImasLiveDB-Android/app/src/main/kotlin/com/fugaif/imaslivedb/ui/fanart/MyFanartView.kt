package com.fugaif.imaslivedb.ui.fanart

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Brush
import androidx.compose.material.icons.filled.Draw
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.Palette
import androidx.compose.material.icons.filled.Visibility
import androidx.compose.material.icons.filled.WifiOff
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalLifecycleOwner
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import com.fugaif.imaslivedb.data.fanart.Fanart
import com.fugaif.imaslivedb.data.fanart.FanartUnavailable
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.designsystem.ImasActionRow
import com.fugaif.imaslivedb.ui.designsystem.ImasBadgeKind
import com.fugaif.imaslivedb.ui.designsystem.ImasConfirmDestructive
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyStateKind
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasFanartThumb
import com.fugaif.imaslivedb.ui.designsystem.ImasFullScreenDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasListBackdrop
import com.fugaif.imaslivedb.ui.designsystem.ImasListSection
import com.fugaif.imaslivedb.ui.designsystem.ImasLoadingState
import com.fugaif.imaslivedb.ui.designsystem.ImasRow
import com.fugaif.imaslivedb.ui.designsystem.ImasRowLeading
import com.fugaif.imaslivedb.ui.designsystem.ImasRowTrailing
import com.fugaif.imaslivedb.ui.designsystem.ImasSwipe
import com.fugaif.imaslivedb.ui.designsystem.ImasSwipeAction
import com.fugaif.imaslivedb.ui.designsystem.ImasSwipeKind
import com.fugaif.imaslivedb.ui.designsystem.ImasToolbarButton
import com.fugaif.imaslivedb.ui.designsystem.ImasValueRow
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.imasRowPress
import kotlinx.coroutines.launch
import uniffi.imas_core.fanartDisplayDate
import uniffi.imas_core.fanartStatusInfo

/**
 * 自分のファンアート (マイ投稿・設定のアカウントから)。
 *
 * 作者登録 (名前・pixiv・X、押すと編集)、投稿した絵 (確認待ち・公開中・非公開・却下を札で。
 * 左に引くと削除)、見ないようにしている作者 (戻せる)。札の文言と説明はコア (`fanartStatusInfo`)。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun MyFanartView(onBack: () -> Unit, onFanartClick: (String) -> Unit) {
    val context = LocalContext.current
    val module = remember(context) { AppModule.from(context) }
    val session = module.fanartSession
    val scope = rememberCoroutineScope()
    val signedIn = rememberFanartSignedIn()
    val myArtist by session.myArtist.collectAsState()
    val blocked by session.blockedArtists.collectAsState()
    var items by remember { mutableStateOf<List<Fanart>>(emptyList()) }
    var phase by remember { mutableStateOf(Phase.LOADING) }
    var editArtist by remember { mutableStateOf(false) }
    var postPrefill by remember { mutableStateOf<FanartPrefill?>(null) }
    var deleting by remember { mutableStateOf<Fanart?>(null) }
    var errorMessage by remember { mutableStateOf<String?>(null) }

    suspend fun load() {
        if (!session.isSignedIn) { phase = Phase.SIGNED_OUT; return }
        session.refreshIfNeeded()
        phase = try {
            session.reloadArtist()
            items = module.fanartGallery.myFanarts()
            Phase.LOADED
        } catch (e: Exception) {
            if (FanartUnavailable.matches(e)) Phase.UNAVAILABLE else Phase.FAILED
        }
    }
    // 開くたび・詳細から戻ったたびに読み直す (詳細で消した絵が残らないように)。
    val owner = LocalLifecycleOwner.current
    DisposableEffect(owner, signedIn) {
        val observer = LifecycleEventObserver { _, event -> if (event == Lifecycle.Event.ON_RESUME) scope.launch { load() } }
        owner.lifecycle.addObserver(observer)
        onDispose { owner.lifecycle.removeObserver(observer) }
    }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("自分のファンアート") },
                navigationIcon = { IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "戻る") } },
                actions = {
                    if (phase == Phase.LOADED) ImasToolbarButton(Icons.Filled.Add, "ファンアートを投稿", onClick = { postPrefill = FanartPrefill() })
                }
            )
        }
    ) { padding ->
        Box(Modifier.fillMaxSize().padding(padding)) {
            when (phase) {
                Phase.LOADING -> ImasLoadingState()
                Phase.SIGNED_OUT -> ImasEmptyState(ImasEmptyStateKind.SIGN_IN_REQUIRED, title = "ファンアートの投稿にはログインが必要です")
                Phase.UNAVAILABLE -> ImasEmptyState(Icons.Filled.Palette, "ファンアートは準備中です", "もうしばらくお待ちください。")
                Phase.FAILED -> ImasEmptyState(
                    icon = Icons.Filled.WifiOff, title = "読み込めませんでした", actionTitle = "もう一度", onAction = { scope.launch { load() } }
                )
                Phase.LOADED -> ImasListBackdrop(Modifier.fillMaxSize()) {
                    LazyColumn(Modifier.fillMaxSize()) {
                        item(key = "artist") {
                            ImasListSection(
                                "作者登録",
                                footer = if (myArtist?.trusted == true) "運営の確認が済んでいるので、投稿はすぐ公開されます。"
                                else "はじめの 2 枚は、運営が確認してから公開します。"
                            ) {
                                val artist = myArtist
                                if (artist != null) {
                                    ImasValueRow(key = "作者名", value = artist.name)
                                    ImasValueRow(key = "pixiv", value = artist.pixivUrl ?: "なし")
                                    ImasValueRow(key = "X", value = artist.xUrl ?: "なし")
                                    ImasActionRow(title = "作者登録を編集", icon = Icons.Filled.Edit, onClick = { editArtist = true })
                                } else {
                                    ImasActionRow(title = "作者として登録する", icon = Icons.Filled.Draw, onClick = { editArtist = true })
                                }
                            }
                        }
                        item(key = "works") {
                            ImasListSection(
                                "投稿した絵",
                                count = if (items.isEmpty()) null else "${items.size}枚",
                                footer = if (items.isEmpty()) null else "左に引くと削除できます。"
                            ) {
                                if (items.isEmpty()) {
                                    ImasActionRow(title = "ファンアートを投稿する", icon = Icons.Filled.Brush, onClick = { postPrefill = FanartPrefill() })
                                }
                                items.forEach { f ->
                                    val info = fanartStatusInfo(f.status ?: "published", f.holdReason)
                                    ImasSwipe(trailing = listOf(ImasSwipeAction(ImasSwipeKind.DELETE, "削除") { deleting = f })) {
                                        ImasRow(
                                            title = f.title ?: "題なし",
                                            subtitle = info.note ?: f.publishedAt?.let { fanartDisplayDate(it) },
                                            leading = ImasRowLeading.Custom(width = DS.Size.touch) {
                                                Box(Modifier.width(DS.Size.touch)) {
                                                    ImasFanartThumb(url = f.thumbUrl, cropAspect = 4f / 3f)
                                                }
                                            },
                                            trailing = ImasRowTrailing.Badge(info.label, if (info.isLive) ImasBadgeKind.POSITIVE else ImasBadgeKind.ATTENTION),
                                            subtitleLineLimit = 2,
                                            modifier = Modifier.imasRowPress(onClickLabel = "ファンアートを開く") { onFanartClick(f.id) }
                                        )
                                    }
                                }
                            }
                        }
                        if (blocked.isNotEmpty()) {
                            item(key = "blocks") {
                                ImasListSection("見ないようにしている作者", footer = "押すと見ないのをやめます。") {
                                    blocked.forEach { artist ->
                                        ImasActionRow(
                                            title = artist.name, icon = Icons.Filled.Visibility,
                                            onClick = {
                                                scope.launch {
                                                    try { session.setBlocked(artist, false) } catch (e: Exception) { errorMessage = e.message }
                                                }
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
    if (editArtist) {
        ImasFullScreenDialog(onDismissRequest = { editArtist = false }) {
            FanartArtistEditSheet(existing = myArtist, onClose = { editArtist = false })
        }
    }
    postPrefill?.let { prefill ->
        ImasFullScreenDialog(onDismissRequest = { postPrefill = null }) {
            FanartPostView(prefill = prefill, onClose = { postPrefill = null }, onPosted = { scope.launch { load() } })
        }
    }
    ImasConfirmDestructive(
        title = "この絵を削除しますか？", isPresented = deleting != null, onDismiss = { deleting = null },
        message = "削除すると元に戻せません。",
        onConfirm = {
            val f = deleting ?: return@ImasConfirmDestructive
            scope.launch {
                try {
                    module.fanartGallery.delete(f.id)
                    session.didDelete(f.id)
                    items = items.filter { it.id != f.id }
                } catch (e: Exception) {
                    errorMessage = e.message
                }
            }
        }
    )
    ImasErrorAlert(errorMessage, onDismiss = { errorMessage = null }, title = "できませんでした")
}

private enum class Phase { LOADING, SIGNED_OUT, UNAVAILABLE, FAILED, LOADED }
