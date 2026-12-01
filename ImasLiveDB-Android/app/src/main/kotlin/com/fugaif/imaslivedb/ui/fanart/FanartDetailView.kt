package com.fugaif.imaslivedb.ui.fanart

import android.content.Intent
import android.net.Uri
import android.widget.Toast
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.MoreVert
import androidx.compose.material.icons.filled.Palette
import androidx.compose.material.icons.filled.ReportProblem
import androidx.compose.material.icons.filled.VisibilityOff
import androidx.compose.material.icons.filled.WifiOff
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
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.style.TextOverflow
import com.fugaif.imaslivedb.data.fanart.Fanart
import com.fugaif.imaslivedb.data.fanart.FanartUnavailable
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.designsystem.ImasChipFlow
import com.fugaif.imaslivedb.ui.designsystem.ImasChoiceDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasConfirmDestructive
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasFanartCredit
import com.fugaif.imaslivedb.ui.designsystem.ImasFanartTag
import com.fugaif.imaslivedb.ui.designsystem.ImasFanartTagKind
import com.fugaif.imaslivedb.ui.designsystem.ImasCompletionAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasLoadingState
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasNotice
import com.fugaif.imaslivedb.ui.designsystem.ImasNoticeKind
import com.fugaif.imaslivedb.ui.designsystem.ImasZoomableImage
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasMotion
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.ui.theme.BrandColors
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import uniffi.imas_core.fanartDisplayDate
import uniffi.imas_core.fanartReportReasons
import uniffi.imas_core.fanartSourceTitle
import uniffi.imas_core.fanartStatusInfo
import uniffi.imas_core.showDisplayTitle

/**
 * ファンアート 1 枚。絵を大きく (ピンチで拡大、ダブルタップで ♡)、その下に作者と元の投稿、
 * 題とひとこと、付いているアイドル・曲・公演の札 (押すとその詳細へ)。
 *
 * ⋯ と絵の長押しで「通報」「この作者を見ない」、自分の絵なら「削除」。
 * 画像の保存・共有のボタンは置かない (作者の権利のため。利用規約で保存・転載を禁じている)。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun FanartDetailView(
    fanartId: String,
    onBack: () -> Unit,
    onArtistClick: (String) -> Unit,
    onIdolClick: (String) -> Unit,
    onSongClick: (String) -> Unit,
    onShowClick: (String) -> Unit
) {
    val context = LocalContext.current
    val module = remember(context) { AppModule.from(context) }
    val session = module.fanartSession
    val scope = rememberCoroutineScope()
    val signedIn = rememberFanartSignedIn()
    val liked by session.likedIds.collectAsState()
    val myArtist by session.myArtist.collectAsState()

    var fanart by remember { mutableStateOf<Fanart?>(null) }
    var phase by remember { mutableStateOf(DetailPhase.LOADING) }
    var tags by remember { mutableStateOf(FanartTags()) }
    var likeBusy by remember { mutableStateOf(false) }
    var showMenu by remember { mutableStateOf(false) }
    var showReport by remember { mutableStateOf(false) }
    var confirmDelete by remember { mutableStateOf(false) }
    var confirmBlock by remember { mutableStateOf(false) }
    var showSignIn by remember { mutableStateOf(false) }
    var message by remember { mutableStateOf<String?>(null) }
    var errorMessage by remember { mutableStateOf<String?>(null) }

    suspend fun load() {
        session.refreshIfNeeded()
        try {
            val f = module.fanartGallery.fanart(fanartId)
            fanart = f
            tags = FanartTags.resolve(module, f.idolIds, f.songIds, f.showIds)
            phase = DetailPhase.LOADED
        } catch (e: Exception) {
            phase = if (FanartUnavailable.isNotFound(e)) DetailPhase.MISSING else DetailPhase.FAILED
        }
    }
    LaunchedEffect(fanartId) {
        delay(ImasMotion.LOAD_AFTER_TRANSITION_MS)
        load()
    }

    fun requireSignIn(action: () -> Unit) {
        if (session.isSignedIn) action() else showSignIn = true
    }

    /** ♡ は公開中の絵だけ (確認待ち・非公開に付けるとサーバが 404 を返す)。 */
    fun isLikable(f: Fanart) = (f.status ?: "published") == "published"

    suspend fun toggleLike(f: Fanart) {
        if (!session.isSignedIn) { showSignIn = true; return }
        if (likeBusy) return
        likeBusy = true
        try {
            val count = session.toggleLike(f.id)
            fanart = fanart?.copy(likeCount = count)
        } catch (e: Exception) {
            errorMessage = e.message
        } finally {
            likeBusy = false
        }
    }

    @Composable
    fun MenuItems(f: Fanart) {
        if (session.isMine(f)) {
            DropdownMenuItem(
                text = { Text("削除", color = DS.danger) },
                leadingIcon = { Icon(Icons.Filled.Delete, null, tint = DS.danger) },
                onClick = { showMenu = false; confirmDelete = true }
            )
        } else {
            DropdownMenuItem(
                text = { Text("通報") },
                leadingIcon = { Icon(Icons.Filled.ReportProblem, null) },
                onClick = { showMenu = false; requireSignIn { showReport = true } }
            )
            if (f.artist != null) {
                DropdownMenuItem(
                    text = { Text("この作者を見ない") },
                    leadingIcon = { Icon(Icons.Filled.VisibilityOff, null) },
                    onClick = { showMenu = false; requireSignIn { confirmBlock = true } }
                )
            }
        }
    }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(fanart?.title ?: "ファンアート", maxLines = 1, overflow = TextOverflow.Ellipsis) },
                navigationIcon = {
                    IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "戻る") }
                },
                actions = {
                    fanart?.let { f ->
                        Box {
                            IconButton(onClick = { showMenu = true }) { Icon(Icons.Filled.MoreVert, contentDescription = "その他") }
                            DropdownMenu(expanded = showMenu, onDismissRequest = { showMenu = false }) { MenuItems(f) }
                        }
                    }
                }
            )
        }
    ) { padding ->
        Box(Modifier.fillMaxSize().padding(padding)) {
            when (phase) {
                DetailPhase.LOADING -> ImasLoadingState()
                DetailPhase.MISSING -> ImasEmptyState(
                    icon = Icons.Filled.Palette, title = "この絵は見られません", message = "作者が削除したか、公開をやめた絵です。"
                )
                DetailPhase.FAILED -> ImasEmptyState(
                    icon = Icons.Filled.WifiOff, title = "読み込めませんでした", actionTitle = "もう一度",
                    onAction = { scope.launch { load() } }
                )
                DetailPhase.LOADED -> fanart?.let { f ->
                    val openUrl: (String) -> Unit = { url ->
                        runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url))) }
                    }
                    Column(
                        Modifier
                            .fillMaxSize()
                            .verticalScroll(rememberScrollState())
                            .padding(horizontal = DS.Space.screen)
                            .padding(top = DS.Space.gap, bottom = DS.Space.section),
                        verticalArrangement = Arrangement.spacedBy(DS.Space.gapLoose)
                    ) {
                        ImasZoomableImage(
                            url = f.imageUrl,
                            aspect = f.aspect,
                            contentDescription = f.title ?: "ファンアート",
                            onDoubleTap = if (isLikable(f)) ({
                                // ダブルタップは付けるだけ (付いていれば何もしない。Instagram と同じ)。
                                if (f.id !in liked) scope.launch { toggleLike(f) }
                            }) else null
                        )
                        val status = f.status
                        if (status != null && status != "published") {
                            val info = fanartStatusInfo(status, f.holdReason)
                            ImasNotice(kind = ImasNoticeKind.INFO, title = info.label, message = info.note)
                        }
                        ImasFanartCredit(
                            artistName = f.artist?.name ?: "作者",
                            date = f.publishedAt?.let { fanartDisplayDate(it) },
                            sourceTitle = f.sourceUrl?.let { fanartSourceTitle(it) },
                            isLiked = f.id in liked,
                            likeCount = f.likeCount,
                            isLikeBusy = likeBusy,
                            onArtist = { f.artist?.let { onArtistClick(it.id) } },
                            onSource = f.sourceUrl?.let { url -> { openUrl(url) } },
                            onLike = if (isLikable(f)) ({ scope.launch { toggleLike(f) } }) else null
                        )
                        if (f.title != null || f.caption != null) {
                            Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)) {
                                f.title?.let { Text(it, style = ImasTextRole.CARD_TITLE.style, color = ImasTextRole.CARD_TITLE.color) }
                                f.caption?.let { Text(it, style = ImasTextRole.BODY.style, color = ImasTextRole.BODY.color) }
                            }
                        }
                        if (!tags.isEmpty) {
                            ImasChipFlow {
                                FanartTagRows(tags, onIdolClick, onSongClick, onShowClick)
                            }
                        }
                        ImasNote("絵の著作権は作者にあります。作者の許可なく保存・転載・AI の学習に使わないでください。")
                    }
                }
            }
        }
    }

    ImasChoiceDialog(
        title = "通報の理由",
        isPresented = showReport,
        message = "運営が確認します。2 人から届いた絵は、確認が済むまで隠します。",
        options = remember { fanartReportReasons().map { it.key to it.label } },
        onPick = { key ->
            scope.launch {
                try {
                    module.fanartGallery.report(fanartId, key, null)
                    message = "通報しました。運営が確認します。"
                } catch (e: Exception) {
                    errorMessage = e.message
                }
            }
        },
        onDismiss = { showReport = false }
    )
    ImasConfirmDestructive(
        title = "この絵を削除しますか？", isPresented = confirmDelete, onDismiss = { confirmDelete = false },
        message = "削除すると元に戻せません。",
        onConfirm = {
            scope.launch {
                try {
                    module.fanartGallery.delete(fanartId)
                    session.didDelete(fanartId)
                    onBack()
                } catch (e: Exception) {
                    errorMessage = e.message
                }
            }
        }
    )
    ImasConfirmDestructive(
        title = "この作者の絵を見ないようにしますか？", isPresented = confirmBlock, onDismiss = { confirmBlock = false },
        actionTitle = "見ない", message = "マイページの「自分のファンアート」からいつでも戻せます。",
        onConfirm = {
            val artist = fanart?.artist ?: return@ImasConfirmDestructive
            scope.launch {
                try {
                    session.setBlocked(artist, true)
                    onBack()
                } catch (e: Exception) {
                    errorMessage = e.message
                }
            }
        }
    )
    if (showSignIn) FanartSignInSheet(onDismiss = { showSignIn = false })
    ImasErrorAlert(errorMessage, onDismiss = { errorMessage = null }, title = "できませんでした")
    ImasCompletionAlert(title = "通報しました", message = message, onDismiss = { message = null })
}

private enum class DetailPhase { LOADING, MISSING, FAILED, LOADED }

/** タグの札を並べる (作品とその投稿の確認で共通)。 */
@Composable
internal fun FanartTagRows(
    tags: FanartTags,
    onIdolClick: ((String) -> Unit)? = null,
    onSongClick: ((String) -> Unit)? = null,
    onShowClick: ((String) -> Unit)? = null,
    onRemoveIdol: ((String) -> Unit)? = null,
    onRemoveSong: ((String) -> Unit)? = null,
    onRemoveShow: ((String) -> Unit)? = null
) {
    tags.idols.forEach { idol ->
        ImasFanartTag(
            text = idol.name,
            kind = ImasFanartTagKind.Idol(iconLabel = idol.shortName, entityId = idol.id),
            seed = idol.color, brand = idol.brandId,
            onClick = onIdolClick?.let { { it(idol.id) } },
            onRemove = onRemoveIdol?.let { { it(idol.id) } }
        )
    }
    tags.songs.forEach { song ->
        ImasFanartTag(
            text = song.title, kind = ImasFanartTagKind.Song, brand = song.brandId,
            onClick = onSongClick?.let { { it(song.id) } },
            onRemove = onRemoveSong?.let { { it(song.id) } }
        )
    }
    tags.shows.forEach { entry ->
        ImasFanartTag(
            text = entry.title, kind = ImasFanartTagKind.Show, brand = entry.brandId,
            onClick = onShowClick?.let { { it(entry.showId) } },
            onRemove = onRemoveShow?.let { { it(entry.showId) } }
        )
    }
}

/** 作品に付いたタグを手元のマスタで引いたもの (マスタに無い id は出さない)。 */
data class FanartTags(
    val idols: List<com.fugaif.imaslivedb.data.model.Idol> = emptyList(),
    val songs: List<com.fugaif.imaslivedb.data.model.Song> = emptyList(),
    val shows: List<ShowEntry> = emptyList()
) {
    data class ShowEntry(val showId: String, val title: String, val brandId: String?)

    val isEmpty: Boolean get() = idols.isEmpty() && songs.isEmpty() && shows.isEmpty()

    companion object {
        /** 並びは付けた順 (マスタの並びではなく)。 */
        suspend fun resolve(module: AppModule, idolIds: List<String>, songIds: List<String>, showIds: List<String>): FanartTags {
            val idolById = module.idolRepository.fetchIdolsByIds(idolIds).associateBy { it.id }
            val songById = module.songRepository.fetchSongsByIds(songIds).associateBy { it.id }
            val shows = showIds.mapNotNull { id ->
                val show = module.eventRepository.fetchShowInfo(id)?.show ?: return@mapNotNull null
                val event = module.eventRepository.fetchEvent(show.eventId)
                val title = event?.let { showDisplayTitle(it.name, show.name, show.date) } ?: show.name
                ShowEntry(show.id, title, event?.brandId)
            }
            return FanartTags(idolIds.mapNotNull { idolById[it] }, songIds.mapNotNull { songById[it] }, shows)
        }
    }
}
