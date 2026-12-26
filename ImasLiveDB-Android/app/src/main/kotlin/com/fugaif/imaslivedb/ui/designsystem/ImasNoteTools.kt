package com.fugaif.imaslivedb.ui.designsystem

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.FormatAlignLeft
import androidx.compose.material.icons.automirrored.filled.Redo
import androidx.compose.material.icons.automirrored.filled.Undo
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.automirrored.filled.FormatAlignRight
import androidx.compose.material.icons.automirrored.filled.FormatListBulleted
import androidx.compose.material.icons.filled.ArrowDownward
import androidx.compose.material.icons.filled.ArrowUpward
import androidx.compose.material.icons.filled.FormatAlignCenter
import androidx.compose.material.icons.filled.FormatBold
import androidx.compose.material.icons.filled.FormatQuote
import androidx.compose.material.icons.filled.KeyboardArrowDown
import androidx.compose.material.icons.filled.Remove
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.theme.ImasType
import uniffi.imas_core.noteKindLabel

// =============================================================================
// ブログ (ノート) の紙面と、書く画面の道具。iOS `NotePaper.swift` / `ImasNoteTools.swift` と対。
//
// ノートの画面だけはアプリのほかの画面 (会場とチケット) と質感を分け、静かな紙面にする。
// 色・文字・余白はここ 1 か所に置き、画面には書かない。
//
// NoteRow             一覧の 1 行 (種類と日付・題・書き出し・書いた人)。
// NoteToolButton      キーボードの上の帯の記号のボタン (いま効いているものは墨で太く)。
// NoteFormatToggle    帯の「Aa」。押すとキーボードの代わりに書式のパネルを出す。
// NoteFormatPanel     書式のパネル。段落の種類・太字・寄せ・区切り線・上下に動かす。
// NoteSetlistRangeBar セトリの差し込みを選んでいる間の帯の頭。何曲目から何曲目かをメニューで替える。
// =============================================================================

/** ノートの紙の色・文字・余白 (iOS `NotePaper`)。 */
object NotePaper {
    private fun pick(dark: Boolean, light: Long, darkValue: Long) = Color(0xFF000000 or if (dark) darkValue else light)

    val bg: Color @Composable @ReadOnlyComposable get() = pick(isSystemInDarkTheme(), 0xFBF9F4, 0x1B1A1E)
    val ink: Color @Composable @ReadOnlyComposable get() = pick(isSystemInDarkTheme(), 0x2A272E, 0xE8E4DC)
    val ink2: Color @Composable @ReadOnlyComposable get() = pick(isSystemInDarkTheme(), 0x6A6470, 0xB3ADA6)
    val ink3: Color @Composable @ReadOnlyComposable get() = pick(isSystemInDarkTheme(), 0xA8A29E, 0x77727A)
    val sep: Color @Composable @ReadOnlyComposable get() = pick(isSystemInDarkTheme(), 0xE8E2D6, 0x34323A)
    /** 紙の上に置く面 (セトリの曲のカード・書式のキー)。 */
    val card: Color @Composable @ReadOnlyComposable get() = pick(isSystemInDarkTheme(), 0xF2EEE5, 0x26252A)

    /** 文字。ノートの紙面は細め・小さめで静かに組む。 */
    object Font {
        /** 種類と日付・保存の状態 (11)。 */
        val eyebrow: TextStyle = ImasType.text(11.sp)
        /** 区切りの見出し・書いた人 (12)。 */
        val label: TextStyle = ImasType.text(12.sp)
        /** 公開した知らせ・URL (13)。 */
        val small: TextStyle = ImasType.text(13.sp)
        /** 本文の抜き出し・空のときの一行・種類のメニュー (14)。 */
        val body: TextStyle = ImasType.text(14.sp).copy(lineHeight = 22.sp)
        /** 言葉のボタン (15)。 */
        val action: TextStyle = ImasType.text(15.sp)
        /** 一覧の題 (19 細)。 */
        val title: TextStyle = ImasType.text(19.sp, FontWeight.Light)
        /** 公開したときの題 (24 細)。 */
        val display: TextStyle = ImasType.text(24.sp, FontWeight.Light)
        /** 書式のパネルのキー (15、いま使っている書式は太く)。 */
        fun key(on: Boolean): TextStyle = ImasType.text(15.sp, if (on) FontWeight.SemiBold else FontWeight.Normal)
        /** 帯の「Aa」(17)。 */
        val formatToggle: TextStyle = ImasType.text(17.sp, FontWeight.Medium)
    }

    /** 余白。ノートの紙面の間合い。 */
    object Space {
        /** 紙の左右。 */
        val side = 24.dp
        val inline = 3.dp
        /** 一覧の行の段の間・上下。 */
        val rowGap = 6.dp
        val row = 16.dp
        /** 区切りの見出しの上。 */
        val sectionTop = 18.dp
        /** 空のときの一行の上下。 */
        val quiet = 40.dp
        /** 書く道具の帯の左右・上下。 */
        val toolsH = 12.dp
        val toolsV = 4.dp
        /** 帯の記号のボタンの幅・高さと、記号の大きさ。 */
        val toolWidth = 40.dp
        val toolHeight = 40.dp
        val toolIcon = 20.dp
        val chevron = 12.dp
        /** 書式のパネル: 上下・まとまりの間・キーの間の筋・角・記号と字の間。 */
        val panelV = 10.dp
        val keyGap = 8.dp
        val keySeam = 1.dp
        val keyRadius = 8.dp
        val keyInline = 6.dp
        val keyMin = 32.dp
        val keyMax = 64.dp
        val keyNarrow = 88.dp
        /** キーボードの高さがまだ分からないときのパネルの高さ。 */
        val panelFallback = 260.dp
        /** 公開した画面: 知らせの下・題の下・URL の下・ボタンの間・左右・上。 */
        val doneNote = 18.dp
        val doneTitle = 10.dp
        val doneURL = 36.dp
        val doneActions = 28.dp
        val doneSide = 28.dp
        val doneTop = 48.dp
    }
}

/** ブログの一覧の 1 行。罫も飾りも置かず、種類と日付・題・書き出しだけ (iOS `NoteRow`)。 */
@Composable
fun NoteRow(kind: String, title: String, date: String, modifier: Modifier = Modifier, preview: String? = null, byline: String? = null) {
    Column(
        modifier.fillMaxWidth().padding(vertical = NotePaper.Space.row),
        verticalArrangement = Arrangement.spacedBy(NotePaper.Space.rowGap)
    ) {
        // 「2026-12-02 01:23:45」の日付だけを「2026.12.02」に。
        val day = date.take(10).replace("-", ".")
        Text(
            listOf(noteKindLabel(kind), day).filter { it.isNotEmpty() }.joinToString("  ·  "),
            style = NotePaper.Font.eyebrow.copy(letterSpacing = 0.8.sp), color = NotePaper.ink3
        )
        Text(
            title, style = NotePaper.Font.title.copy(letterSpacing = 0.4.sp), color = NotePaper.ink,
            maxLines = 2, overflow = TextOverflow.Ellipsis
        )
        if (!preview.isNullOrEmpty()) {
            Text(preview, style = NotePaper.Font.body, color = NotePaper.ink2, maxLines = 2, overflow = TextOverflow.Ellipsis)
        }
        if (byline != null) Text(byline, style = NotePaper.Font.label, color = NotePaper.ink3)
    }
}

/** ノートの紙面の区切りの見出し (「下書き」「公開したブログ」)。 */
@Composable
fun NoteSectionLabel(text: String, modifier: Modifier = Modifier) {
    Text(
        text, style = NotePaper.Font.label.copy(letterSpacing = 1.sp), color = NotePaper.ink3,
        modifier = modifier.padding(top = NotePaper.Space.sectionTop)
    )
}

/** ノートの紙面の、空のとき・読み込み中の静かな一行。 */
@Composable
fun NoteQuietLine(text: String, modifier: Modifier = Modifier) {
    Text(text, style = NotePaper.Font.body, color = NotePaper.ink3, modifier = modifier.padding(vertical = NotePaper.Space.quiet))
}

/** キーボードの上の帯の記号のボタン。 */
@Composable
fun NoteToolButton(icon: ImageVector, label: String, onClick: () -> Unit, on: Boolean = false, enabled: Boolean = true) {
    Box(
        Modifier
            .size(width = NotePaper.Space.toolWidth, height = NotePaper.Space.toolHeight)
            .clickable(
                enabled = enabled, interactionSource = remember { MutableInteractionSource() },
                indication = null, role = Role.Button, onClickLabel = label, onClick = onClick
            )
            .semantics { selected = on },
        contentAlignment = Alignment.Center
    ) {
        Icon(
            icon, contentDescription = label,
            tint = if (!enabled) NotePaper.sep else if (on) NotePaper.ink else NotePaper.ink3,
            modifier = Modifier.size(NotePaper.Space.toolIcon)
        )
    }
}

/** 帯の「Aa」。書式のパネルを開く・閉じる。開いている間は墨の地。 */
@Composable
fun NoteFormatToggle(isOpen: Boolean, onClick: () -> Unit) {
    Box(
        Modifier
            .height(NotePaper.Space.toolHeight)
            .clickable(
                interactionSource = remember { MutableInteractionSource() }, indication = null, role = Role.Button,
                onClickLabel = if (isOpen) L10n.Design.noteFormatCloseA11y.resolve() else L10n.Design.noteFormatOpenA11y.resolve(), onClick = onClick
            )
            .semantics { contentDescription = L10n.Design.noteFormatA11y.text(); selected = isOpen },
        contentAlignment = Alignment.Center
    ) {
        Box(
            Modifier
                .size(width = NotePaper.Space.toolWidth, height = NotePaper.Space.keyMin)
                .clip(RoundedCornerShape(NotePaper.Space.keyRadius))
                .background(if (isOpen) NotePaper.ink else Color.Transparent),
            contentAlignment = Alignment.Center
        ) {
            Text("Aa", style = NotePaper.Font.formatToggle, color = if (isOpen) NotePaper.bg else NotePaper.ink2)
        }
    }
}

/**
 * 書式のパネル。値は書く面の命令 (`p` / `h1` / `h` / `q` / `ul`、`""` / `center` / `right`)。
 * いま使っている書式のキーは墨の地に紙の字。
 */
@Composable
fun NoteFormatPanel(
    block: String,
    align: String,
    bold: Boolean,
    canMoveUp: Boolean,
    canMoveDown: Boolean,
    onBlock: (String) -> Unit,
    onAlign: (String) -> Unit,
    onBold: () -> Unit,
    onRule: () -> Unit,
    onMove: (Int) -> Unit,
    modifier: Modifier = Modifier
) {
    val canAlign = block in listOf("p", "h1", "h")
    Column(
        modifier.fillMaxWidth().padding(horizontal = NotePaper.Space.toolsH, vertical = NotePaper.Space.panelV),
        verticalArrangement = Arrangement.spacedBy(NotePaper.Space.keyGap)
    ) {
        KeyGroup(Modifier.weight(1f, fill = false)) {
            Key(L10n.Design.noteBody.resolve(), on = block == "p") { onBlock("p") }
            Key(L10n.Design.noteH1.resolve(), on = block == "h1") { onBlock("h1") }
            Key(L10n.Design.noteH2.resolve(), on = block == "h") { onBlock("h") }
        }
        Row(Modifier.weight(1f, fill = false), horizontalArrangement = Arrangement.spacedBy(NotePaper.Space.keyGap)) {
            KeyGroup(Modifier.weight(1f)) {
                Key(L10n.Design.noteQuote.resolve(), Icons.Filled.FormatQuote, on = block == "q") { onBlock("q") }
                Key(L10n.Design.noteList.resolve(), Icons.AutoMirrored.Filled.FormatListBulleted, on = block == "ul") { onBlock("ul") }
            }
            KeyGroup(Modifier.widthIn(max = NotePaper.Space.keyNarrow)) {
                Key(L10n.Design.noteBold.resolve(), Icons.Filled.FormatBold, on = bold, iconOnly = true, onClick = onBold)
            }
        }
        Row(Modifier.weight(1f, fill = false), horizontalArrangement = Arrangement.spacedBy(NotePaper.Space.keyGap)) {
            KeyGroup(Modifier.weight(1f)) {
                Key(L10n.Design.noteAlignLeft.resolve(), Icons.AutoMirrored.Filled.FormatAlignLeft, on = canAlign && align.isEmpty(), iconOnly = true, enabled = canAlign) { onAlign("") }
                Key(L10n.Design.noteAlignCenter.resolve(), Icons.Filled.FormatAlignCenter, on = canAlign && align == "center", iconOnly = true, enabled = canAlign) { onAlign("center") }
                Key(L10n.Design.noteAlignRight.resolve(), Icons.AutoMirrored.Filled.FormatAlignRight, on = canAlign && align == "right", iconOnly = true, enabled = canAlign) { onAlign("right") }
            }
            KeyGroup(Modifier.weight(1f)) { Key(L10n.Design.noteRule.resolve(), Icons.Filled.Remove, onClick = onRule) }
        }
        KeyGroup(Modifier.weight(1f, fill = false)) {
            Key(L10n.Design.noteUp.resolve(), Icons.Filled.ArrowUpward, enabled = canMoveUp) { onMove(-1) }
            Key(L10n.Design.noteDown.resolve(), Icons.Filled.ArrowDownward, enabled = canMoveDown) { onMove(1) }
        }
    }
}

/** 続いたキーを 1 つの角丸にまとめる (キーの間は紙の細い筋)。 */
@Composable
private fun KeyGroup(modifier: Modifier = Modifier, keys: @Composable RowScope.() -> Unit) {
    Row(
        modifier.fillMaxWidth().heightIn(min = NotePaper.Space.keyMin, max = NotePaper.Space.keyMax)
            .clip(RoundedCornerShape(NotePaper.Space.keyRadius)),
        horizontalArrangement = Arrangement.spacedBy(NotePaper.Space.keySeam),
        content = keys
    )
}

@Composable
private fun RowScope.Key(
    label: String,
    icon: ImageVector? = null,
    on: Boolean = false,
    iconOnly: Boolean = false,
    enabled: Boolean = true,
    onClick: () -> Unit
) {
    val color = if (on) NotePaper.bg else if (enabled) NotePaper.ink else NotePaper.ink3
    Row(
        Modifier
            .weight(1f)
            .fillMaxHeight()
            .heightIn(min = NotePaper.Space.keyMin)
            .background(if (on) NotePaper.ink else NotePaper.card)
            .clickable(enabled = enabled, role = Role.Button, onClick = onClick)
            .semantics { contentDescription = label; selected = on },
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(NotePaper.Space.keyInline, Alignment.CenterHorizontally)
    ) {
        if (icon != null) Icon(icon, contentDescription = null, tint = color, modifier = Modifier.size(NotePaper.Space.toolIcon))
        if (!iconOnly) Text(label, style = NotePaper.Font.key(on), color = color, maxLines = 1)
    }
}

/** セトリの差し込みの 1 曲 (範囲のメニューに並べる)。 */
data class NoteRangeSong(val no: Int, val title: String)

/** セトリの差し込みを選んでいる間の帯の頭。「M3 〜 M5」の両端をメニューで替える。[songs] は読み込み中は空。 */
@Composable
fun NoteSetlistRangeBar(from: Int, to: Int, songs: List<NoteRangeSong>, onPick: (end: Boolean, no: Int) -> Unit) {
    Row(
        Modifier.padding(start = NotePaper.Space.inline),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(NotePaper.Space.inline)
    ) {
        RangeEdge(end = false, value = from, songs = songs, onPick = onPick)
        Text("〜", style = NotePaper.Font.body, color = NotePaper.ink3)
        RangeEdge(end = true, value = to, songs = songs, onPick = onPick)
    }
}

@Composable
private fun RangeEdge(end: Boolean, value: Int, songs: List<NoteRangeSong>, onPick: (Boolean, Int) -> Unit) {
    var open by remember { mutableStateOf(false) }
    Box {
        Row(
            Modifier
                .height(NotePaper.Space.toolHeight)
                .clickable(
                    enabled = songs.isNotEmpty(), interactionSource = remember { MutableInteractionSource() },
                    indication = null, role = Role.Button
                ) { open = true }
                .padding(horizontal = NotePaper.Space.inline)
                .semantics { contentDescription = if (end) L10n.Design.noteToSongA11y(number = value).text() else L10n.Design.noteFromSongA11y(number = value).text() },
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(NotePaper.Space.inline)
        ) {
            Text("M$value", style = NotePaper.Font.key(true).copy(fontFeatureSettings = "tnum"), color = NotePaper.ink)
            Icon(Icons.Filled.KeyboardArrowDown, contentDescription = null, tint = NotePaper.ink, modifier = Modifier.size(NotePaper.Space.chevron))
        }
        DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            songs.forEach { song ->
                DropdownMenuItem(
                    text = { Text("M${song.no}  ${song.title}", fontWeight = if (song.no == value) FontWeight.SemiBold else FontWeight.Normal) },
                    onClick = { open = false; onPick(end, song.no) }
                )
            }
        }
    }
}

/**
 * 書く画面の頭。左は × (プレビュー中は ‹ で書く画面に戻る)、中央に種類のメニューと保存の状態、
 * 右に戻る・進む と ✓ (書いている間はプレビューへ、プレビュー中は公開)。公開したあとは左右を出さない。
 *
 * @param kinds 種類の (保存値, 呼び名)。
 * @param showsActions 公開したあとは false (頭の左右を出さない)。
 */
@Composable
fun NoteEditorBar(
    kinds: List<Pair<String, String>>,
    kind: String,
    onKind: (String) -> Unit,
    status: String,
    isPreviewing: Boolean,
    canPreview: Boolean,
    isSubmitting: Boolean,
    canUndo: Boolean,
    canRedo: Boolean,
    onUndo: () -> Unit,
    onRedo: () -> Unit,
    onCancel: () -> Unit,
    onPreview: () -> Unit,
    onBack: () -> Unit,
    onSubmit: () -> Unit,
    modifier: Modifier = Modifier,
    showsActions: Boolean = true
) {
    var menuOpen by remember { mutableStateOf(false) }
    val label = kinds.firstOrNull { it.first == kind }?.second.orEmpty()
    Box(modifier.fillMaxWidth().height(56.dp).padding(horizontal = NotePaper.Space.toolsH)) {
        Column(Modifier.align(Alignment.Center), horizontalAlignment = Alignment.CenterHorizontally) {
            Box {
                Row(
                    Modifier
                        .clickable(
                            enabled = !isPreviewing, interactionSource = remember { MutableInteractionSource() },
                            indication = null, role = Role.Button
                        ) { menuOpen = true }
                        .semantics { contentDescription = L10n.Notes.editorKindA11y(kind = label).text() },
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(NotePaper.Space.inline)
                ) {
                    Text(label, style = NotePaper.Font.body, color = NotePaper.ink2)
                    Icon(Icons.Filled.KeyboardArrowDown, contentDescription = null, tint = NotePaper.ink2, modifier = Modifier.size(NotePaper.Space.chevron))
                }
                DropdownMenu(expanded = menuOpen, onDismissRequest = { menuOpen = false }) {
                    kinds.forEach { (wire, name) ->
                        DropdownMenuItem(
                            text = { Text(name, fontWeight = if (wire == kind) FontWeight.SemiBold else FontWeight.Normal) },
                            onClick = { menuOpen = false; onKind(wire) }
                        )
                    }
                }
            }
            Text(status, style = NotePaper.Font.eyebrow, color = NotePaper.ink3, maxLines = 1)
        }
        if (showsActions) {
            Box(Modifier.align(Alignment.CenterStart)) {
                if (isPreviewing) NoteToolButton(Icons.AutoMirrored.Filled.ArrowBack, L10n.Design.noteBackToEditA11y.resolve(), onBack, on = true)
                else NoteToolButton(Icons.Filled.Close, L10n.Common.actionClose.resolve(), onCancel, on = true)
            }
            Row(Modifier.align(Alignment.CenterEnd), verticalAlignment = Alignment.CenterVertically) {
                if (!isPreviewing) {
                    NoteToolButton(Icons.AutoMirrored.Filled.Undo, L10n.Notes.editorUndo.resolve(), onUndo, on = canUndo, enabled = canUndo)
                    NoteToolButton(Icons.AutoMirrored.Filled.Redo, L10n.Notes.editorRedo.resolve(), onRedo, on = canRedo, enabled = canRedo)
                }
                val enabled = if (isPreviewing) !isSubmitting else canPreview
                NoteToolButton(
                    Icons.Filled.Check, if (isPreviewing) L10n.Design.sheetPublish.resolve() else L10n.Design.sheetPreview.resolve(),
                    if (isPreviewing) onSubmit else onPreview, on = enabled, enabled = enabled
                )
            }
        }
    }
}

/** 公開したあと。静かに URL と共有だけ (iOS `NotePublishedView`)。 */
@Composable
fun NotePublished(title: String, url: String, onShare: () -> Unit, onOpen: () -> Unit, onClose: () -> Unit, modifier: Modifier = Modifier) {
    Column(modifier.fillMaxWidth().padding(start = NotePaper.Space.doneSide, end = NotePaper.Space.doneSide, top = NotePaper.Space.doneTop)) {
        Text(L10n.Notes.published.resolve(), style = NotePaper.Font.small.copy(letterSpacing = 1.sp), color = NotePaper.ink3)
        Text(
            title, style = NotePaper.Font.display.copy(letterSpacing = 0.6.sp), color = NotePaper.ink,
            modifier = Modifier.padding(top = NotePaper.Space.doneNote)
        )
        androidx.compose.foundation.text.selection.SelectionContainer(Modifier.padding(top = NotePaper.Space.doneTitle)) {
            Text(url, style = NotePaper.Font.small, color = NotePaper.ink2)
        }
        Row(Modifier.fillMaxWidth().padding(top = NotePaper.Space.doneURL), horizontalArrangement = Arrangement.spacedBy(NotePaper.Space.doneActions)) {
            @Composable
            fun word(text: String, action: () -> Unit) = Text(
                text, style = NotePaper.Font.action, color = NotePaper.ink,
                modifier = Modifier.clickable(
                    interactionSource = remember { MutableInteractionSource() }, indication = null, role = Role.Button, onClick = action
                )
            )
            word(L10n.Notes.share.resolve(), onShare)
            word(L10n.Notes.openPage.resolve(), onOpen)
            Box(Modifier.weight(1f))
            word(L10n.Common.actionClose.resolve(), onClose)
        }
    }
}
