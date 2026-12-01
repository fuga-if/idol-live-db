package com.fugaif.imaslivedb.ui.fanart

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.OpenInNew
import androidx.compose.material.icons.filled.MoreVert
import androidx.compose.material.icons.filled.Visibility
import androidx.compose.material.icons.filled.VisibilityOff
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
import com.fugaif.imaslivedb.data.fanart.FanartArtist
import com.fugaif.imaslivedb.data.fanart.FanartArtistPage
import com.fugaif.imaslivedb.data.fanart.FanartScope
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasConfirmDestructive
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasNotice
import com.fugaif.imaslivedb.ui.designsystem.ImasNoticeKind
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasMotion
import com.fugaif.imaslivedb.ui.theme.ImasNumeralSize
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import kotlinx.coroutines.async
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/**
 * ファンアートの作者のページ。名前・pixiv と X へのリンク・公開中の絵の石垣。
 * ⋯ で「この作者を見ない / 見ないのをやめる」。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun FanartArtistView(
    artistId: String,
    onBack: () -> Unit,
    onFanartClick: (String) -> Unit
) {
    val context = LocalContext.current
    val module = remember(context) { AppModule.from(context) }
    val session = module.fanartSession
    val scope = rememberCoroutineScope()
    val signedIn = rememberFanartSignedIn()
    val blocked by session.blockedArtists.collectAsState()
    val myArtist by session.myArtist.collectAsState()
    val model = remember(artistId) { FanartBoardModel(module) }
    val scroll = rememberScrollState()
    var page by remember { mutableStateOf<FanartArtistPage?>(null) }
    var showMenu by remember { mutableStateOf(false) }
    var showSignIn by remember { mutableStateOf(false) }
    var confirmBlock by remember { mutableStateOf(false) }
    var errorMessage by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(artistId) {
        delay(ImasMotion.LOAD_AFTER_TRANSITION_MS)
        val p = async { runCatching { module.fanartGallery.artistPage(artistId) }.getOrNull() }
        model.start(FanartScope.Artist(artistId))
        page = p.await()
    }
    LoadMoreOnScroll(scroll, model)

    fun setBlocked(artist: FanartArtist, value: Boolean) {
        scope.launch {
            try {
                session.setBlocked(artist, value)
            } catch (e: Exception) {
                errorMessage = e.message
            }
        }
    }

    val isBlocked = page?.let { p -> blocked.any { it.id == p.artist.id } } == true
    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(page?.artist?.name ?: "作者", maxLines = 1, overflow = TextOverflow.Ellipsis) },
                navigationIcon = {
                    IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "戻る") }
                },
                actions = {
                    val artist = page?.artist
                    if (artist != null && (isBlocked || myArtist?.id != artist.id)) {
                        Box {
                            IconButton(onClick = { showMenu = true }) { Icon(Icons.Filled.MoreVert, contentDescription = "その他") }
                            DropdownMenu(expanded = showMenu, onDismissRequest = { showMenu = false }) {
                                if (isBlocked) {
                                    DropdownMenuItem(
                                        text = { Text("見ないのをやめる") },
                                        leadingIcon = { Icon(Icons.Filled.Visibility, null) },
                                        onClick = { showMenu = false; setBlocked(artist, false) }
                                    )
                                } else {
                                    DropdownMenuItem(
                                        text = { Text("この作者を見ない") },
                                        leadingIcon = { Icon(Icons.Filled.VisibilityOff, null) },
                                        onClick = {
                                            showMenu = false
                                            if (session.isSignedIn) confirmBlock = true else showSignIn = true
                                        }
                                    )
                                }
                            }
                        }
                    }
                }
            )
        }
    ) { padding ->
        Column(
            Modifier
                .fillMaxSize()
                .padding(padding)
                .verticalScroll(scroll)
                .padding(horizontal = DS.Space.screen)
                .padding(top = DS.Space.gap, bottom = DS.Space.section),
            verticalArrangement = Arrangement.spacedBy(DS.Space.section)
        ) {
            page?.let { ArtistHeader(it, onOpen = { url -> runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url))) } }) }
            if (isBlocked) {
                ImasNotice(
                    kind = ImasNoticeKind.INFO,
                    title = "この作者の絵は見ないようにしています",
                    message = "一覧やアイドルのページには出ません。右上の ⋯ から戻せます。"
                )
            } else {
                FanartBoardContent(model = model, onFanartClick = onFanartClick, showsSummary = false)
            }
        }
    }
    ImasConfirmDestructive(
        title = "この作者の絵を見ないようにしますか？", isPresented = confirmBlock, onDismiss = { confirmBlock = false },
        actionTitle = "見ない", message = "マイページの「自分のファンアート」からいつでも戻せます。",
        onConfirm = { page?.artist?.let { setBlocked(it, true) } }
    )
    if (showSignIn) FanartSignInSheet(onDismiss = { showSignIn = false })
    ImasErrorAlert(errorMessage, onDismiss = { errorMessage = null }, title = "できませんでした")
}

@Composable
private fun ArtistHeader(page: FanartArtistPage, onOpen: (String) -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gapLoose)) {
        Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)) {
            Text("ARTIST", style = ImasTextRole.IMPRINT.style, color = DS.ink3)
            Text(page.artist.name, style = ImasTextRole.HERO_TITLE.style, color = ImasTextRole.HERO_TITLE.color)
            Row(horizontalArrangement = Arrangement.spacedBy(DS.Space.gapTight)) {
                Text("${page.publishedCount}", style = ImasNumeralSize.MEDIUM.style, color = DS.ink)
                Text("枚を公開", style = ImasTextRole.META.style, color = ImasTextRole.META.color)
            }
        }
        val links = listOf("pixiv" to page.artist.pixivUrl, "X" to page.artist.xUrl).mapNotNull { (name, url) -> url?.let { name to it } }
        if (links.isNotEmpty()) {
            Row(horizontalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                links.forEach { (name, url) ->
                    Box(Modifier.weight(1f)) {
                        ImasButton(
                            title = name, onClick = { onOpen(url) }, icon = Icons.AutoMirrored.Filled.OpenInNew,
                            role = ImasButtonRole.SECONDARY, size = ImasButtonSize.MEDIUM, fillsWidth = true
                        )
                    }
                }
            }
        }
    }
}
