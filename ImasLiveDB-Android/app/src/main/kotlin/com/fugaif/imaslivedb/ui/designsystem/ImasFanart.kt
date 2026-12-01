package com.fugaif.imaslivedb.ui.designsystem

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.calculatePan
import androidx.compose.foundation.gestures.calculateZoom
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.sizeIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.OpenInNew
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.ConfirmationNumber
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.MusicNote
import androidx.compose.material.icons.filled.Schedule
import androidx.compose.material.icons.outlined.FavoriteBorder
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.positionChanged
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.foundation.Image
import coil3.compose.SubcomposeAsyncImage
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasNumeralSize
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.ui.theme.ImasType
import com.fugaif.imaslivedb.ui.theme.imasPress
import com.fugaif.imaslivedb.ui.theme.rememberImasHaptics
import kotlinx.coroutines.delay

// =============================================================================
// ファンアートの部品 (docs/DESIGN_SYSTEM.md §6.18。iOS `Media/ImasFanart.swift` の移植)
//
// 用途      ImasFanartThumb   絵 1 枚 (縦横比を保つ / 段の 3 枚は 3:4 に切る)。紙に貼った絵の見立てで細い線の縁。
//           ImasFanartBoard   一覧の石垣 (2 列)。どの絵をどの列に積むかはコア (`fanartBoardLayout`)。
//           ImasFanartStrip   詳細の段の 3 枚 (3:4 に切って横に並べる)。
//           ImasFanartTag     作品に付いたアイドル・曲・公演の札。行頭の色の帯 + アイコン (アイドルは写真か判子)。
//           ImasFanartCredit  作品の作者と元の投稿 (いちばん目立たせる) と ♡。
//           ImasHeartButton   ♡ と数。押すと担当色で塗る。
//           ImasZoomableImage 作品を大きく見せる。ピンチで拡大、ダブルタップで ♡ (♡ が浮いて消える)。
//           ImasStepIndicator 3 段ほどの手順の進み (① 絵 ― ② タグ ― ③ 確認)。
// 使わない  ジャケ → ImasArtwork / 参考動画 → 動画のサムネ / 端末に置いた写真 → ギャラリー
// 状態      読み込み中・読めないとき = 面の中の面 (DS.surface2) の地だけ。確認待ちの札は ImasMediaBadge を重ねる。
// やらない  丸いチップ (タグはアイドルの色の帯が入った四角い札)。保存・共有のボタン (作者の権利のため)。
// =============================================================================

// MARK: - 絵 1 枚

/**
 * 絵 1 枚。縦横比を保つ (段の 3 枚は [cropAspect] = 4/3 で切る)。
 *
 * @param url 絵の URL (file URL も可)。
 * @param localImage 手元の画像 (投稿する前の見本)。あれば [url] より優先。
 * @param aspect 縦 ÷ 横。
 * @param cropAspect 枠の縦 ÷ 横を決めて切る。null なら絵の比のまま。
 * @param badge 左上に重ねる札 (確認待ちなど)。
 */
@Composable
fun ImasFanartThumb(
    url: String?,
    modifier: Modifier = Modifier,
    localImage: ImageBitmap? = null,
    aspect: Float = 1f,
    cropAspect: Float? = null,
    badge: String? = null,
    contentDescription: String = "ファンアート"
) {
    val shape = RoundedCornerShape(DS.rTag)
    val ratio = 1f / (cropAspect ?: aspect).coerceIn(0.25f, 4f)
    Box(
        modifier
            .fillMaxWidth()
            .aspectRatio(ratio)
            .clip(shape)
            .background(DS.surface2)
            .border(BorderStroke(0.5.dp, DS.line), shape)
            .clearAndSetSemantics { this.contentDescription = contentDescription; role = Role.Image }
    ) {
        if (localImage != null) {
            Image(bitmap = localImage, contentDescription = null, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize())
        } else if (url != null) {
            SubcomposeAsyncImage(
                model = url,
                contentDescription = null,
                contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize(),
                loading = { Box(Modifier.fillMaxSize().background(DS.surface2)) },
                error = { Box(Modifier.fillMaxSize().background(DS.surface2)) }
            )
        }
        if (badge != null) {
            ImasMediaBadge(Icons.Filled.Schedule, label = badge, modifier = Modifier.align(Alignment.TopStart))
        }
    }
}

// MARK: - 石垣

/** 縦横比を保って 2 列に積む。[columns] は列ごとの [items] の添字 (コアの `fanartBoardLayout`)。 */
@Composable
fun <T> ImasFanartBoard(
    items: List<T>,
    columns: List<List<Int>>,
    modifier: Modifier = Modifier,
    cell: @Composable (T) -> Unit
) {
    Row(modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(DS.Space.gapTight)) {
        columns.forEach { column ->
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)) {
                column.filter { it < items.size }.forEach { i -> cell(items[i]) }
            }
        }
    }
}

// MARK: - 段の 3 枚

/** 詳細の段。3 枚を 3:4 に切って横に並べる (足りないときも 1 枚の幅は 3 等分のまま)。 */
@Composable
fun ImasFanartStrip(urls: List<String?>, onTap: (Int) -> Unit, modifier: Modifier = Modifier, labels: List<String> = emptyList()) {
    Row(modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(DS.Space.gapTight)) {
        repeat(3) { i ->
            Box(Modifier.weight(1f)) {
                if (i < urls.size) {
                    ImasFanartThumb(
                        url = urls[i],
                        cropAspect = 4f / 3f,
                        contentDescription = labels.getOrNull(i)?.takeIf { it.isNotEmpty() } ?: "ファンアート",
                        modifier = Modifier.imasPress(onClickLabel = "ファンアートを開く") { onTap(i) }
                    )
                } else {
                    Box(Modifier.fillMaxWidth().aspectRatio(3f / 4f))
                }
            }
        }
    }
}

// MARK: - 札

/** 札の種類。アイドルはアイコン (写真か略称の判子) を必ず出す。 */
sealed interface ImasFanartTagKind {
    /** [entityId] はアイドルの id (端末に取り込んだ写真を引く)。 */
    data class Idol(val iconLabel: String, val imageUrl: String? = null, val entityId: String? = null) : ImasFanartTagKind
    data object Song : ImasFanartTagKind
    data object Show : ImasFanartTagKind
}

/**
 * 作品に付いたアイドル・曲・公演の札。**丸いチップにしない**。四角い札の行頭に色の帯 ([ImasLeadBar])、
 * アイドルはアイコン 22 (写真か判子)、曲・公演は記号。
 *
 * @param onClick 押すとその詳細へ。null なら押せない。
 * @param onRemove 渡すと末尾に × を出し、押すと外す (投稿の画面)。
 */
@Composable
fun ImasFanartTag(
    text: String,
    kind: ImasFanartTagKind,
    modifier: Modifier = Modifier,
    seed: String? = null,
    brand: String? = null,
    onClick: (() -> Unit)? = null,
    onRemove: (() -> Unit)? = null
) {
    val shape = RoundedCornerShape(DS.rTag)
    val glyph = with(LocalDensity.current) { 12.sp.toDp() }
    Row(
        modifier
            .then(if (onClick != null) Modifier.imasPress(onClickLabel = text, onClick = onClick) else Modifier)
            .height(IntrinsicSize.Min)
            .sizeIn(minHeight = DS.Size.chip)
            .background(DS.surface, shape)
            .border(BorderStroke(1.dp, DS.line), shape)
            .clip(shape),
        horizontalArrangement = Arrangement.spacedBy(DS.Space.gap),
        verticalAlignment = Alignment.CenterVertically
    ) {
        ImasLeadBar(seedHex = seed, brandId = brand, height = null)
        when (kind) {
            is ImasFanartTagKind.Idol -> ImasAvatar(
                label = kind.iconLabel, seed = seed, brand = brand, size = 22.dp,
                imageUrl = kind.imageUrl, entityId = kind.entityId, reservesPickRing = false
            )
            ImasFanartTagKind.Song -> Icon(Icons.Filled.MusicNote, null, tint = DS.ink2, modifier = Modifier.size(glyph))
            ImasFanartTagKind.Show -> Icon(Icons.Filled.ConfirmationNumber, null, tint = DS.ink2, modifier = Modifier.size(glyph))
        }
        Text(
            text,
            style = ImasTextRole.CHIP.style,
            color = DS.ink,
            maxLines = 1,
            modifier = Modifier.padding(end = if (onRemove == null) DS.Space.gapLoose else 0.dp)
        )
        if (onRemove != null) {
            Box(
                Modifier
                    .size(DS.Size.chip)
                    .clickable(
                        interactionSource = remember { MutableInteractionSource() },
                        indication = null,
                        role = Role.Button,
                        onClickLabel = "$text を外す",
                        onClick = onRemove
                    ),
                contentAlignment = Alignment.Center
            ) {
                Icon(Icons.Filled.Close, contentDescription = "$text を外す", tint = DS.ink2, modifier = Modifier.size(with(LocalDensity.current) { 11.sp.toDp() }))
            }
        }
    }
}

// MARK: - ♡

/** ♡ と数。ON は担当色 ([DS.pick])。 */
@Composable
fun ImasHeartButton(
    isOn: Boolean,
    count: Int,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    isBusy: Boolean = false
) {
    val haptics = rememberImasHaptics()
    var last by remember { mutableStateOf(isOn) }
    LaunchedEffect(isOn) {
        if (isOn != last) {
            last = isOn
            haptics.impactLight()
        }
    }
    Row(
        modifier
            .sizeIn(minWidth = DS.Size.touch, minHeight = DS.Size.touch)
            .clearAndSetSemantics {
                contentDescription = if (isOn) "♡ を外す" else "♡ を付ける"
                stateDescription = "$count"
                role = Role.Button
            }
            .clickable(
                interactionSource = remember { MutableInteractionSource() },
                indication = null,
                enabled = !isBusy,
                role = Role.Button,
                onClick = onClick
            ),
        horizontalArrangement = Arrangement.spacedBy(DS.Space.gapTight, Alignment.CenterHorizontally),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Icon(
            if (isOn) Icons.Filled.Favorite else Icons.Outlined.FavoriteBorder,
            contentDescription = null,
            tint = if (isOn) DS.pick else DS.ink2,
            modifier = Modifier.size(with(LocalDensity.current) { 20.sp.toDp() })
        )
        if (count > 0) Text("$count", style = ImasNumeralSize.SMALL.style, color = DS.ink2)
    }
}

// MARK: - 作者と元の投稿

/**
 * 作品の下に置く作者の欄。上下を墨の線で挟み、作者名を大きく、元の投稿へのボタンを全幅で。
 *
 * @param date 「2026年11月20日」。
 * @param sourceTitle 「pixiv で元の投稿を見る」。無ければボタンを出さない。
 */
@Composable
fun ImasFanartCredit(
    artistName: String,
    isLiked: Boolean,
    likeCount: Int,
    onArtist: () -> Unit,
    onLike: (() -> Unit)?,
    modifier: Modifier = Modifier,
    date: String? = null,
    sourceTitle: String? = null,
    isLikeBusy: Boolean = false,
    onSource: (() -> Unit)? = null
) {
    val ink = DS.ink
    Column(
        modifier
            .fillMaxWidth()
            .drawBehind {
                val w = 1.dp.toPx()
                drawLine(ink, Offset(0f, w / 2), Offset(size.width, w / 2), w)
                drawLine(ink, Offset(0f, size.height - w / 2), Offset(size.width, size.height - w / 2), w)
            }
            .padding(vertical = DS.Space.gapLoose),
        verticalArrangement = Arrangement.spacedBy(DS.Space.gapLoose)
    ) {
        Row(horizontalArrangement = Arrangement.spacedBy(DS.Space.gap), verticalAlignment = Alignment.CenterVertically) {
            Column(
                Modifier
                    .weight(1f)
                    .clearAndSetSemantics {
                        contentDescription = "$artistName さんの作品。作者のページへ"
                        role = Role.Button
                    }
                    .clickable(
                        interactionSource = remember { MutableInteractionSource() },
                        indication = null,
                        role = Role.Button,
                        onClick = onArtist
                    ),
                verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)
            ) {
                Text("ARTIST", style = ImasTextRole.IMPRINT.style, color = DS.ink3)
                Row(horizontalArrangement = Arrangement.spacedBy(DS.Space.gapTight), verticalAlignment = Alignment.Bottom) {
                    Text(artistName, style = ImasType.heading(20.sp, FontWeight.ExtraBold), color = DS.ink, modifier = Modifier.weight(1f, fill = false))
                    Text("さんの作品", style = ImasType.text(15.sp), color = DS.ink2)
                    Icon(Icons.Filled.ChevronRight, null, tint = DS.ink3, modifier = Modifier.size(with(LocalDensity.current) { 16.sp.toDp() }))
                }
                if (date != null) Text(date, style = ImasTextRole.META.style, color = ImasTextRole.META.color)
            }
            if (onLike != null) ImasHeartButton(isOn = isLiked, count = likeCount, isBusy = isLikeBusy, onClick = onLike)
        }
        if (sourceTitle != null && onSource != null) {
            ImasButton(
                title = sourceTitle,
                onClick = onSource,
                icon = Icons.AutoMirrored.Filled.OpenInNew,
                role = ImasButtonRole.SECONDARY,
                size = ImasButtonSize.MEDIUM,
                fillsWidth = true
            )
        }
    }
}

// MARK: - 大きく見せる

/**
 * 作品 1 枚を大きく。ピンチで拡大 (1〜4 倍、離すと 1 倍未満は戻る)、拡大中は指で動かせる。
 * ダブルタップで [onDoubleTap] (♡) を呼び、♡ が浮いて消える (光らせない)。
 *
 * 1 本指のドラッグは、拡大していないあいだは奪わない (画面のスクロールのため)。
 *
 * @param aspect 縦 ÷ 横。
 */
@Composable
fun ImasZoomableImage(
    url: String?,
    aspect: Float,
    modifier: Modifier = Modifier,
    contentDescription: String = "ファンアート",
    onDoubleTap: (() -> Unit)? = null
) {
    var scale by remember { mutableFloatStateOf(1f) }
    var offset by remember { mutableStateOf(Offset.Zero) }
    var showsHeart by remember { mutableStateOf(false) }
    var pulse by remember { mutableIntStateOf(0) }
    val haptics = rememberImasHaptics()
    val heartScale by animateFloatAsState(if (showsHeart) 1f else 0.4f, tween(220), label = "fanartHeartScale")
    val heartAlpha by animateFloatAsState(if (showsHeart) 0.95f else 0f, tween(220), label = "fanartHeartAlpha")
    LaunchedEffect(pulse) {
        if (pulse > 0) {
            showsHeart = true
            delay(650)
            showsHeart = false
        }
    }
    val like = {
        onDoubleTap?.invoke()
        haptics.impactMedium()
        pulse++
    }
    Box(
        modifier
            .fillMaxWidth()
            .aspectRatio(1f / aspect.coerceIn(0.25f, 4f))
            .clipToBounds()
            .pointerInput(Unit) {
                awaitEachGesture {
                    awaitFirstDown(requireUnconsumed = false)
                    do {
                        val event = awaitPointerEvent(PointerEventPass.Main)
                        val multi = event.changes.count { it.pressed } >= 2
                        if (multi || scale > 1f) {
                            val zoom = event.calculateZoom()
                            val pan = event.calculatePan()
                            scale = (scale * zoom).coerceIn(0.8f, 4f)
                            val maxX = size.width * (scale - 1f) / 2f
                            val maxY = size.height * (scale - 1f) / 2f
                            offset = if (scale <= 1f) Offset.Zero
                            else Offset(
                                (offset.x + pan.x).coerceIn(-maxX, maxX),
                                (offset.y + pan.y).coerceIn(-maxY, maxY)
                            )
                            event.changes.forEach { if (it.positionChanged()) it.consume() }
                        }
                    } while (event.changes.any { it.pressed })
                    if (scale < 1f) {
                        scale = 1f
                        offset = Offset.Zero
                    }
                }
            }
            .pointerInput(like) { detectTapGestures(onDoubleTap = { like() }) }
            .clearAndSetSemantics {
                this.contentDescription = contentDescription
                role = Role.Image
                customActions = listOf(CustomAccessibilityAction("♡") { like(); true })
            }
    ) {
        SubcomposeAsyncImage(
            model = url,
            contentDescription = null,
            contentScale = ContentScale.Fit,
            modifier = Modifier
                .fillMaxSize()
                .graphicsLayer {
                    scaleX = scale
                    scaleY = scale
                    translationX = offset.x
                    translationY = offset.y
                },
            loading = { Box(Modifier.fillMaxSize().background(DS.surface2)) },
            error = { Box(Modifier.fillMaxSize().background(DS.surface2)) }
        )
        Icon(
            Icons.Filled.Favorite,
            contentDescription = null,
            tint = DS.pick,
            modifier = Modifier
                .align(Alignment.Center)
                .size(with(LocalDensity.current) { 84.sp.toDp() })
                .graphicsLayer { scaleX = heartScale; scaleY = heartScale; alpha = heartAlpha }
        )
    }
}

// MARK: - 段の進み

/**
 * 3 段ほどの手順の進み (① 絵 ― ② タグ ― ③ 確認)。今の段は墨の太字と下線、済んだ段は ✓、先の段は薄く。
 * 済んだ段は押すと戻れる ([onSelect])。
 */
@Composable
fun ImasStepIndicator(
    labels: List<String>,
    current: Int,
    modifier: Modifier = Modifier,
    onSelect: ((Int) -> Unit)? = null
) {
    Row(modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(DS.Space.gap), verticalAlignment = Alignment.CenterVertically) {
        labels.forEachIndexed { i, label ->
            if (i > 0) Box(Modifier.weight(1f).height(1.dp).background(DS.line))
            val color = when {
                i == current -> DS.ink
                i < current -> DS.ink2
                else -> DS.ink3
            }
            val underline = DS.ink
            val clickable = onSelect != null && i < current
            Row(
                Modifier
                    .clearAndSetSemantics {
                        contentDescription = "${i + 1} $label"
                        selected = i == current
                        if (clickable) role = Role.Button
                    }
                    .then(
                        if (clickable) Modifier.clickable(
                            interactionSource = remember { MutableInteractionSource() },
                            indication = null,
                            role = Role.Button,
                            onClick = { onSelect?.invoke(i) }
                        ) else Modifier
                    )
                    .drawBehind {
                        if (i == current) {
                            val w = 2.dp.toPx()
                            drawLine(underline, Offset(0f, size.height - w / 2), Offset(size.width, size.height - w / 2), w)
                        }
                    }
                    .padding(bottom = DS.Space.gapTight),
                horizontalArrangement = Arrangement.spacedBy(DS.Space.gapTight),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(if (i < current) "✓" else "${i + 1}", style = ImasNumeralSize.SMALL.style, color = color)
                Text(
                    label,
                    style = ImasType.text(15.sp, if (i == current) FontWeight.Bold else FontWeight.Normal),
                    color = color
                )
            }
        }
    }
}
