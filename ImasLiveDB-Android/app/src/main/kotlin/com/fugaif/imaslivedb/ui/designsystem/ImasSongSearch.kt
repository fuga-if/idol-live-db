package com.fugaif.imaslivedb.ui.designsystem

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.OffsetMapping
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.text.input.TransformedText
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasText
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.ui.theme.ImasType
import com.fugaif.imaslivedb.ui.theme.imasRowPress
import com.fugaif.imaslivedb.ui.theme.imasTheme

// =============================================================================
// 楽曲の検索欄の部品 (docs/DESIGN_SYSTEM.md §2.1)。iOS の楽曲の検索モードと対。
//
// ImasPageDots              いまどの例か (プレースホルダの入れ替え) を示す小さな点。
// ImasSearchComposeField    検索モードの大きな入力欄 (2 行まで折り返す。拾った語に色を敷ける)。
// ImasSearchTextRow         「最近」「こんな探し方も」の 1 行の押せる行 (記号 + 文)。
// ImasSearchSuggestionRow   打ちかけの語の候補の行 (種類の小さな枠付きラベル + 名前 + 下に一言)。
// ImasHighlightTransformation 欄の中の拾った語に色を敷く (文字は変えない)。
// =============================================================================

/** いまどの例かの点。[index] の点だけ濃くする。 */
@Composable
fun ImasPageDots(count: Int, index: Int, modifier: Modifier = Modifier) {
    if (count <= 1) return
    Row(
        modifier.semantics { contentDescription = "${index + 1} / $count" },
        horizontalArrangement = Arrangement.spacedBy(DS.sp2),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        repeat(count) { i ->
            Box(Modifier.size(5.dp).background(if (i == index) DS.ink2 else DS.line, CircleShape))
        }
    }
}

/**
 * 検索モードの大きな入力欄。最小の高さ 92、角丸 16、太い枠 2、薄い影、文字 19、2 行まで折り返す。
 * キーボードの検索 (Return) で [onSubmit]。欄の中では改行しない。
 */
@Composable
fun ImasSearchComposeField(
    text: String,
    onTextChange: (String) -> Unit,
    prompt: String,
    onSubmit: () -> Unit,
    modifier: Modifier = Modifier,
    focusRequester: FocusRequester? = null,
    visualTransformation: VisualTransformation = VisualTransformation.None,
) {
    var field by remember { mutableStateOf(TextFieldValue(text, TextRange(text.length))) }
    if (field.text != text) field = TextFieldValue(text, TextRange(text.length))
    val shape = RoundedCornerShape(16.dp)
    val style = ImasType.text(19.sp, FontWeight.Medium)
    val ink = DS.ink
    Box(
        modifier
            .fillMaxWidth()
            .heightIn(min = 92.dp)
            .shadow(6.dp, shape, ambientColor = DS.ink.copy(alpha = 0.10f), spotColor = DS.ink.copy(alpha = 0.10f))
            .background(DS.surface, shape)
            .border(2.dp, DS.ink, shape)
            .padding(horizontal = DS.Space.card, vertical = DS.Space.gapLoose),
    ) {
        BasicTextField(
            value = field,
            onValueChange = {
                // 改行は確定として扱う (欄は 2 行まで折り返すだけで、改行は入れない)。
                if (it.text.contains('\n')) {
                    onSubmit()
                    return@BasicTextField
                }
                field = it
                if (it.text != text) onTextChange(it.text)
            },
            modifier = Modifier
                .fillMaxWidth()
                .then(if (focusRequester != null) Modifier.focusRequester(focusRequester) else Modifier)
                .semantics { contentDescription = prompt },
            textStyle = style.copy(color = ink),
            maxLines = 2,
            keyboardOptions = KeyboardOptions(autoCorrectEnabled = false, imeAction = ImeAction.Search),
            keyboardActions = KeyboardActions(onAny = { onSubmit() }),
            cursorBrush = SolidColor(ink),
            visualTransformation = visualTransformation,
            decorationBox = { inner ->
                Box(contentAlignment = Alignment.TopStart) {
                    if (text.isEmpty()) Text(prompt, style = style, color = DS.ink3, maxLines = 2)
                    inner()
                }
            },
        )
    }
}

/** 「最近」「こんな探し方も」の 1 行。記号 + 文 (1 行)。押すとその文で確定する。 */
@Composable
fun ImasSearchTextRow(text: String, icon: ImageVector, onClick: () -> Unit, modifier: Modifier = Modifier) {
    val iconSize = with(LocalDensity.current) { 16.sp.toDp() }
    Row(
        modifier
            .fillMaxWidth()
            .imasRowPress(onClick = onClick)
            .heightIn(min = DS.Size.touch)
            .padding(horizontal = DS.Space.screen, vertical = DS.Space.gap),
        horizontalArrangement = Arrangement.spacedBy(DS.Space.gapLoose),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(icon, contentDescription = null, tint = DS.ink3, modifier = Modifier.size(iconSize))
        ImasText(text, ImasTextRole.ROW_LABEL, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f))
    }
}

/**
 * 打ちかけの語の候補の行。左に種類の小さな枠付きラベル、名前 ([highlight] の所に色)、下に [detail] の小さな字。
 *
 * @param highlight [name] の中の当たった所 (UTF-16 の位置。String の添字と同じ)。
 */
@Composable
fun ImasSearchSuggestionRow(
    kind: String,
    name: String,
    detail: String,
    highlight: IntRange?,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val accent = imasTheme(seed = null).accent
    val title = remember(name, highlight, accent) { highlighted(name, highlight, accent) }
    Row(
        modifier
            .fillMaxWidth()
            .imasRowPress(onClick = onClick)
            .heightIn(min = DS.Size.touch)
            .padding(horizontal = DS.Space.screen, vertical = DS.Space.gap),
        horizontalArrangement = Arrangement.spacedBy(DS.Space.gapLoose),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        ImasText(
            kind,
            ImasTextRole.BADGE,
            color = DS.ink2,
            maxLines = 1,
            modifier = Modifier
                .border(1.dp, DS.line, RoundedCornerShape(4.dp))
                .padding(horizontal = DS.sp2, vertical = DS.sp1),
        )
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(DS.sp1)) {
            Text(
                title,
                style = ImasTextRole.ROW_LABEL.style,
                color = ImasTextRole.ROW_LABEL.color,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
            if (detail.isNotEmpty()) ImasText(detail, ImasTextRole.META, color = DS.ink3, maxLines = 1)
        }
    }
}

private fun highlighted(name: String, range: IntRange?, color: Color): AnnotatedString = buildAnnotatedString {
    val start = range?.first?.coerceIn(0, name.length) ?: 0
    val end = range?.let { (it.last + 1).coerceIn(start, name.length) } ?: 0
    if (range == null || end <= start) {
        append(name)
        return@buildAnnotatedString
    }
    append(name.substring(0, start))
    withStyle(SpanStyle(color = color, fontWeight = FontWeight.Bold)) { append(name.substring(start, end)) }
    append(name.substring(end))
}

/**
 * 欄の中の拾った語 ([spans] = 文の UTF-16 の範囲、終わりは含まない) に色を敷く。文字は変えないので位置の対応はそのまま。
 * 範囲が欄の文より長いとき (組み直しが追いついていない) は切り詰める。
 */
class ImasHighlightTransformation(
    private val spans: List<IntRange>,
    private val color: Color,
) : VisualTransformation {
    override fun filter(text: AnnotatedString): TransformedText {
        if (spans.isEmpty()) return TransformedText(text, OffsetMapping.Identity)
        val styled = buildAnnotatedString {
            append(text)
            spans.forEach { span ->
                val start = span.first.coerceIn(0, text.length)
                val end = (span.last + 1).coerceIn(start, text.length)
                if (end > start) addStyle(SpanStyle(background = color), start, end)
            }
        }
        return TransformedText(styled, OffsetMapping.Identity)
    }

    override fun equals(other: Any?): Boolean =
        other is ImasHighlightTransformation && other.spans == spans && other.color == color

    override fun hashCode(): Int = spans.hashCode() * 31 + color.hashCode()
}
