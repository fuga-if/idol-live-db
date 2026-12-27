package com.fugaif.imaslivedb.ui.designsystem

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.relocation.BringIntoViewRequester
import androidx.compose.foundation.relocation.bringIntoViewRequester
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.automirrored.outlined.Notes
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.outlined.ConfirmationNumber
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.LocalTextStyle
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.nestedscroll.NestedScrollConnection
import androidx.compose.ui.input.nestedscroll.NestedScrollSource
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.SubcomposeLayout
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalTextToolbar
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.LocalSoftwareKeyboardController
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasBackdrop
import com.fugaif.imaslivedb.ui.theme.ImasNumeralSize
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.ui.theme.ImasType
import com.fugaif.imaslivedb.ui.theme.LocalImasBackdrop
import com.fugaif.imaslivedb.ui.theme.imasPress
import com.fugaif.imaslivedb.ui.theme.imasRowPress
import com.fugaif.imaslivedb.ui.theme.rememberImasHaptics
import java.text.BreakIterator
import java.text.NumberFormat
import java.util.Locale
import kotlin.math.abs
import kotlin.math.roundToInt

// =============================================================================
// 申込書 (編集シートの欄) (docs/DESIGN_SYSTEM.md §2.4・§7)。iOS `ImasForms.swift` の移植。
//
// ImasFormPage       編集シートの本体。地・左右の余白・欄のまとまりの間隔。キーボードは引いて閉じる。
// ImasFormCard       欄をまとめる 1 枚の紙。欄の間は切り取り線。
// ImasFormField      欄 1 つ。上に印字の見出し (「DATE · 日程」)、下に値。誤りは朱で。
// ImasFormTextField  1 行の入力の欄。
// ImasFormTextArea   複数行の入力の欄 (メモ・感想)。
// ImasFormSelectableTextArea 複数行の入力の欄で、選んでいる範囲を外から読める形 (歌詞の読み仮名など)。
// ImasFormToggle     オン・オフの欄。
// ImasFormLink       押して別のシート・選択へ行く欄 (会場・日程)。値と矢印。
// ImasFormAmount     金額の欄。「¥」と細長い数字。
// ImasChoiceCards    大きな札から 1 つ選ぶ (参加のしかた: 現地・配信・LV)。選んだ札は墨の縁と ✓。
//                    種類: GRID (横に並ぶ等幅の札、既定) / ROW (縦に積む全幅の行、モード選択) /
//                    NUMERAL (大きな数字 + 単位、問題数・時間の選択)。
// ImasPinnedPreview  編集シートの上に固定する見本。高さの決まった枠に、見本を本来の幅で組んでから
//                    縮めて収める (入力のたびに見本の背が変わっても下の欄は動かない)。押すと原寸の
//                    見本をシートで開く。欄 (`ImasFormCard` 等) は別にスクロールさせること。
//
// 設定画面の灰の表は `ImasListSection`。ものを編集するシートはこの申込書で組む。
// =============================================================================

// MARK: - 本体

/**
 * 編集シートの本体 (iOS `ImasFormPage`)。地・左右の余白・欄のまとまりの間隔を持つ。中身は縦に並べる。
 * 指で引いてスクロールし始めたらキーボードを閉じる (iOS `.scrollDismissesKeyboard(.interactively)`)。
 * 見えている高さ (キーボードが出ると縮む) を [LocalFormViewportHeight] で欄に渡し、欄はカーソルを
 * 見える所へ寄せ直す。キーボードの分だけ縮むのは載せる側 ([ImasFullScreenDialog] / Activity の adjustResize)。
 *
 * @param dismissKeyboardOnScroll 長い文を上下を見ながら直す欄 (歌詞) は false。閉じると入力も選んだ範囲も
 *   外れ、字を選んだまま下のボタンまで行けない。
 */
@Composable
fun ImasFormPage(
    modifier: Modifier = Modifier,
    scrollState: ScrollState = rememberScrollState(),
    dismissKeyboardOnScroll: Boolean = true,
    content: @Composable ColumnScope.() -> Unit
) {
    val keyboard = LocalSoftwareKeyboardController.current
    val focus = LocalFocusManager.current
    var viewportHeight by remember { mutableIntStateOf(0) }
    // 指が画面に触れているか。欄にフォーカスしたときの「見える所まで送る」(bringIntoView) も
    // NestedScrollSource.UserInput で流れてくるので、指で引いたときだけ閉じるにはこれで見分ける。
    // 見分けないと、キーボードが上がって欄を送った瞬間にキーボードを閉じてしまい、下の方の欄に
    // 打てなくなる (2.12.0 のお題の作成で、題の欄が見本と種類の下へ下がって起きた)。
    val touching = remember { BooleanArray(1) }
    val dismissOnDrag = remember(keyboard, focus, dismissKeyboardOnScroll) {
        object : NestedScrollConnection {
            override fun onPreScroll(available: Offset, source: NestedScrollSource): Offset {
                if (dismissKeyboardOnScroll && touching[0] && source == NestedScrollSource.UserInput && abs(available.y) > 0f) {
                    keyboard?.hide()
                    focus.clearFocus()
                }
                return Offset.Zero
            }
        }
    }
    CompositionLocalProvider(LocalImasBackdrop provides ImasBackdrop.GROUPED, LocalFormViewportHeight provides viewportHeight) {
        Box(modifier.fillMaxSize().background(DS.bg).onSizeChanged { viewportHeight = it.height }) {
            ReadableWidth { readable ->
                Column(
                    Modifier
                        .fillMaxSize()
                        .pointerInput(Unit) {
                            // 消費はせず、押しているかだけを先に (Initial) 見る。
                            awaitPointerEventScope {
                                while (true) {
                                    val event = awaitPointerEvent(PointerEventPass.Initial)
                                    touching[0] = event.changes.any { it.pressed }
                                }
                            }
                        }
                        .nestedScroll(dismissOnDrag)
                        .verticalScroll(scrollState)
                        .padding(readable)
                        .padding(horizontal = DS.Space.screen)
                        .padding(top = DS.Space.gap, bottom = DS.Space.section),
                    verticalArrangement = Arrangement.spacedBy(DS.Space.gapLoose),
                    content = content
                )
            }
        }
    }
}

/**
 * [ImasFormPage] の見えている高さ (px)。キーボードが出て窓が縮むと変わる。欄はこれが変わったら
 * カーソルを見える所へ寄せ直す (フォーカスした時点ではまだキーボードが上がりきっていない)。
 */
private val LocalFormViewportHeight = staticCompositionLocalOf { 0 }

// MARK: - 欄のまとまり

/**
 * 欄をまとめる 1 枚の紙 (iOS `ImasFormCard`)。欄 ([ImasFormField] の仲間) を縦に並べる。欄の間は切り取り線。
 */
@Composable
fun ImasFormCard(modifier: Modifier = Modifier, content: @Composable ColumnScope.() -> Unit) {
    val shape = RoundedCornerShape(DS.rCard)
    Column(
        modifier
            .fillMaxWidth()
            .imasSurface(shape)
            .clip(shape)
            // 欄はそれぞれ上に切り取り線を引く。1 つ目の欄の線 (紙の上端) だけを隠す。
            .drawWithContent {
                clipRect(top = 2.dp.toPx()) { this@drawWithContent.drawContent() }
            },
        content = content
    )
}

// MARK: - 欄

/**
 * 欄 1 つ (iOS `ImasFormField`)。上に印字の見出し、下に値。値は自由に組める (入力・文字・選択)。
 * 中身の文字の既定は見出しの書体 17 の太字・墨。
 *
 * @param imprint 見出しの前の英字 (「DATE」)。日本語の見出しの前に「DATE · 日程」と並ぶ。
 * @param error 欄の下の誤り (「URL の形になっていません」)。
 */
@Composable
fun ImasFormField(
    label: String,
    modifier: Modifier = Modifier,
    imprint: String? = null,
    icon: ImageVector? = null,
    error: String? = null,
    // 文言を足さずに欄だけ朱にしたい時 (空白だけの必須欄など)。error と立てても良いが、
    // 別に文を出したくない呼び出しのために分けている。
    isError: Boolean = false,
    content: @Composable () -> Unit
) {
    val perforation = DS.perforation
    val labelColor = if (isError) DS.danger else DS.ink2
    Column(
        modifier
            .fillMaxWidth()
            .drawWithContent {
                drawContent()
                // 上の切り取り線 (左の余白から)。
                drawImasDash(
                    start = Offset(16.dp.toPx(), 0.5.dp.toPx()),
                    end = Offset(size.width, 0.5.dp.toPx()),
                    color = perforation,
                    width = 1.dp.toPx()
                )
            }
            .padding(horizontal = 16.dp, vertical = 12.dp),
        verticalArrangement = Arrangement.spacedBy(6.dp)
    ) {
        Row(
            // 見出しとして読ませる (前は clearAndSetSemantics で丸ごと消えていて、スワイプ閲覧でも
            // 見出し単位の移動でも読まれなかった)。見た目は変えない。
            Modifier.semantics(mergeDescendants = true) { heading() },
            horizontalArrangement = Arrangement.spacedBy(6.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            if (icon != null) {
                Icon(icon, contentDescription = null, tint = labelColor, modifier = Modifier.size(with(LocalDensity.current) { 12.sp.toDp() }))
            }
            Text(
                listOfNotNull(imprint, label).joinToString(" · "),
                style = ImasTextRole.IMPRINT.style,
                color = labelColor,
                maxLines = 1
            )
        }
        CompositionLocalProvider(
            LocalTextStyle provides ImasType.heading(17.sp, FontWeight.Bold),
            LocalContentColor provides DS.ink
        ) {
            content()
        }
        if (error != null) {
            Text(error, style = ImasType.text(13.sp, FontWeight.SemiBold), color = DS.danger)
        }
    }
}

/** 欄の入力の地 (飾りの無い 1 行・複数行の入力)。誘いの文は入力が空のときだけ灰色で出す。 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun FormInput(
    value: TextFieldValue,
    onValueChange: (TextFieldValue) -> Unit,
    prompt: String,
    style: TextStyle,
    label: String,
    modifier: Modifier = Modifier,
    singleLine: Boolean = true,
    minLines: Int = 1,
    enabled: Boolean = true,
    keyboardOptions: KeyboardOptions = KeyboardOptions.Default,
    keyboardActions: KeyboardActions = KeyboardActions.Default
) {
    val ink = DS.ink
    // 複数行の欄は、カーソル (選んでいる範囲の終わり) が見える所までページを送る。Compose の欄は
    // フォーカスした時しか送らないので、改行・矢印キーで下へ進むとキーボードの下に潜り、
    // キーボードが上がりきって見える高さが縮んだ時にも隠れたままになる。
    val bringIntoView = remember { BringIntoViewRequester() }
    var layout by remember { mutableStateOf<TextLayoutResult?>(null) }
    var isFocused by remember { mutableStateOf(false) }
    val viewportHeight = LocalFormViewportHeight.current
    if (!singleLine) {
        LaunchedEffect(isFocused, value.selection, layout, viewportHeight) {
            val textLayout = layout
            if (!isFocused || textLayout == null) return@LaunchedEffect
            val end = value.selection.end.coerceIn(0, textLayout.layoutInput.text.length)
            val cursor = textLayout.getCursorRect(end)
            // 前後 1 行ずつ余白を持たせ、カーソルの行が見える範囲の縁に貼り付かないようにする。
            bringIntoView.bringIntoView(cursor.copy(top = cursor.top - cursor.height, bottom = cursor.bottom + cursor.height))
        }
    }
    BasicTextField(
        value = value,
        onValueChange = onValueChange,
        modifier = modifier
            .bringIntoViewRequester(bringIntoView)
            .onFocusChanged { isFocused = it.hasFocus }
            .semantics { contentDescription = label },
        onTextLayout = { layout = it },
        textStyle = style.copy(color = ink),
        singleLine = singleLine,
        minLines = minLines,
        enabled = enabled,
        keyboardOptions = keyboardOptions,
        keyboardActions = keyboardActions,
        cursorBrush = SolidColor(ink),
        decorationBox = { inner ->
            Box {
                if (value.text.isEmpty()) {
                    Text(prompt, style = style, color = DS.ink3, maxLines = if (singleLine) 1 else Int.MAX_VALUE)
                }
                inner()
            }
        }
    )
}

/** 外から渡された文字と、手元の入力 (選択・変換中の文字を含む) を揃える。 */
@Composable
private fun rememberFieldValue(text: String): androidx.compose.runtime.MutableState<TextFieldValue> {
    val state = remember { mutableStateOf(TextFieldValue(text, TextRange(text.length))) }
    if (state.value.text != text) {
        state.value = TextFieldValue(text, TextRange(text.length))
    }
    return state
}

/**
 * 1 行の入力の欄 (iOS `ImasFormTextField`)。
 *
 * @param isTitle 題の欄 (ライブ名など) は大きく組み、長いときは折り返す。
 * @param limit 文字数の上限。渡すと入力の下に「N / 上限」を出し、超えたら朱にする
 *   (タグ名など、短い 1 行の値で上限を示したい欄)。
 * @param count 数え方を呼び出し側が決めるとき。null なら見た目の文字数 ([graphemeCount])。
 * @param countUnit 「N / 上限」の後に付ける単位 (「文字」等)。既定は無し (今の呼び出しのまま)。
 * @param isError 文言を足さずに欄・文字数を朱にしたい時 (空白だけの必須欄など)。
 * @param prefix 入力の前に薄く置く固定の字 (書き手の ID の「@」)。
 * @param isIdentifier ID・URL のような英数字の値。大文字にせず、変換の候補も出さない。
 * @param enabled 打てなくする (変えられない期間の ID など)。
 * @param autofocus 開いたら自動でキーボードを出す。
 * @param onDone キーボードの「完了」。
 */
@Composable
fun ImasFormTextField(
    label: String,
    text: String,
    onTextChange: (String) -> Unit,
    modifier: Modifier = Modifier,
    imprint: String? = null,
    icon: ImageVector? = null,
    prompt: String? = null,
    error: String? = null,
    isError: Boolean = false,
    keyboardType: KeyboardType = KeyboardType.Text,
    isTitle: Boolean = false,
    limit: Int? = null,
    count: Int? = null,
    countUnit: String = "",
    prefix: String? = null,
    isIdentifier: Boolean = false,
    enabled: Boolean = true,
    autofocus: Boolean = false,
    onDone: (() -> Unit)? = null
) {
    var field by rememberFieldValue(text)
    val focus = remember { FocusRequester() }
    LaunchedEffect(autofocus) { if (autofocus && enabled) focus.requestFocus() }
    val style = if (isTitle) ImasType.heading(22.sp, FontWeight.ExtraBold) else ImasType.heading(17.sp, FontWeight.Bold)
    ImasFormField(label = label, modifier = modifier, imprint = imprint, icon = icon, error = error, isError = isError) {
        Column(horizontalAlignment = Alignment.End, verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)) {
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                if (prefix != null) {
                    Text(prefix, style = style, color = DS.ink2, modifier = Modifier.clearAndSetSemantics {})
                }
                FormInput(
                    value = field,
                    onValueChange = {
                        field = it
                        if (it.text != text) onTextChange(it.text)
                    },
                    prompt = prompt ?: label,
                    style = style,
                    label = label,
                    modifier = Modifier.weight(1f).focusRequester(focus),
                    singleLine = !isTitle,
                    enabled = enabled,
                    keyboardOptions = if (isIdentifier) {
                        KeyboardOptions(
                            capitalization = KeyboardCapitalization.None,
                            autoCorrectEnabled = false,
                            keyboardType = KeyboardType.Ascii,
                            imeAction = ImeAction.Done
                        )
                    } else {
                        KeyboardOptions(keyboardType = keyboardType, imeAction = ImeAction.Done)
                    },
                    keyboardActions = onDone?.let { done -> KeyboardActions(onDone = { done() }) } ?: KeyboardActions.Default
                )
            }
            if (limit != null) {
                val n = count ?: graphemeCount(text)
                Text(
                    "$n / $limit$countUnit",
                    style = ImasType.mono(11.sp),
                    color = if (n > limit || isError) DS.danger else DS.ink3
                )
            }
        }
    }
}

/**
 * 複数行の入力の欄 (iOS `ImasFormTextArea`。メモ・感想・説明)。
 *
 * @param limit 文字数の上限。渡すと「N / 上限」を右下に出し、超えたら朱にする。
 * @param count 数え方を呼び出し側が決めるとき (サーバと同じ数え方はコアの `inputLength`)。null なら文字の数。
 * @param countUnit 「N / 上限」の後に付ける単位 (「文字」等)。既定は無し (今の呼び出しのまま)。
 * @param autofocus 開いたら自動でキーボードを出す (返信シートなど、すぐ打ち始めてほしい欄)。
 */
@Composable
fun ImasFormTextArea(
    label: String,
    text: String,
    onTextChange: (String) -> Unit,
    prompt: String,
    modifier: Modifier = Modifier,
    imprint: String? = "MEMO",
    icon: ImageVector? = Icons.AutoMirrored.Outlined.Notes,
    limit: Int? = null,
    count: Int? = null,
    countUnit: String = "",
    autofocus: Boolean = false
) {
    var field by rememberFieldValue(text)
    val focus = remember { FocusRequester() }
    LaunchedEffect(autofocus) { if (autofocus) focus.requestFocus() }
    val minHeight = with(LocalDensity.current) { 88.sp.toDp() }
    ImasFormField(label = label, modifier = modifier, imprint = imprint, icon = icon) {
        Column(horizontalAlignment = Alignment.End, verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)) {
            FormInput(
                value = field,
                onValueChange = {
                    field = it
                    if (it.text != text) onTextChange(it.text)
                },
                prompt = prompt,
                style = ImasTextRole.BODY.style,
                label = label,
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(min = minHeight)
                    .focusRequester(focus),
                singleLine = false,
                minLines = 3
            )
            if (limit != null) {
                val n = count ?: graphemeCount(text)
                Text(
                    "$n / $limit$countUnit",
                    style = ImasType.mono(11.sp),
                    color = if (n > limit) DS.danger else DS.ink3
                )
            }
        }
    }
}

/**
 * 複数行の入力の欄で、選んでいる範囲を外から読める形 (iOS `ImasFormSelectableTextArea` の移植。
 * 歌詞の読み仮名を選んだ字に付けるなど)。見た目は [ImasFormTextArea] と同じ。呼び出し側が
 * [TextFieldValue] (選択を含む) をそのまま持ち、変化をそのまま受け取る。
 * [selectionActions] は字を選んだときのメニューに足す項目 (「ルビ」など)。
 */
@Composable
fun ImasFormSelectableTextArea(
    label: String,
    value: TextFieldValue,
    onValueChange: (TextFieldValue) -> Unit,
    prompt: String,
    modifier: Modifier = Modifier,
    imprint: String? = "MEMO",
    icon: ImageVector? = Icons.AutoMirrored.Outlined.Notes,
    selectionActions: List<ImasTextSelectionAction> = emptyList()
) {
    val minHeight = with(LocalDensity.current) { 88.sp.toDp() }
    val view = LocalView.current
    val currentValue by rememberUpdatedState(value)
    val toolbar = remember(view) { ImasTextSelectionToolbar(view, selectionActions) { currentValue.selection } }
    toolbar.actions = selectionActions
    ImasFormField(label = label, modifier = modifier, imprint = imprint, icon = icon) {
        CompositionLocalProvider(LocalTextToolbar provides if (selectionActions.isEmpty()) LocalTextToolbar.current else toolbar) {
            FormInput(
                value = value,
                onValueChange = onValueChange,
                prompt = prompt,
                style = ImasTextRole.BODY.style,
                label = label,
                modifier = Modifier.fillMaxWidth().heightIn(min = minHeight),
                singleLine = false,
                minLines = 3
            )
        }
    }
}

/** 見た目の文字の数 (絵文字や結合文字も 1 つ。iOS の `String.count` と同じ数え方)。 */
internal fun graphemeCount(text: String): Int {
    if (text.isEmpty()) return 0
    val iterator = BreakIterator.getCharacterInstance()
    iterator.setText(text)
    var n = 0
    while (iterator.next() != BreakIterator.DONE) n++
    return n
}

/**
 * オン・オフの欄 (iOS `ImasFormToggle`)。欄のどこを押しても切り替わる。
 *
 * @param title 値の文言 (「開演 1 時間前に知らせる」)。
 */
@Composable
fun ImasFormToggle(
    label: String,
    title: String,
    isOn: Boolean,
    onCheckedChange: (Boolean) -> Unit,
    modifier: Modifier = Modifier,
    imprint: String? = null,
    icon: ImageVector? = null
) {
    val haptics = rememberImasHaptics()
    ImasFormField(
        label = label,
        modifier = modifier.toggleable(value = isOn, role = Role.Switch) {
            haptics.selection()
            onCheckedChange(it)
        },
        imprint = imprint,
        icon = icon
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(title, style = ImasType.heading(15.sp, FontWeight.SemiBold), color = DS.ink, modifier = Modifier.weight(1f))
            ImasSwitch(checked = isOn, onCheckedChange = null)
        }
    }
}

/**
 * 押して選択・別のシートへ行く欄 (iOS `ImasFormLink`)。値と矢印。値が無いときは灰色の誘い。
 */
@Composable
fun ImasFormLink(
    label: String,
    value: String?,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    imprint: String? = null,
    icon: ImageVector? = null,
    placeholder: String = L10n.Design.pick.resolve()
) {
    val shown = value ?: placeholder
    ImasFormField(
        label = label,
        modifier = modifier
            .clearAndSetSemantics {
                contentDescription = "$label、$shown"
                role = Role.Button
                onClick { onClick(); true }
            }
            .imasRowPress(onClick = onClick),
        imprint = imprint,
        icon = icon
    ) {
        Row(horizontalArrangement = Arrangement.spacedBy(DS.Space.gap), verticalAlignment = Alignment.CenterVertically) {
            Text(shown, color = if (value == null) DS.ink3 else DS.ink, modifier = Modifier.weight(1f))
            Icon(
                Icons.AutoMirrored.Filled.KeyboardArrowRight,
                contentDescription = null,
                tint = DS.ink3,
                modifier = Modifier.size(with(LocalDensity.current) { 16.sp.toDp() })
            )
        }
    }
}

/** 金額の桁区切り (「9,900」)。 */
private fun formatAmount(amount: Int?): String =
    amount?.let { NumberFormat.getIntegerInstance(Locale.JAPAN).format(it) } ?: ""

/**
 * 金額の欄 (iOS `ImasFormAmount`)。「¥」と細長い数字。入力は数字のキーボード。欄のどこを押しても入力できる。
 * 外から [amount] が書き換わったとき (券種の選び直しなど) も欄が追う。
 *
 * @param note 右に添える補足 (「一般 指定席」)。
 */
@Composable
fun ImasFormAmount(
    label: String,
    amount: Int?,
    onAmountChange: (Int?) -> Unit,
    modifier: Modifier = Modifier,
    imprint: String? = "PRICE",
    icon: ImageVector? = Icons.Outlined.ConfirmationNumber,
    note: String? = null
) {
    var field by remember { mutableStateOf(formatAmount(amount).let { TextFieldValue(it, TextRange(it.length)) }) }
    // 32bit Int に収まらない数字 (2,147,483,648 以上) を打ち続けているとき。欄の数字は残したまま文言で知らせる。
    var isTooLarge by remember { mutableStateOf(false) }
    // 外から amount が変わったら欄を追わせる。自分の入力で既に揃っているときは書き直さない。
    LaunchedEffect(amount) {
        val formatted = formatAmount(amount)
        if (formatted != field.text) field = TextFieldValue(formatted, TextRange(formatted.length))
        isTooLarge = false
    }
    val focus = remember { FocusRequester() }
    val style = ImasNumeralSize.LARGE.style
    val measurer = rememberTextMeasurer()
    val density = LocalDensity.current
    // 数字の幅だけの欄にする (iOS `.fixedSize()`)。空なら「0」の幅。
    val width: Dp = with(density) { measurer.measure(field.text.ifEmpty { "0" }, style).size.width.toDp() } + 2.dp
    ImasFormField(
        label = label,
        modifier = modifier,
        imprint = imprint,
        icon = icon,
        error = if (isTooLarge) L10n.Design.amountTooLarge.resolve() else null,
        isError = isTooLarge
    ) {
        Row(
            Modifier
                .fillMaxWidth()
                .clickable(interactionSource = remember { MutableInteractionSource() }, indication = null) {
                    focus.requestFocus()
                },
            horizontalArrangement = Arrangement.spacedBy(6.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text("¥", style = ImasType.heading(18.sp, FontWeight.Bold), color = DS.ink2, modifier = Modifier.alignByBaseline())
            FormInput(
                value = field,
                onValueChange = { next ->
                    val digits = next.text.filter(Char::isDigit)
                    val parsed = digits.toIntOrNull()
                    if (parsed == null && digits.isNotEmpty()) {
                        // 桁あふれ: 確定済みの amount は動かさず、打った数字だけそのまま見せる。
                        isTooLarge = true
                        field = TextFieldValue(digits, TextRange(digits.length))
                    } else {
                        isTooLarge = false
                        val formatted = formatAmount(parsed)
                        field = TextFieldValue(formatted, TextRange(formatted.length))
                        if (parsed != amount) onAmountChange(parsed)
                    }
                },
                prompt = "0",
                style = style,
                label = label,
                modifier = Modifier
                    .width(width)
                    .alignByBaseline()
                    .focusRequester(focus),
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number, imeAction = ImeAction.Done)
            )
            Spacer(Modifier.weight(1f).widthIn(min = DS.Space.gap))
            if (note != null) {
                Text(note, style = ImasType.text(13.sp), color = DS.ink2, maxLines = 1, modifier = Modifier.alignByBaseline())
            }
        }
    }
}

// MARK: - 大きな札から選ぶ

/** 札の並べ方 (iOS `ImasChoiceCards.Style`)。 */
enum class ImasChoiceCardsStyle {
    /** 横に並ぶ等幅の札 (2〜4 個)。 */
    GRID,

    /** 縦に積む全幅の行 (4 個以上・説明が長いモード選択)。 */
    ROW,

    /** 大きな数字 + 単位だけの札 (問題数・時間の選択)。 */
    NUMERAL
}

/** 札 1 枚 (iOS `ImasChoiceCards.Choice`)。 */
@Immutable
data class ImasChoice<T>(
    val value: T,
    val title: String,
    val icon: ImageVector? = null,
    val subtitle: String? = null
)

/**
 * 大きな札から 1 つ選ぶ (iOS `ImasChoiceCards`。参加のしかた・遊び方の種類)。
 * 選んだ札は紙の面に墨の縁で囲み、右上に ✓。
 *
 * @param hapticsOnExternalChange 既定は true (選択値が変わるたびに触覚、札を押した時も含む)。
 * スライダーなど部品の外から [selection] が連続して変わる画面では false を渡し、
 * 札を押した時だけ触覚を鳴らす (値が動くたびに鳴るのを防ぐ)。
 */
@Composable
fun <T> ImasChoiceCards(
    choices: List<ImasChoice<T>>,
    selection: T,
    onSelect: (T) -> Unit,
    modifier: Modifier = Modifier,
    style: ImasChoiceCardsStyle = ImasChoiceCardsStyle.GRID,
    hapticsOnExternalChange: Boolean = true
) {
    val haptics = rememberImasHaptics()
    if (hapticsOnExternalChange) {
        var last by remember { mutableStateOf(selection) }
        LaunchedEffect(selection) {
            if (selection != last) {
                last = selection
                haptics.selection()
            }
        }
    }
    val density = LocalDensity.current
    val height = with(density) { 76.sp.toDp() }
    val rowHeight = with(density) { 56.sp.toDp() }
    val onCardSelect: (T) -> Unit = { value ->
        if (!hapticsOnExternalChange) haptics.selection()
        onSelect(value)
    }
    when (style) {
        ImasChoiceCardsStyle.GRID, ImasChoiceCardsStyle.NUMERAL -> Row(
            modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(DS.Space.gap),
            verticalAlignment = Alignment.CenterVertically
        ) {
            choices.forEach { choice ->
                ChoiceCard(choice, choice.value == selection, style, height, Modifier.weight(1f)) { onCardSelect(choice.value) }
            }
        }
        ImasChoiceCardsStyle.ROW -> Column(modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
            choices.forEach { choice ->
                ChoiceCard(choice, choice.value == selection, style, rowHeight, Modifier.fillMaxWidth()) { onCardSelect(choice.value) }
            }
        }
    }
}

@Composable
private fun <T> ChoiceCard(
    choice: ImasChoice<T>,
    on: Boolean,
    style: ImasChoiceCardsStyle,
    minHeight: Dp,
    modifier: Modifier,
    onClick: () -> Unit
) {
    val shape = RoundedCornerShape(DS.rControl(minHeight) - 6.dp)
    val fg = if (on) DS.ink else DS.ink2
    Box(
        modifier
            .semantics { selected = on }
            .imasPress(onClick = onClick)
            .heightIn(min = minHeight)
            .background(if (on) DS.surface else Color.Transparent, shape)
            .border(if (on) 2.dp else 1.5.dp, if (on) DS.ink else DS.line, shape),
        contentAlignment = Alignment.Center
    ) {
        CompositionLocalProvider(LocalContentColor provides fg) {
            ChoiceLabel(choice, on, style)
        }
        if (on) {
            Icon(
                Icons.Filled.CheckCircle,
                contentDescription = null,
                tint = DS.ink,
                modifier = Modifier
                    .align(Alignment.TopEnd)
                    .padding(8.dp)
                    .size(with(LocalDensity.current) { 20.sp.toDp() })
            )
        }
    }
}

@Composable
private fun <T> ChoiceLabel(choice: ImasChoice<T>, on: Boolean, style: ImasChoiceCardsStyle) {
    val fg = LocalContentColor.current
    when (style) {
        ImasChoiceCardsStyle.GRID -> Column(
            Modifier.padding(vertical = DS.Space.gap, horizontal = DS.Space.gapTight),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(6.dp)
        ) {
            if (choice.icon != null) {
                Icon(choice.icon, contentDescription = null, tint = fg, modifier = Modifier.size(with(LocalDensity.current) { 22.sp.toDp() }))
            }
            Text(choice.title, style = ImasType.heading(14.sp, FontWeight.ExtraBold), color = DS.ink, maxLines = 1)
            if (choice.subtitle != null) {
                Text(choice.subtitle, style = ImasType.text(11.sp), color = DS.ink2, maxLines = 1)
            }
        }
        ImasChoiceCardsStyle.NUMERAL -> Column(
            Modifier.padding(vertical = DS.Space.gap),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(2.dp)
        ) {
            Text(choice.title, style = ImasNumeralSize.MEDIUM.style, color = fg, maxLines = 1)
            if (choice.subtitle != null) {
                Text(choice.subtitle, style = ImasType.text(11.sp, FontWeight.Bold), color = fg, maxLines = 1)
            }
        }
        ImasChoiceCardsStyle.ROW -> Row(
            Modifier
                .fillMaxWidth()
                .padding(horizontal = DS.Space.card, vertical = DS.Space.gap),
            horizontalArrangement = Arrangement.spacedBy(DS.Space.rowGap),
            verticalAlignment = Alignment.CenterVertically
        ) {
            if (choice.icon != null) {
                ImasIconTile(choice.icon, size = ImasIconTileSize.S36, tone = if (on) ImasIconTileTone.SOLID else ImasIconTileTone.THEMED)
            }
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text(choice.title, style = ImasType.heading(15.sp, FontWeight.Bold), color = fg)
                if (choice.subtitle != null) {
                    Text(choice.subtitle, style = ImasType.text(12.sp), color = if (on) DS.ink2 else DS.ink3, maxLines = 2)
                }
            }
        }
    }
}

// MARK: - 固定の見本

/**
 * 編集シートの上に固定する見本 (iOS `ImasPinnedPreview` / `.imasPinnedPreview { … }` の移植)。
 * 高さの決まった枠に、見本を本来の幅で組んでから縮めて収める。見本をスクロールの中に置くと、写真や
 * リンクを足すたびに見本の背が変わって下の欄がずれる (実機で「操作するたびにレイアウトがずれる」と
 * 指摘された)。枠の高さは変わらないので、欄は動かない。押すと原寸の見本をシートで開く。
 *
 * 呼び出し側は欄 (`ImasFormCard` 等) をこれとは別にスクロールさせること (このまま上に固定したまま、
 * 欄だけ `Modifier.weight(1f).verticalScroll(...)` で動かす)。見本が変わってもアニメーションは付けない。
 *
 * [full] は原寸のシートに出す見本 (省けば [content])。見本が書き出しの取っ手 (`ShareCardCapture`) を持つときは、
 * 原寸の側には別の取っ手で組んだものを渡す (1 つの取っ手を 2 か所で描かない)。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ImasPinnedPreview(
    modifier: Modifier = Modifier,
    full: (@Composable () -> Unit)? = null,
    content: @Composable () -> Unit
) {
    var showsFull by remember { mutableStateOf(false) }
    Column(modifier.fillMaxWidth().background(DS.bg)) {
        ImasPinnedPreviewBox(
            Modifier
                .padding(horizontal = DS.Space.screen, vertical = DS.Space.gap)
                .clickable(onClickLabel = L10n.Design.previewOpenFullA11y.resolve(), role = Role.Button) { showsFull = true },
            content
        )
        ImasPerforation()
    }
    if (showsFull) {
        ModalBottomSheet(
            onDismissRequest = { showsFull = false },
            sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
            containerColor = DS.bg
        ) {
            Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(bottom = DS.Space.section)) {
                ImasSheetToolbar(ImasSheetToolbarKind.Read(onClose = { showsFull = false }))
                Box(Modifier.padding(horizontal = DS.Space.screen, vertical = DS.Space.gap)) { (full ?: content)() }
            }
        }
    }
}

/**
 * 見本を本来の幅で組んでから、枠の高さに収まるよう一様に縮める (横も同じ比で縮むので、縮んだ見本は
 * 枠の中で中央寄せになる)。枠の高さは [LocalDensity] の文字の大きさで決まる (iOS の
 * `@ScaledMetric(relativeTo: .body)` 相当)。
 */
@Composable
private fun ImasPinnedPreviewBox(modifier: Modifier = Modifier, content: @Composable () -> Unit) {
    val boxHeight = with(LocalDensity.current) { 230.sp.toDp() }
    SubcomposeLayout(modifier.fillMaxWidth().height(boxHeight).clipToBounds()) { constraints ->
        val fullWidth = Constraints(minWidth = constraints.maxWidth, maxWidth = constraints.maxWidth)
        val placeable = subcompose("pinnedPreview", content).first().measure(fullWidth)
        val contentHeight = placeable.height.coerceAtLeast(1)
        val scale = minOf(1f, constraints.maxHeight.toFloat() / contentHeight.toFloat())
        val scaledWidth = (placeable.width * scale).roundToInt()
        layout(constraints.maxWidth, constraints.maxHeight) {
            placeable.placeWithLayer((constraints.maxWidth - scaledWidth) / 2, 0) {
                scaleX = scale
                scaleY = scale
                transformOrigin = TransformOrigin(0f, 0f)
            }
        }
    }
}
