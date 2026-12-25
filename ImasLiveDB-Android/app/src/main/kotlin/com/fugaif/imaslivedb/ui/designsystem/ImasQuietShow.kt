package com.fugaif.imaslivedb.ui.designsystem

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Remove
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.filled.StarBorder
import androidx.compose.material.icons.filled.ThumbUp
import androidx.compose.material.icons.outlined.ThumbUp
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasType
import com.fugaif.imaslivedb.ui.theme.imasEnvTheme
import com.fugaif.imaslivedb.ui.theme.imasTheme
import com.fugaif.imaslivedb.ui.theme.rememberImasHaptics
import kotlinx.coroutines.delay

// 公演の画面 (公演とセトリを 1 つにまとめた画面) の部品。iOS `ImasQuietShow.swift` と対。
// docs/DESIGN_SYSTEM.md「公演の画面 (静かな一覧)」。
//
// この画面は読む時間が長いので、飾りを置かずに文字の大きさ・太さ・行間・余白だけで組む。
// 寸法は確定した見本 (2026-12-18) の値をそのまま持つ。色はアプリの配色 (`DS.*` とテーマの差し色)。
// 画面の側はここの部品を並べるだけにし、寸法を書かない。

/** 静かな一覧の寸法 (iOS `ImasQuiet`)。 */
object ImasQuiet {
    /** 頭 (パンくず・公演名・会場・日の切り替え・タブ) の左右。 */
    val headInset = 20.dp
    /** 面 (角の丸い囲み) の左右。 */
    val groupInset = 16.dp
    /** 面の外に置く文字 (見出し・補足) の左右。 */
    val captionInset = 32.dp
    /** 面の角。 */
    val groupRadius = 14.dp
    /** 行の左右。 */
    val cellInset = 16.dp
    /** 細い線。 */
    val hairline = 0.5.dp
    /** セトリの行の線が始まる位置 (曲順とジャケットの右)。 */
    val songDividerInset = 90.dp
    /** 頭の上 (バーの下からパンくずまで)。 */
    val headTop = 14.dp
    /** パンくずと公演名の間。 */
    val titleTop = 6.dp
    /** 公演名と会場の行の間。 */
    val metaTop = 4.dp
    /** 会場の行と日の切り替えの間。 */
    val daysTop = 14.dp
    /** 日の切り替えとタブの間。 */
    val tabsTop = 24.dp
    /** タブと最初の面の間・見出しと面の間。 */
    val groupTop = 20.dp
    /** 見た記録の面の上。 */
    val recordTop = 18.dp
    /** 面と次の見出しの間。 */
    val sectionTop = 26.dp
    /** 見出しとセトリの面の間・面と補足の間。 */
    val captionGap = 8.dp
    /** 画面の最後の余白。 */
    val tail = 32.dp
    /** 面の端から引く線 (字下げなし)。 */
    val noInset = 0.dp
    /** セトリの行のジャケット。 */
    val artwork = 48.dp
}

/** 静かな一覧の文字 (大きさ・太さ・行の高さ)。数字は幅を揃える。 */
private fun quietStyle(size: Int, weight: FontWeight = FontWeight.Normal, lineHeight: Int? = null): TextStyle {
    val base = ImasType.text(size.sp, weight).copy(fontFeatureSettings = "tnum")
    return if (lineHeight != null) base.copy(lineHeight = lineHeight.sp) else base
}

@Composable
private fun QuietText(
    text: String,
    size: Int,
    modifier: Modifier = Modifier,
    weight: FontWeight = FontWeight.Normal,
    lineHeight: Int? = null,
    color: Color = DS.ink,
    maxLines: Int = Int.MAX_VALUE
) {
    Text(
        text = text,
        modifier = modifier,
        style = quietStyle(size, weight, lineHeight),
        color = color,
        maxLines = maxLines,
        overflow = TextOverflow.Ellipsis
    )
}

/**
 * 面を一覧の行に分けて 1 つの囲みに見せる (先頭の行だけ上、最後の行だけ下の角を丸める)。
 * 長い囲みを 1 つの行に入れると、行ごとの長押しや遅延読み込みが囲み全体に掛かる。
 */
fun Modifier.imasQuietSegment(isFirst: Boolean, isLast: Boolean): Modifier =
    this.then(
        Modifier
            .fillMaxWidth()
            .padding(horizontal = ImasQuiet.groupInset)
            .clip(
                RoundedCornerShape(
                    topStart = if (isFirst) ImasQuiet.groupRadius else 0.dp,
                    topEnd = if (isFirst) ImasQuiet.groupRadius else 0.dp,
                    bottomStart = if (isLast) ImasQuiet.groupRadius else 0.dp,
                    bottomEnd = if (isLast) ImasQuiet.groupRadius else 0.dp
                )
            )
    )

/** 面の地 ([imasQuietSegment] の内側に塗る)。 */
@Composable
fun ImasQuietSegment(
    isFirst: Boolean,
    isLast: Boolean,
    modifier: Modifier = Modifier,
    /** 行の頭に引く細い線の始まる位置。null なら線を引かない。 */
    dividerInset: Dp? = null,
    content: @Composable () -> Unit
) {
    Box(modifier.imasQuietSegment(isFirst, isLast).background(DS.surface).imasQuietDivider(dividerInset)) { content() }
}

/** 行の頭に細い線を引く (面の中の区切り)。`leading` は線の始まる位置。null なら引かない。 */
@Composable
fun Modifier.imasQuietDivider(leading: Dp? = 0.dp): Modifier {
    if (leading == null) return this
    val color = DS.sep
    return drawWithContent {
        drawContent()
        drawLine(
            color,
            Offset(leading.toPx(), ImasQuiet.hairline.toPx() / 2),
            Offset(size.width, ImasQuiet.hairline.toPx() / 2),
            strokeWidth = ImasQuiet.hairline.toPx()
        )
    }
}

// MARK: - 頭

/** パンくずの 1 段。 */
class ImasQuietCrumb(val id: String, val label: String, val onClick: () -> Unit)

/** パンくず (ブランド › ツアー)。押すと上の階層へ。 */
@Composable
fun ImasQuietBreadcrumb(crumbs: List<ImasQuietCrumb>, modifier: Modifier = Modifier) {
    Row(
        modifier.fillMaxWidth().semantics { contentDescription = L10n.Design.breadcrumbA11y.text() },
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(4.dp)
    ) {
        crumbs.forEachIndexed { index, crumb ->
            if (index > 0) {
                Icon(
                    Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = null,
                    tint = DS.ink3, modifier = Modifier.size(12.dp)
                )
            }
            Text(
                text = buildAnnotatedString {
                    withStyle(SpanStyle(textDecoration = TextDecoration.Underline)) { append(crumb.label) }
                },
                style = quietStyle(13, lineHeight = 18),
                color = DS.ink2,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier
                    .weight(1f, fill = false)
                    .clickable(
                        interactionSource = remember { MutableInteractionSource() },
                        indication = null, role = Role.Button, onClick = crumb.onClick
                    )
            )
        }
    }
}

/** 公演名とお気に入りの星。 */
@Composable
fun ImasQuietTitle(title: String, isFavorite: Boolean, onToggleFavorite: () -> Unit, modifier: Modifier = Modifier) {
    val haptics = rememberImasHaptics()
    Row(modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        QuietText(title, 26, Modifier.weight(1f), FontWeight.Bold, lineHeight = 32)
        Box(
            Modifier
                .size(36.dp)
                .clip(CircleShape)
                .background(DS.fill)
                .clickable(role = Role.Button, onClickLabel = if (isFavorite) L10n.Design.favoriteOffA11y.resolve() else L10n.Design.favoriteOnA11y.resolve()) {
                    haptics.selection()
                    onToggleFavorite()
                },
            contentAlignment = Alignment.Center
        ) {
            Icon(
                if (isFavorite) Icons.Filled.Star else Icons.Filled.StarBorder,
                contentDescription = if (isFavorite) L10n.Design.favoriteOffA11y.resolve() else L10n.Design.favoriteOnA11y.resolve(),
                tint = if (isFavorite) DS.favorite else DS.ink2,
                modifier = Modifier.size(20.dp)
            )
        }
    }
}

/** 公演名の下の 1 行 (会場)。 */
@Composable
fun ImasQuietMeta(text: String, modifier: Modifier = Modifier) {
    QuietText(text, 13, modifier.fillMaxWidth(), lineHeight = 18, color = DS.ink2)
}

/** 日の切り替えの 1 つ。 */
data class ImasQuietDay(val id: String, val label: String, val date: String)

/** 日の切り替え (DAY1 11/7（土）｜DAY2 11/8（日）)。多い催しは横に送る。 */
@Composable
fun ImasQuietDays(items: List<ImasQuietDay>, selection: String, onSelect: (String) -> Unit, modifier: Modifier = Modifier) {
    val haptics = rememberImasHaptics()
    Row(modifier.fillMaxWidth().horizontalScroll(rememberScrollState()).padding(horizontal = ImasQuiet.headInset)) {
        Row(Modifier.clip(RoundedCornerShape(9.dp)).background(DS.fill).padding(2.dp)) {
            items.forEach { item ->
                val on = item.id == selection
                Row(
                    Modifier
                        .then(if (on) Modifier.shadow(1.dp, RoundedCornerShape(7.dp)) else Modifier)
                        .clip(RoundedCornerShape(7.dp))
                        .background(if (on) DS.surface else Color.Transparent)
                        .clickable(
                            interactionSource = remember { MutableInteractionSource() },
                            indication = null, role = Role.Tab
                        ) {
                            if (!on) haptics.selection()
                            onSelect(item.id)
                        }
                        .semantics { selected = on }
                        .padding(horizontal = 16.dp, vertical = 5.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    QuietText(item.label, 13, Modifier.alignByBaseline(), FontWeight.SemiBold, color = if (on) DS.ink else DS.ink2, maxLines = 1)
                    if (item.date.isNotEmpty()) {
                        QuietText(item.date, 11, Modifier.alignByBaseline(), FontWeight.Medium, color = if (on) DS.ink2 else DS.ink3, maxLines = 1)
                    }
                }
            }
        }
    }
}

/** タブ (セットリスト｜出演｜公演情報｜参加レポ)。下に細い線、選んでいるものに太い線。 */
@Composable
fun ImasQuietTabs(labels: List<String>, selection: Int, onSelect: (Int) -> Unit, modifier: Modifier = Modifier) {
    val haptics = rememberImasHaptics()
    val sep = DS.sep
    val ink = DS.ink
    Row(
        modifier
            .fillMaxWidth()
            .padding(horizontal = ImasQuiet.headInset)
            .drawWithContent {
                drawContent()
                val y = size.height - ImasQuiet.hairline.toPx() / 2
                drawLine(sep, Offset(0f, y), Offset(size.width, y), strokeWidth = ImasQuiet.hairline.toPx())
            },
        horizontalArrangement = Arrangement.spacedBy(20.dp),
        verticalAlignment = Alignment.Bottom
    ) {
        labels.forEachIndexed { index, label ->
            val on = index == selection
            Text(
                text = label,
                style = quietStyle(15, FontWeight.SemiBold),
                color = if (on) DS.ink else DS.ink3,
                maxLines = 1,
                softWrap = false,
                modifier = Modifier
                    .clickable(
                        interactionSource = remember { MutableInteractionSource() },
                        indication = null, role = Role.Tab
                    ) {
                        if (!on) haptics.selection()
                        onSelect(index)
                    }
                    .semantics { selected = on }
                    .drawWithContent {
                        drawContent()
                        if (on) {
                            val y = size.height - 1.dp.toPx()
                            drawLine(ink, Offset(0f, y), Offset(size.width, y), strokeWidth = 2.dp.toPx())
                        }
                    }
                    .padding(bottom = 10.dp)
            )
        }
    }
}

// MARK: - 見出し・補足

/**
 * 面の上の見出し。右に小さな添え書き (件数・合計・ひとこと) か、入口 (`1曲ずつ見る ›`)。
 * 両方渡したら入口が優先。
 */
@Composable
fun ImasQuietSectionHeader(
    title: String,
    modifier: Modifier = Modifier,
    trailing: String? = null,
    actionTitle: String? = null,
    onAction: (() -> Unit)? = null
) {
    val accent = imasEnvTheme.accent
    Row(
        modifier.fillMaxWidth().padding(horizontal = ImasQuiet.captionInset),
        horizontalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        QuietText(title, 13, Modifier.alignByBaseline().semantics { heading() }, FontWeight.SemiBold, color = DS.ink2)
        Spacer(Modifier.weight(1f))
        if (actionTitle != null && onAction != null) {
            Row(
                Modifier.alignByBaseline().clickable(
                    interactionSource = remember { MutableInteractionSource() },
                    indication = null, role = Role.Button, onClick = onAction
                ),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(2.dp)
            ) {
                QuietText(actionTitle, 14, weight = FontWeight.Medium, color = accent, maxLines = 1)
                Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = null, tint = accent, modifier = Modifier.size(14.dp))
            }
        } else if (trailing != null) {
            QuietText(trailing, 12, Modifier.alignByBaseline(), color = DS.ink3, maxLines = 1)
        }
    }
}

/** 面の下の補足の 1 行。 */
@Composable
fun ImasQuietFootnote(text: String, modifier: Modifier = Modifier) {
    QuietText(text, 12, modifier.fillMaxWidth().padding(horizontal = ImasQuiet.captionInset), lineHeight = 17, color = DS.ink3)
}

/** 中身を 1 つの面に入れる。 */
@Composable
fun ImasQuietGroup(modifier: Modifier = Modifier, content: @Composable ColumnScope.() -> Unit) {
    Column(modifier.imasQuietSegment(isFirst = true, isLast = true).background(DS.surface), content = content)
}

// MARK: - セトリの行

/** セトリの行の 3 行目に並べる印 1 つ (`初披露` `初回収` `7か月ぶり`)。強い印は差し色の太字、ほかは薄く。 */
data class ImasQuietSongMark(val text: String, val isStrong: Boolean = false)

/**
 * セトリの 1 行: 曲順・ジャケット・曲名・歌唱者・Good の数。
 *
 * 詳しい行 ([isDetailed]。案A) は同じ行に 3 つ足す: 曲名の右の添え書き ([titleNote])・歌唱者の末尾に薄く続ける
 * `・オリメン` ([note])・3 行目の印 ([marks])。上揃えにし、歌唱者は 1 行で省略、担当は左の細い帯で示す。
 *
 * @param isPick 担当が歌う行 (普通の行は曲順を差し色に、詳しい行は左に細い帯を置く)。
 * @param performers 歌唱者 (`ゆめぱしー（倉本千奈・篠澤広）` / `全員（13人）`)。
 * @param note 歌唱者の後ろに薄く続ける言葉 (普通の行は備考 `Piano ver.`、詳しい行は `オリメン`)。
 * @param showsLike Good を出すか (公演が決まっている行だけ)。
 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun ImasQuietSongRow(
    number: String,
    title: String,
    performers: String,
    onSelect: () -> Unit,
    onLike: () -> Unit,
    modifier: Modifier = Modifier,
    isPick: Boolean = false,
    titleNote: String? = null,
    note: String? = null,
    marks: List<ImasQuietSongMark> = emptyList(),
    isDetailed: Boolean = false,
    likeCount: Int = 0,
    isLiked: Boolean = false,
    likeBusy: Boolean = false,
    showsLike: Boolean = true,
    onLongPress: (() -> Unit)? = null,
    artwork: @Composable () -> Unit
) {
    val accent = imasEnvTheme.accent
    val haptics = rememberImasHaptics()
    // 曲順を差し色にするか (詳しい行は帯で示すので曲順は変えない)。
    val tintsNumber = isPick && !isDetailed
    val pick = DS.pick
    val vertical = if (isDetailed) 12.dp else 10.dp
    Row(
        modifier
            .fillMaxWidth()
            .drawWithContent {
                drawContent()
                // 担当が歌う行の印 (詳しい行だけ)。左の端に細い帯 (右側の角だけ丸める)。
                if (isPick && isDetailed) {
                    val inset = 12.dp.toPx()
                    val radius = androidx.compose.ui.geometry.CornerRadius(2.dp.toPx())
                    val band = androidx.compose.ui.graphics.Path().apply {
                        addRoundRect(
                            androidx.compose.ui.geometry.RoundRect(
                                left = 0f, top = inset, right = 3.dp.toPx(), bottom = size.height - inset,
                                topRightCornerRadius = radius, bottomRightCornerRadius = radius
                            )
                        )
                    }
                    drawPath(band, pick)
                }
            }
            .padding(start = 8.dp, end = 14.dp, top = vertical, bottom = vertical),
        verticalAlignment = if (isDetailed) Alignment.Top else Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Text(
            text = number,
            style = quietStyle(13, if (tintsNumber) FontWeight.SemiBold else FontWeight.Normal),
            color = if (tintsNumber) accent else DS.ink3,
            textAlign = androidx.compose.ui.text.style.TextAlign.End,
            modifier = Modifier.width(22.dp).padding(top = if (isDetailed) 2.dp else 0.dp)
        )
        artwork()
        Column(
            Modifier
                .weight(1f)
                .combinedClickable(
                    interactionSource = remember { MutableInteractionSource() },
                    indication = null, role = Role.Button, onClick = onSelect, onLongClick = onLongPress
                ),
            verticalArrangement = Arrangement.spacedBy(2.dp)
        ) {
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                // 曲名を先に取り (重みの無い子が先に測られる)、添え書きは残りの幅で省略する。
                QuietText(title, 16, Modifier.alignByBaseline(), FontWeight.SemiBold, lineHeight = 21, maxLines = 1)
                if (!titleNote.isNullOrEmpty()) {
                    QuietText(titleNote, 12, Modifier.alignByBaseline().weight(1f, fill = false), color = DS.ink3, maxLines = 1)
                }
            }
            if (performers.isNotEmpty() || !note.isNullOrEmpty()) {
                val ink2 = DS.ink2
                val ink3 = DS.ink3
                Text(
                    text = buildAnnotatedString {
                        withStyle(SpanStyle(color = ink2)) { append(performers) }
                        if (!note.isNullOrEmpty()) {
                            withStyle(SpanStyle(color = ink3)) { append(if (performers.isEmpty()) note else "・$note") }
                        }
                    },
                    style = quietStyle(13, lineHeight = 18),
                    maxLines = if (isDetailed) 1 else 2,
                    overflow = TextOverflow.Ellipsis
                )
            }
            if (marks.isNotEmpty()) {
                Row(Modifier.padding(top = 1.dp), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    marks.forEach { mark ->
                        QuietText(
                            mark.text, 12, Modifier.alignByBaseline(),
                            weight = if (mark.isStrong) FontWeight.SemiBold else FontWeight.Normal,
                            lineHeight = 16, color = if (mark.isStrong) accent else DS.ink3, maxLines = 1
                        )
                    }
                }
            }
        }
        if (showsLike) {
            val likeLabel = if (isLiked) L10n.Design.goodOffA11y.resolve() else L10n.Design.goodOnA11y.resolve()
            Column(
                Modifier
                    .size(width = 34.dp, height = 48.dp)
                    .clickable(
                        enabled = !likeBusy,
                        interactionSource = remember { MutableInteractionSource() },
                        indication = null, role = Role.Button, onClickLabel = likeLabel
                    ) {
                        haptics.impactLight()
                        onLike()
                    }
                    .semantics { stateDescription = "$likeCount" },
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(2.dp, Alignment.CenterVertically)
            ) {
                val tint = if (isLiked) DS.pick else DS.ink3
                Icon(
                    if (isLiked) Icons.Filled.ThumbUp else Icons.Outlined.ThumbUp,
                    contentDescription = likeLabel, tint = tint, modifier = Modifier.size(17.dp)
                )
                QuietText("$likeCount", 12, color = tint, maxLines = 1)
            }
        }
    }
}

/**
 * セトリの「シンプル表示」1 行 (iOS `SetlistSimpleRowView`)。公式のセトリ画像と同じ **番号・曲名・演者名だけ**に
 * 絞り、1 枚のスクリーンショットに収める。曲名をブランド色で出すので、色だけで所属が読み取れる。
 */
@Composable
fun ImasQuietSimpleSongRow(
    number: Int,
    title: String,
    performerLabel: String,
    brandHex: String?,
    onClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    val titleColor = brandHex?.let { imasTheme(it, null).accent } ?: DS.ink
    Row(
        modifier
            .fillMaxWidth()
            .clickable(role = Role.Button, onClick = onClick)
            .padding(horizontal = 12.dp, vertical = 7.dp),
        horizontalArrangement = Arrangement.spacedBy(10.dp),
        verticalAlignment = Alignment.Top
    ) {
        // 番号は幅を固定して曲名の頭を揃える (二桁で桁が動くと読みにくい)。
        Text(
            text = number.toString().padStart(2, '0'),
            style = ImasType.mono(12.sp, FontWeight.Normal),
            color = DS.ink3,
            textAlign = androidx.compose.ui.text.style.TextAlign.End,
            modifier = Modifier.width(22.dp).padding(top = 2.dp)
        )
        Column(Modifier.weight(1f)) {
            QuietText(title, 15, weight = FontWeight.SemiBold, color = titleColor, maxLines = 2)
            // 公式のセトリ画像に倣って ♪ を頭に置く。演者を横に並べると長い名前で曲名が潰れるので下段に置く。
            if (performerLabel.isNotEmpty()) QuietText("♪ $performerLabel", 11, color = DS.ink2, maxLines = 2)
        }
    }
}

// MARK: - 参加レポ

/** 「このライブを見ましたか？」と 2 つの答え。 */
@Composable
fun ImasQuietAsk(question: String, first: String, second: String, onFirst: () -> Unit, onSecond: () -> Unit, modifier: Modifier = Modifier) {
    val accent = imasEnvTheme.accent
    Column(
        modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, top = 18.dp, bottom = 16.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        QuietText(question, 15, weight = FontWeight.SemiBold)
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            listOf(first to onFirst, second to onSecond).forEach { (label, action) ->
                Box(
                    Modifier
                        .weight(1f)
                        .height(44.dp)
                        .clip(RoundedCornerShape(10.dp))
                        .background(DS.fill)
                        .clickable(role = Role.Button, onClick = action),
                    contentAlignment = Alignment.Center
                ) {
                    QuietText(label, 15, weight = FontWeight.SemiBold, color = accent, maxLines = 1)
                }
            }
        }
    }
}

/** 「変更」のメニューの 1 項目。 */
class ImasQuietMenuItem(val title: String, val icon: ImageVector? = null, val isDestructive: Boolean = false, val onClick: () -> Unit)

/** 見た記録の行: 済みの印・記録の言葉・座席・「変更」。 */
@Composable
fun ImasQuietRecordCell(
    title: String,
    actionTitle: String,
    menu: List<ImasQuietMenuItem>,
    modifier: Modifier = Modifier,
    subtitle: String? = null
) {
    val theme = imasEnvTheme
    var open by remember { mutableStateOf(false) }
    Row(
        modifier.fillMaxWidth().padding(horizontal = ImasQuiet.cellInset, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Box(Modifier.size(28.dp).clip(CircleShape).background(theme.accent), contentAlignment = Alignment.Center) {
            Icon(Icons.Filled.Check, contentDescription = null, tint = theme.onAccent, modifier = Modifier.size(16.dp))
        }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            QuietText(title, 15, weight = FontWeight.SemiBold)
            if (!subtitle.isNullOrEmpty()) QuietText(subtitle, 13, color = DS.ink2)
        }
        Box {
            Box(
                Modifier
                    .defaultMinSize(minHeight = 36.dp)
                    .clickable(
                        interactionSource = remember { MutableInteractionSource() },
                        indication = null, role = Role.Button
                    ) { open = true },
                contentAlignment = Alignment.Center
            ) {
                QuietText(actionTitle, 15, color = theme.accent, maxLines = 1)
            }
            DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
                menu.forEach { item ->
                    val color = if (item.isDestructive) DS.danger else DS.ink
                    DropdownMenuItem(
                        text = { Text(item.title, color = color) },
                        leadingIcon = item.icon?.let { icon -> { Icon(icon, contentDescription = null, tint = color) } },
                        onClick = { open = false; item.onClick() }
                    )
                }
            }
        }
    }
}

/** 押して先へ進む行 (記号・言葉・右向きの印)。 */
@Composable
fun ImasQuietNavCell(title: String, onClick: () -> Unit, modifier: Modifier = Modifier, icon: ImageVector? = null) {
    Row(
        modifier
            .fillMaxWidth()
            .clickable(role = Role.Button, onClick = onClick)
            .heightIn(min = 44.dp)
            .padding(horizontal = ImasQuiet.cellInset),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        if (icon != null) Icon(icon, contentDescription = null, tint = DS.ink2, modifier = Modifier.size(18.dp))
        QuietText(title, 15, Modifier.weight(1f))
        Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = null, tint = DS.ink3, modifier = Modifier.size(16.dp))
    }
}

/** 面の最後の「すべて見る ›」「直す ›」(差し色の言葉と右向きの印)。 */
@Composable
fun ImasQuietMoreCell(title: String, onClick: () -> Unit, modifier: Modifier = Modifier) {
    val accent = imasEnvTheme.accent
    Row(
        modifier
            .fillMaxWidth()
            .clickable(role = Role.Button, onClick = onClick)
            .padding(horizontal = ImasQuiet.cellInset, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        QuietText(title, 15, Modifier.weight(1f), color = accent)
        Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = null, tint = accent, modifier = Modifier.size(16.dp))
    }
}

/**
 * 曲ごとの本数の行: 曲順・曲名・−／数／＋。0 本の行は数字を薄くする。
 *
 * @param rgb 本数の色 (折った棒の色。`0xRRGGBB`)。
 * @param isAtMax 上限に届いているか (＋ を止める)。
 * @param onLongPress 長押し (色ごとに直す)。
 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun ImasQuietStepperRow(
    number: String,
    title: String,
    count: Int,
    rgb: UInt,
    onMinus: () -> Unit,
    onPlus: () -> Unit,
    modifier: Modifier = Modifier,
    isAtMax: Boolean = false,
    onLongPress: (() -> Unit)? = null
) {
    val tint = Color(0xFF000000 or rgb.toLong())
    Row(
        modifier
            .fillMaxWidth()
            .heightIn(min = 48.dp)
            .padding(start = 16.dp, end = 12.dp)
            .semantics { stateDescription = L10n.Design.penlightCountA11y(count = count).text() },
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        Text(
            number, style = quietStyle(13), color = DS.ink3,
            textAlign = androidx.compose.ui.text.style.TextAlign.End, modifier = Modifier.width(22.dp)
        )
        QuietText(title, 15, Modifier.weight(1f), maxLines = 1)
        Row(
            Modifier.height(32.dp).clip(RoundedCornerShape(9.dp)).background(DS.fill),
            verticalAlignment = Alignment.CenterVertically
        ) {
            @Composable
            fun step(icon: ImageVector, label: String, enabled: Boolean, dimmed: Boolean, action: () -> Unit) {
                Box(
                    Modifier
                        .size(width = 36.dp, height = 32.dp)
                        .combinedClickable(
                            enabled = enabled, role = Role.Button, onClickLabel = label,
                            onClick = action, onLongClick = onLongPress
                        ),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(
                        icon, contentDescription = label,
                        tint = if (dimmed) DS.ink3.copy(alpha = 0.5f) else DS.ink, modifier = Modifier.size(15.dp)
                    )
                }
            }
            step(Icons.Filled.Remove, L10n.Design.penlightMinusA11y(title = title).resolve(), enabled = count > 0, dimmed = count == 0, action = onMinus)
            Text(
                "$count", style = quietStyle(15, FontWeight.SemiBold), color = if (count == 0) DS.ink3 else tint,
                textAlign = androidx.compose.ui.text.style.TextAlign.Center, modifier = Modifier.widthIn(min = 24.dp)
            )
            step(Icons.Filled.Add, L10n.Design.penlightPlusA11y(title = title).resolve(), enabled = !isAtMax, dimmed = isAtMax, action = onPlus)
        }
    }
}

/** 参戦レポのカード: 題・本文の冒頭 2 行・名前と日付と ♥。 */
@Composable
fun ImasQuietNoteCard(title: String, meta: String, modifier: Modifier = Modifier, preview: String? = null) {
    Column(
        modifier.fillMaxWidth().padding(horizontal = ImasQuiet.cellInset, vertical = 12.dp),
        verticalArrangement = Arrangement.spacedBy(3.dp)
    ) {
        QuietText(title, 15, weight = FontWeight.SemiBold, lineHeight = 20, maxLines = 2)
        if (!preview.isNullOrEmpty()) QuietText(preview, 13, lineHeight = 19, color = DS.ink2, maxLines = 2)
        QuietText(meta, 12, color = DS.ink3, maxLines = 1)
    }
}

// MARK: - 座席を聞くシート

/** 下から出る小さなシート: 見出しとキャンセル・座席の欄・補足・「記録する」。 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ImasQuietSeatSheet(
    title: String,
    cancelTitle: String,
    fieldLabel: String,
    help: String,
    submitTitle: String,
    seat: String,
    onSeatChange: (String) -> Unit,
    onCancel: () -> Unit,
    onSubmit: () -> Unit
) {
    val theme = imasEnvTheme
    val focus = remember { FocusRequester() }
    ModalBottomSheet(
        onDismissRequest = onCancel,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = DS.surface,
        shape = RoundedCornerShape(topStart = ImasQuiet.groupRadius, topEnd = ImasQuiet.groupRadius)
    ) {
        Column(Modifier.fillMaxWidth().padding(start = 20.dp, end = 20.dp, bottom = 24.dp)) {
            Row(Modifier.fillMaxWidth().height(36.dp), verticalAlignment = Alignment.CenterVertically) {
                QuietText(title, 17, Modifier.weight(1f), FontWeight.SemiBold)
                Box(
                    Modifier
                        .defaultMinSize(minHeight = 36.dp)
                        .clickable(
                            interactionSource = remember { MutableInteractionSource() },
                            indication = null, role = Role.Button, onClick = onCancel
                        ),
                    contentAlignment = Alignment.Center
                ) { QuietText(cancelTitle, 15, color = DS.ink2) }
            }
            QuietText(
                fieldLabel, 13, Modifier.padding(start = 4.dp, end = 4.dp, top = 20.dp, bottom = 6.dp),
                FontWeight.SemiBold, color = DS.ink2
            )
            BasicTextField(
                value = seat,
                onValueChange = onSeatChange,
                singleLine = true,
                textStyle = quietStyle(16).copy(color = DS.ink),
                cursorBrush = SolidColor(theme.accent),
                keyboardOptions = KeyboardOptions(imeAction = ImeAction.Done),
                keyboardActions = KeyboardActions(onDone = { onSubmit() }),
                modifier = Modifier
                    .fillMaxWidth()
                    .height(46.dp)
                    .clip(RoundedCornerShape(10.dp))
                    .background(DS.fill)
                    .focusRequester(focus)
                    .semantics { contentDescription = fieldLabel },
                decorationBox = { inner ->
                    Box(Modifier.padding(horizontal = 14.dp), contentAlignment = Alignment.CenterStart) { inner() }
                }
            )
            QuietText(help, 12, Modifier.padding(start = 4.dp, end = 4.dp, top = 6.dp), color = DS.ink3)
            Box(
                Modifier
                    .padding(top = 24.dp)
                    .fillMaxWidth()
                    .height(50.dp)
                    .clip(RoundedCornerShape(12.dp))
                    .background(theme.accent)
                    .clickable(role = Role.Button, onClick = onSubmit),
                contentAlignment = Alignment.Center
            ) {
                QuietText(submitTitle, 16, weight = FontWeight.SemiBold, color = theme.onAccent)
            }
        }
    }
    // シートが出きってからキーボードを出す (出る途中に当てると当たらない)。
    LaunchedEffect(Unit) {
        delay(450)
        runCatching { focus.requestFocus() }
    }
}
