package com.fugaif.imaslivedb.ui.designsystem

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.wrapContentHeight
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.sizeIn
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material.icons.filled.ManageAccounts
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.outlined.ErrorOutline
import androidx.compose.material.icons.outlined.FavoriteBorder
import androidx.compose.material.icons.outlined.ThumbDown
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.OffsetMapping
import androidx.compose.ui.text.input.TransformedText
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.ui.text.style.TextOverflow
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasNumeralSize
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.ui.theme.imasRowPress
import com.fugaif.imaslivedb.ui.theme.rememberImasHaptics

// =============================================================================
// コメント (公開コメント) の部品 (docs/DESIGN_SYSTEM.md §6.22)。iOS `Community/ImasComment.swift` の移植。
//
// ImasCommentRow           コメント 1 件。行頭の帯 = 投票先の色、名前・投票先の札・相対時刻、本文、右下に ♥ と数。
//                          ♥ はタップ (行のダブルタップでも付く) で手応えを返す。長押しのコピーは付けない。
// ImasCommentCollapsedRow  畳んだコメント (「通報が多いため隠しています　表示」「非表示にしたコメント　戻す」)。
// ImasCommentEntry         書く入口 (✎ + 「◯◯ に入れた理由をコメント」)。書けないときは理由だけを灰で出す。
// ImasCommentField         書く欄。字数 (22/140) と、断られた語に朱の下線を引く。
// ImasCommentSheet / ImasCommentSegment  コメントの紙 (切り取り線で区切る) とその 1 行ぶん。
// =============================================================================

// MARK: - 1 件

/**
 * コメント 1 件 (iOS `ImasCommentRow`)。
 *
 * @param entityName 投票先の名前 (札)。順位を伏せるお題の開催中は null (札を出さない)。
 * @param seed 帯の色の手がかり (実体の色 hex)。[brand] もなければ墨。
 * @param badge 名前の横の札 (自分の確認中など)。
 * @param canLike ♥ を押せるか。押せないときは数だけ出す。
 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun ImasCommentRow(
    author: String,
    time: String,
    text: String,
    likeCount: Int,
    modifier: Modifier = Modifier,
    entityName: String? = null,
    seed: String? = null,
    brand: String? = null,
    badge: String? = null,
    liked: Boolean = false,
    canLike: Boolean = false,
    onLike: () -> Unit = {},
    // Bad ボタン (♥ の左)。null なら出さない (自分のコメント・押せないとき)。
    onBad: (() -> Unit)? = null,
    badLabel: String = "Bad",
    badAccessibilityLabel: String = "Bad"
) {
    val haptics = rememberImasHaptics()
    var lastLiked by remember { mutableStateOf(liked) }
    LaunchedEffect(liked) {
        if (liked != lastLiked) {
            lastLiked = liked
            haptics.impactLight()
        }
    }
    val unlike = L10n.Design.likeRemoveA11y.resolve()
    val like = L10n.Design.likeAddA11y.resolve()
    Row(
        modifier
            .fillMaxWidth()
            .height(IntrinsicSize.Min)
            .pointerInput(canLike, liked) {
                detectTapGestures(onDoubleTap = { if (canLike && !liked) onLike() })
            }
            .semantics(mergeDescendants = true) {
                customActions = listOf(CustomAccessibilityAction(if (liked) unlike else like) { if (canLike) onLike(); canLike })
            }
            .padding(horizontal = DS.Space.rowH, vertical = DS.Space.rowVCompact),
        horizontalArrangement = Arrangement.spacedBy(DS.Space.rowGap)
    ) {
        if (seed == null && brand == null) {
            Box(
                Modifier
                    .width(DS.Size.leadBar)
                    .fillMaxHeight()
                    .background(DS.ink, RoundedCornerShape(DS.Size.leadBar / 2))
                    .clearAndSetSemantics { }
            )
        } else {
            ImasLeadBar(seedHex = seed, brandId = brand, height = null)
        }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)) {
            FlowRow(
                horizontalArrangement = Arrangement.spacedBy(DS.Space.gap),
                verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)
            ) {
                Text(author, style = ImasTextRole.ROW_TITLE.style, color = ImasTextRole.ROW_TITLE.color, maxLines = 1, overflow = TextOverflow.Ellipsis)
                if (entityName != null) ImasBadge(text = entityName, kind = ImasBadgeKind.NEUTRAL)
                Text(time, style = ImasTextRole.META.style, color = ImasTextRole.META.color)
                if (badge != null) ImasBadge(text = badge, kind = ImasBadgeKind.ATTENTION)
            }
            Text(text, style = ImasTextRole.VALUE.style, color = DS.ink, modifier = Modifier.fillMaxWidth())
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(DS.Space.gap, Alignment.End)) {
                if (onBad != null) CommentBadButton(label = badLabel, description = badAccessibilityLabel, onClick = onBad)
                CommentLikeButton(liked = liked, count = likeCount, enabled = canLike, onClick = onLike)
            }
        }
    }
}

/** お題の Bad と同じ親指の記号と字。押すと畳まれるので、付けた状態の見た目は持たない。 */
@Composable
private fun CommentBadButton(label: String, description: String, onClick: () -> Unit) {
    val icon = with(LocalDensity.current) { 16.sp.toDp() }
    Row(
        Modifier
            .sizeIn(minWidth = DS.Size.touch, minHeight = DS.Size.chip)
            .clearAndSetSemantics {
                contentDescription = description
                role = Role.Button
            }
            .clickable(
                interactionSource = remember { MutableInteractionSource() },
                indication = null,
                role = Role.Button,
                onClick = onClick
            ),
        horizontalArrangement = Arrangement.spacedBy(DS.Space.gapTight, Alignment.End),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Icon(Icons.Outlined.ThumbDown, contentDescription = null, tint = DS.ink3, modifier = Modifier.size(icon))
        Text(label, style = ImasTextRole.CHIP.style, color = DS.ink3)
    }
}

/** 行の真下に開く欄の×と✓ (iOS `ImasCommentField.Actions`)。 */
data class ImasCommentFieldActions(
    val canSend: Boolean,
    val isSending: Boolean = false,
    val onClose: () -> Unit,
    val onSend: () -> Unit
)

/** ♥ と数。押せる所は最小の大きさ (touch) を確保する。 */
@Composable
private fun CommentLikeButton(liked: Boolean, count: Int, enabled: Boolean, onClick: () -> Unit) {
    val icon = with(LocalDensity.current) { 16.sp.toDp() }
    Row(
        Modifier
            .sizeIn(minWidth = DS.Size.touch, minHeight = DS.Size.chip)
            .clearAndSetSemantics {
                contentDescription = if (liked) L10n.Design.likeRemoveCountA11y(number = count).text() else "♥ $count"
                role = Role.Button
            }
            .clickable(
                interactionSource = remember { MutableInteractionSource() },
                indication = null,
                enabled = enabled,
                role = Role.Button,
                onClick = onClick
            ),
        horizontalArrangement = Arrangement.spacedBy(DS.Space.gapTight, Alignment.End),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Icon(
            if (liked) Icons.Filled.Favorite else Icons.Outlined.FavoriteBorder,
            contentDescription = null,
            tint = if (liked) DS.pick else DS.ink3,
            modifier = Modifier.size(icon)
        )
        ImasMetric(value = "$count", size = ImasNumeralSize.SMALL, emphasized = count > 0)
    }
}

// MARK: - 畳んだ 1 件

/** 畳んだコメント (iOS `ImasCommentCollapsedRow`)。 */
@Composable
fun ImasCommentCollapsedRow(text: String, actionTitle: String, modifier: Modifier = Modifier, onAction: () -> Unit) {
    Row(
        modifier
            .fillMaxWidth()
            .padding(horizontal = DS.Space.rowH),
        horizontalArrangement = Arrangement.spacedBy(DS.Space.gap),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(text, style = ImasTextRole.ROW_SUBTITLE.style, color = ImasTextRole.ROW_SUBTITLE.color, modifier = Modifier.weight(1f))
        Text(
            actionTitle,
            style = ImasTextRole.ROW_LABEL.style.copy(fontWeight = FontWeight.SemiBold),
            color = DS.ink,
            modifier = Modifier
                .clickable(
                    interactionSource = remember { MutableInteractionSource() },
                    indication = null,
                    role = Role.Button,
                    onClick = onAction
                )
                .heightIn(min = DS.Size.touch)
                .wrapContentHeight(Alignment.CenterVertically)
        )
    }
}

// MARK: - 書く入口

/**
 * 書く入口 (iOS `ImasCommentEntry`)。✎ + 言葉。
 *
 * @param isEnabled 押せる (書く・直す・サインイン)。false なら理由を灰で出すだけ。
 * @param isSignIn サインインへ進む入口 (✎ の代わりに人の記号)。
 */
@Composable
fun ImasCommentEntry(
    text: String,
    modifier: Modifier = Modifier,
    isEnabled: Boolean = true,
    isSignIn: Boolean = false,
    onClick: () -> Unit
) {
    val glyph = with(LocalDensity.current) { 16.sp.toDp() }
    Row(
        modifier
            .fillMaxWidth()
            .imasRowPress(enabled = isEnabled, onClick = onClick)
            .heightIn(min = DS.Size.touch)
            .padding(horizontal = DS.Space.rowH, vertical = DS.Space.rowVCompact),
        horizontalArrangement = Arrangement.spacedBy(DS.Space.rowGap),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Box(
            Modifier
                .size(DS.Size.chip)
                .background(if (isEnabled) DS.sys else DS.fill, RoundedCornerShape(DS.rControl(DS.Size.chip))),
            contentAlignment = Alignment.Center
        ) {
            Icon(
                when {
                    !isEnabled -> Icons.Filled.Lock
                    isSignIn -> Icons.Filled.ManageAccounts
                    else -> Icons.Filled.Edit
                },
                contentDescription = null,
                tint = if (isEnabled) DS.onSys else DS.ink3,
                modifier = Modifier.size(glyph)
            )
        }
        Text(
            text,
            style = ImasTextRole.ROW_LABEL.style,
            color = if (isEnabled) DS.ink2 else DS.ink3,
            modifier = Modifier.weight(1f)
        )
    }
}

// MARK: - 書く欄

/**
 * コメントを書く欄 (iOS `ImasCommentField`)。断られた語 ([highlights]、Unicode スカラー = コードポイントの位置) に
 * 朱の太い下線と朱の字を付け、右下に字数を出す。
 *
 * @param counter 「22/140」。
 * @param message 欄の下に出す朱の言葉。
 */
@Composable
fun ImasCommentField(
    text: String,
    onTextChange: (String) -> Unit,
    prompt: String,
    counter: String,
    modifier: Modifier = Modifier,
    highlights: List<IntRange> = emptyList(),
    isOver: Boolean = false,
    message: String? = null,
    autofocus: Boolean = true,
    // 行の真下に開く欄の×と✓。null なら字数だけ (書くシートでは送るのはツールバー)。
    actions: ImasCommentFieldActions? = null
) {
    val focus = remember { FocusRequester() }
    LaunchedEffect(autofocus) { if (autofocus) runCatching { focus.requestFocus() } }
    val danger = DS.danger
    val ranges = remember(text, highlights) { utf16Ranges(text, highlights) }
    val transformation = remember(ranges, danger) { HighlightTransformation(ranges, danger) }
    var layout by remember { mutableStateOf<TextLayoutResult?>(null) }
    val thickness = with(LocalDensity.current) { 2.5.dp.toPx() }
    val minHeight = with(LocalDensity.current) { (if (actions == null) 108 else 56).sp.toDp() }
    Column(modifier, verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
        val shape = RoundedCornerShape(DS.rInner)
        Column(
            Modifier
                .fillMaxWidth()
                .background(DS.surface, shape)
                .border(1.dp, DS.sep, shape)
                .padding(DS.Space.gapLoose),
            verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight),
            horizontalAlignment = Alignment.End
        ) {
            BasicTextField(
                value = text,
                onValueChange = onTextChange,
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(min = minHeight)
                    .focusRequester(focus)
                    .semantics { contentDescription = L10n.Design.commentA11y.text() }
                    .drawBehind {
                        val result = layout ?: return@drawBehind
                        for (range in ranges) drawUnderline(result, range, danger, thickness)
                    },
                textStyle = ImasTextRole.BODY.style.copy(color = DS.ink),
                cursorBrush = SolidColor(DS.ink),
                visualTransformation = transformation,
                onTextLayout = { layout = it },
                keyboardOptions = KeyboardOptions.Default,
                decorationBox = { inner ->
                    Box {
                        if (text.isEmpty()) {
                            Text(
                                prompt,
                                style = ImasTextRole.BODY.style,
                                color = DS.ink3,
                                modifier = Modifier.clearAndSetSemantics { }
                            )
                        }
                        inner()
                    }
                }
            )
            if (actions == null) {
                CommentCounter(counter, isOver)
            } else {
                Row(
                    Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(DS.Space.gap),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Box(Modifier.weight(1f)) { CommentCounter(counter, isOver) }
                    ImasIconButton(
                        icon = Icons.Filled.Close, label = L10n.Common.actionClose.resolve(), onClick = actions.onClose,
                        size = ImasIconButtonSize.SMALL, style = ImasIconButtonStyle.PLAIN
                    )
                    ImasIconButton(
                        icon = Icons.Filled.Check, label = L10n.Design.chatSendA11y.resolve(), onClick = actions.onSend,
                        size = ImasIconButtonSize.SMALL, style = ImasIconButtonStyle.FILLED,
                        isLoading = actions.isSending, enabled = actions.canSend && !actions.isSending
                    )
                }
            }
        }
        if (message != null) {
            ImasNote(text = message, icon = Icons.Outlined.ErrorOutline, color = DS.danger)
        }
    }
}

@Composable
private fun CommentCounter(counter: String, isOver: Boolean) {
    Text(
        counter,
        style = ImasNumeralSize.SMALL.style,
        color = if (isOver) DS.danger else DS.ink3,
        textAlign = TextAlign.End,
        modifier = Modifier.semantics { contentDescription = L10n.Design.charCountA11y(counter = counter).text() }
    )
}

/** 断られた語の字を朱にする (字そのものは替えないのでカーソルは動かない)。 */
private class HighlightTransformation(
    private val ranges: List<IntRange>,
    private val color: androidx.compose.ui.graphics.Color
) : VisualTransformation {
    override fun filter(text: AnnotatedString): TransformedText {
        val styled = AnnotatedString.Builder(text).apply {
            for (r in ranges) {
                if (r.first >= 0 && r.last + 1 <= text.length) addStyle(SpanStyle(color = color), r.first, r.last + 1)
            }
        }.toAnnotatedString()
        return TransformedText(styled, OffsetMapping.Identity)
    }

    override fun equals(other: Any?): Boolean = other is HighlightTransformation && other.ranges == ranges && other.color == color
    override fun hashCode(): Int = ranges.hashCode() * 31 + color.hashCode()
}

/** コードポイントの位置 (コアが返す) を UTF-16 の範囲 (閉区間) にする。範囲外は捨てる。 */
private fun utf16Ranges(text: String, highlights: List<IntRange>): List<IntRange> {
    val total = text.codePointCount(0, text.length)
    return highlights.mapNotNull { r ->
        val start = r.first
        val endExclusive = r.last + 1
        if (start < 0 || endExclusive > total || start >= endExclusive) null
        else text.offsetByCodePoints(0, start) until text.offsetByCodePoints(0, endExclusive)
    }.map { it.first..it.last }
}

/** 範囲 (UTF-16 の閉区間) の下に、行ごとに太い線を引く。 */
private fun androidx.compose.ui.graphics.drawscope.DrawScope.drawUnderline(
    layout: TextLayoutResult,
    range: IntRange,
    color: androidx.compose.ui.graphics.Color,
    thickness: Float
) {
    val length = layout.layoutInput.text.length
    if (range.first < 0 || range.last >= length) return
    val firstLine = layout.getLineForOffset(range.first)
    val lastLine = layout.getLineForOffset(range.last)
    for (line in firstLine..lastLine) {
        val from = maxOf(range.first, layout.getLineStart(line))
        val to = minOf(range.last, layout.getLineEnd(line, visibleEnd = true) - 1)
        if (to < from) continue
        val left = layout.getBoundingBox(from).left
        val right = layout.getBoundingBox(to).right
        val y = layout.getLineBottom(line) - thickness / 2
        drawLine(color, Offset(left, y), Offset(right, y), strokeWidth = thickness)
    }
}

// MARK: - コメントの紙

/** コメントの紙 (切り取り線で区切る)。中は [ImasCommentSegment] で 1 行ずつ包む。 */
@Composable
fun ImasCommentSheet(modifier: Modifier = Modifier, content: @Composable ColumnScope.() -> Unit) {
    ImasCardList(modifier, style = ImasCardListStyle.SHEET, content = content)
}

/** 紙の 1 行ぶん (iOS `.imasCommentSegment`)。2 行目からは頭に切り取り線を引く。 */
@Composable
fun ImasCommentSegment(isFirst: Boolean, content: @Composable () -> Unit) {
    Column(Modifier.fillMaxWidth()) {
        if (!isFirst) ImasRowDivider(inset = DS.Space.rowH)
        content()
    }
}

// MARK: - ランキングの行の真下

/** ランキングの行の真下に置くコメントの位置。行の顔の列 (順位の右) に揃える (iOS `ImasInlineComment.leading`)。 */
val ImasInlineCommentLeading: Dp = DS.Space.rowH + ImasRankNumberWidth + DS.Space.rowGap

/**
 * ランキングの行の真下に置くコメント 1 件 (iOS `.imasInlineCommentRow`)。顔の列に揃え、一段沈めた地に置く。
 * 上の行と 1 つに見えるよう区切り線は引かない。
 */
@Composable
fun ImasInlineComment(isLast: Boolean, content: @Composable () -> Unit) {
    Box(
        Modifier
            .fillMaxWidth()
            .padding(start = ImasInlineCommentLeading, end = DS.Space.rowH, bottom = if (isLast) DS.Space.rowVCompact else DS.Space.gapTight)
            .clip(RoundedCornerShape(DS.rInner))
            .background(DS.sunk)
    ) { content() }
}

/** ランキングの行の真下の「ほか2件 ›」(iOS `ImasInlineCommentMore`)。押すとその投票先だけの一覧を開く。 */
@Composable
fun ImasInlineCommentMore(title: String, onClick: () -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .clickable(onClick = onClick)
            .padding(start = ImasInlineCommentLeading + DS.Space.rowH, end = DS.Space.rowH, bottom = DS.Space.rowVCompact),
        horizontalArrangement = Arrangement.spacedBy(DS.Space.gapTight),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(title, style = ImasTextRole.ROW_SUBTITLE.style, color = DS.ink)
        ImasRowChevron()
    }
}
