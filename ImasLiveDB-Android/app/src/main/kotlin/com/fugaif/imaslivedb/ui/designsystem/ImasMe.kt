package com.fugaif.imaslivedb.ui.designsystem

import android.graphics.Bitmap
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.systemBars
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.windowInsetsPadding
import com.fugaif.imaslivedb.ui.theme.imasPress
import androidx.compose.ui.draw.drawBehind
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectTransformGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.AccountCircle
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathFillType
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import uniffi.imas_core.UserAvatarCropRect
import uniffi.imas_core.UserAvatarPan
import uniffi.imas_core.userAvatarClampPan
import uniffi.imas_core.userAvatarCropRect

// =============================================================================
// 自分 (iOS DesignSystem/Components/ImasMe.swift と対)
//
// ImasMeAvatar      自分のアイコン。上げた写真があれば写真、無ければ頭文字の判子、サインインしていなければ人の記号。
//                   プロデュースの右上 (30) と「自分」の画面の頭 (60)。
// ImasAvatarCropper プロフィール画像を丸に収めて切り抜く。指で動かし、2 本の指で大きさを変える。
//                   動かせる範囲と切り抜く四角はコア (user_avatar.rs)。
// ImasSideMenu      左から出る横メニュー (画面の 8 割・最大 360)。外は暗く伏せ、押すか左へ払うと閉じる。
// imasSideMenuEdge  タブのルートの左端から右へ払って横メニューを開く口。
// ImasSideMenuHeader 横メニューの頭 (自分のアイコン 56・表示名・@ID)。押すと「自分」。
// =============================================================================

/**
 * 自分のアイコン。写真 (自前で上げたもの、無ければ Google ログインの写真) → 頭文字の判子 → サインインしていなければ人の記号。
 * 判子はアイドルの判子 ([ImasAvatar]) と同じ形で、色は環境の実体色。
 *
 * @param monogram 判子に書く 1 字 (コアの `userAvatarMonogram`)。null はサインインしていない。
 */
@Composable
fun ImasMeAvatar(monogram: String?, imageUrl: String? = null, size: Dp = 30.dp, modifier: Modifier = Modifier) {
    if (monogram != null) {
        ImasAvatar(label = monogram, size = size, imageUrl = imageUrl, modifier = modifier, reservesPickRing = false)
    } else {
        Icon(
            Icons.Outlined.AccountCircle,
            contentDescription = L10n.Design.meSignedOutA11y.resolve(),
            tint = DS.ink2,
            modifier = modifier.size(size)
        )
    }
}

/**
 * プロフィール画像を丸に収めて切り抜く (iOS `ImasAvatarCropper`)。枠は幅いっぱいの正方形、丸の外は暗く伏せる。
 * 指で動かし、2 本の指で大きさを変える (動かせる範囲はコアが収める = 丸に空きができない)。
 * 決める操作は呼ぶ側の帯 ([ImasSheetToolbar] の Submit) に置き、[cropRect] で元の画像の px の四角を渡す。
 */
class ImasAvatarCropState {
    var pan by mutableStateOf(UserAvatarPan(zoom = 1.0, offsetX = 0.0, offsetY = 0.0))
    /** 枠の一辺 (px)。 */
    var side by mutableStateOf(0f)

    fun cropRect(bitmap: Bitmap): UserAvatarCropRect =
        userAvatarCropRect(bitmap.width.toDouble(), bitmap.height.toDouble(), side.toDouble(), pan)
}

@Composable
fun ImasAvatarCropper(
    bitmap: Bitmap,
    state: ImasAvatarCropState,
    hint: String,
    modifier: Modifier = Modifier,
    guideline: String? = null
) {
    val w = bitmap.width.toDouble()
    val h = bitmap.height.toDouble()
    val image = remember(bitmap) { bitmap.asImageBitmap() }
    val board = DS.board
    val ring = DS.boardInk
    Column(
        modifier.fillMaxSize().background(DS.bg).padding(top = DS.Space.gapLoose),
        verticalArrangement = Arrangement.spacedBy(DS.Space.section),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        BoxWithConstraints(Modifier.fillMaxWidth().aspectRatio(1f).clipToBounds()) {
            val sidePx = with(LocalDensity.current) { maxWidth.toPx() }
            state.side = sidePx
            val current by rememberUpdatedState(state)
            val fill = sidePx / minOf(w, h).toFloat()
            val scale = fill * state.pan.zoom.toFloat()
            val dw = with(LocalDensity.current) { (w.toFloat() * scale).toDp() }
            val dh = with(LocalDensity.current) { (h.toFloat() * scale).toDp() }
            Box(
                Modifier
                    .fillMaxSize()
                    .pointerInput(bitmap) {
                        detectTransformGestures { _, pan, zoom, _ ->
                            val p = current.pan
                            current.pan = userAvatarClampPan(
                                w, h, current.side.toDouble(),
                                UserAvatarPan(zoom = p.zoom * zoom, offsetX = p.offsetX + pan.x, offsetY = p.offsetY + pan.y)
                            )
                        }
                    }
                    .semantics { contentDescription = L10n.Design.meCropA11y.text() },
                contentAlignment = Alignment.Center
            ) {
                Image(
                    bitmap = image,
                    contentDescription = null,
                    contentScale = ContentScale.FillBounds,
                    modifier = Modifier
                        .size(dw, dh)
                        .graphicsLayer {
                            translationX = state.pan.offsetX.toFloat()
                            translationY = state.pan.offsetY.toFloat()
                        }
                )
                // 丸の外を伏せる (偶奇の塗りで丸だけ抜く)。
                Canvas(Modifier.fillMaxSize()) {
                    val path = Path().apply {
                        fillType = PathFillType.EvenOdd
                        addRect(Rect(Offset.Zero, size))
                        addOval(Rect(Offset.Zero, size))
                    }
                    drawPath(path, board.copy(alpha = 0.62f))
                    drawCircle(ring.copy(alpha = 0.9f), radius = size.minDimension / 2 - 1.dp.toPx(), style = Stroke(1.5.dp.toPx()))
                }
            }
        }
        Column(
            Modifier.padding(horizontal = DS.Space.rowH),
            verticalArrangement = Arrangement.spacedBy(DS.Space.gap),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Text(hint, style = ImasTextRole.NOTE.style, color = ImasTextRole.NOTE.color, textAlign = TextAlign.Center)
            guideline?.let {
                Text(it, style = ImasTextRole.META.style, color = ImasTextRole.META.color, textAlign = TextAlign.Center)
            }
        }
    }
}

/** 切り抜いた正方形を一辺 `userAvatarEdge()` の JPEG にする (元の付帯情報は持ち越さない)。 */
fun squareAvatarJpeg(bitmap: Bitmap, crop: UserAvatarCropRect): ByteArray? = runCatching {
    val x = crop.x.toInt().coerceIn(0, bitmap.width - 1)
    val y = crop.y.toInt().coerceIn(0, bitmap.height - 1)
    val side = crop.side.toInt().coerceAtMost(minOf(bitmap.width - x, bitmap.height - y)).coerceAtLeast(1)
    val edge = uniffi.imas_core.userAvatarEdge().toInt()
    val cropped = Bitmap.createBitmap(bitmap, x, y, side, side)
    val scaled = Bitmap.createScaledBitmap(cropped, edge, edge, true)
    java.io.ByteArrayOutputStream().use { out ->
        scaled.compress(Bitmap.CompressFormat.JPEG, (uniffi.imas_core.userAvatarJpegQuality() * 100).toInt(), out)
        out.toByteArray()
    }
}.getOrNull()

// MARK: - 横メニュー

/** 左から出る横メニュー (iOS `ImasSideMenu`)。アプリのルートで本体の上に重ねる。 */
@Composable
fun ImasSideMenu(isOpen: Boolean, onClose: () -> Unit, content: @Composable androidx.compose.foundation.layout.ColumnScope.() -> Unit) {
    val progress by androidx.compose.animation.core.animateFloatAsState(if (isOpen) 1f else 0f, label = "side_menu")
    var drag by remember { mutableStateOf(0f) }
    if (progress == 0f && !isOpen) return
    androidx.activity.compose.BackHandler(enabled = isOpen, onBack = onClose)
    val line = DS.line
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val density = LocalDensity.current
        val width = minOf(maxWidth * 0.8f, 360.dp)
        val widthPx = with(density) { width.toPx() }
        val shownPx = -widthPx * (1f - progress) + minOf(0f, drag)
        Box(
            Modifier
                .fillMaxSize()
                // 伏せの色は明暗どちらでも黒 (ダークの面の色で伏せると本体と見分けが付かない)。
                .background(androidx.compose.ui.graphics.Color.Black.copy(alpha = (if (androidx.compose.foundation.isSystemInDarkTheme()) 0.55f else 0.4f) * progress))
                .pointerInput(Unit) { detectTapGestures { onClose() } }
                .semantics { contentDescription = L10n.Design.meCloseMenuA11y.text() }
        )
        Column(
            Modifier
                .fillMaxHeight()
                .width(width)
                .graphicsLayer { translationX = shownPx }
                .background(DS.bg)
                .drawBehind {
                    drawLine(line, Offset(size.width, 0f), Offset(size.width, size.height), strokeWidth = 1.dp.toPx())
                }
                .pointerInput(Unit) {
                    detectHorizontalDragGestures(
                        onDragEnd = {
                            if (drag < -widthPx * 0.3f) onClose()
                            drag = 0f
                        },
                        onDragCancel = { drag = 0f }
                    ) { _, d: Float -> drag = minOf(0f, drag + d) }
                }
                .windowInsetsPadding(WindowInsets.systemBars),
            content = content
        )
    }
}

/**
 * タブのルートの左端から右へ払って横メニューを開く口 (iOS `ImasSideMenuEdge`)。
 * 左端の細い帯だけが指を受ける (帯の外の横スクロールは邪魔しない)。本体の上の Box で左に寄せて置く。
 */
@Composable
fun ImasSideMenuEdgeStrip(open: () -> Unit, modifier: Modifier = Modifier) {
    var total by remember { mutableStateOf(0f) }
    Box(
        modifier
            .fillMaxHeight()
            .width(18.dp)
            .pointerInput(Unit) {
                detectHorizontalDragGestures(
                    onDragStart = { total = 0f },
                    onDragEnd = { if (total > 50.dp.toPx()) open() }
                ) { _, d: Float -> total += d }
            }
    )
}

/** 横メニューの頭 (iOS `ImasSideMenuHeader`)。自分のアイコン 56・表示名・@ID。押すと「自分」。 */
@Composable
fun ImasSideMenuHeader(monogram: String?, title: String, subtitle: String?, imageUrl: String? = null, onOpen: () -> Unit) {
    Column(
        Modifier
            .fillMaxWidth()
            .imasPress(onClick = onOpen)
            .padding(horizontal = DS.Space.rowH, vertical = DS.Space.gapLoose),
        verticalArrangement = Arrangement.spacedBy(DS.Space.gap)
    ) {
        ImasMeAvatar(monogram = monogram, imageUrl = imageUrl, size = 56.dp)
        Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)) {
            Text(title, style = ImasTextRole.CARD_TITLE.style, color = ImasTextRole.CARD_TITLE.color, maxLines = 2)
            subtitle?.let { Text(it, style = ImasTextRole.ROW_SUBTITLE.style, color = ImasTextRole.ROW_SUBTITLE.color, maxLines = 1) }
        }
    }
}
