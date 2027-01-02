package com.fugaif.imaslivedb.ui.designsystem

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.FilterList
import androidx.compose.material.icons.filled.ThumbUp
import androidx.compose.material.icons.filled.UnfoldMore
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.fugaif.imaslivedb.data.image.GalleryKind
import com.fugaif.imaslivedb.data.model.ImasUnit
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.ui.theme.ImasTheme
import com.fugaif.imaslivedb.ui.theme.ImasType
import com.fugaif.imaslivedb.ui.theme.LocalImasColors
import com.fugaif.imaslivedb.ui.theme.imasPress
import uniffi.imas_core.UnitEmblemStyle
import uniffi.imas_core.unitEmblemStyle
import uniffi.imas_core.unitFaceGrid
import uniffi.imas_core.unitFaceLineSize
import uniffi.imas_core.unitGatherLayout
import uniffi.imas_core.unitStripeColors

// =============================================================================
// みんなの投票の部品 (docs/DESIGN_SYSTEM.md §6.18〜§6.21)。iOS `Community/ImasPollParts.swift` の移植。
//
// ImasVoteTray     投票券の帯。画面の下に固定し、券 3 枚 (使った分は点線の空き枠)・残り N 票・「候補を足す」。
// ImasUnitFace     ユニットの顔。端末の画像が最優先、無ければ 48dp 以上は「集合」(メンバーの判子を円に寄せる)、
//                  未満は「縞」(メンバー色の縦縞の円)。どちらにするか・並べ方・縞の色はコア
//                  (`unitEmblemStyle` / `unitGatherLayout` / `unitStripeColors`)。
// ImasUnitMembers  ユニット全員の顔 (お題の結果)。表彰台は枠の中に、ランキングの行は折り返して並べ、1 人も省かない。
//                  並べ方と大きさはコア (`unitFaceGrid` / `unitFaceLineSize`)。
// ImasPairAvatar   ペア (アイドル 2 人) の顔。2 人のアイコン (写真か判子) を斜めに重ねる。
// ImasFaceStack    顔を 3 つ重ねたもの。締切まで順位を伏せるお題の行で、選べる候補を見せる。
// ImasSubjectPlate 主役の名札。お題の頭に置き、押すと主役の詳細へ。
// ImasHeaderMenu   区画の見出しの右に置く絞り込みのメニュー (記号 + 今の値)。
// =============================================================================

// MARK: - 投票券の帯

/**
 * 投票券の帯。開催中のお題の詳細の下に固定する。
 *
 * - 用途: 自分の残りの票と「候補を足す」をいつも見せる (ランキングをスクロールしても消えない)。
 * - 使わない: 締切後 (帯を出さない) / 未ログイン ([ImasSignInPrompt])。
 * - 構成: [券 × total (使った分は点線の空き枠)] [残り N 票] …… [＋ 候補を足す]。上に切り取り線、面は `DS.surface`。
 * - 状態: [onAdd] が null なら「候補を足す」を出さない (指定候補のお題・残り 0)。[message] は失敗の一言 (朱)。
 *
 * @param remainingLabel 「残り 2 票」/「投票済み」(コアの `pollVoteTray`)。
 */
@Composable
fun ImasVoteTray(
    total: Int,
    used: Int,
    remainingLabel: String,
    modifier: Modifier = Modifier,
    addTitle: String = L10n.Design.pollAddCandidate.resolve(),
    isBusy: Boolean = false,
    message: String? = null,
    onAdd: (() -> Unit)? = null
) {
    Column(
        modifier
            .fillMaxWidth()
            .background(DS.surface)
            .semantics(mergeDescendants = true) { contentDescription = remainingLabel }
    ) {
        ImasPerforation(color = DS.perforation)
        Column(
            Modifier
                .fillMaxWidth()
                .padding(horizontal = DS.Space.screen, vertical = DS.Space.gap),
            verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)
        ) {
            Row(horizontalArrangement = Arrangement.spacedBy(DS.Space.gap), verticalAlignment = Alignment.CenterVertically) {
                Row(
                    Modifier.clearAndSetSemantics { },
                    horizontalArrangement = Arrangement.spacedBy(DS.Space.gapTight)
                ) {
                    repeat(maxOf(total, 0)) { index -> VoteTicket(used = index < used) }
                }
                Text(
                    remainingLabel,
                    style = ImasTextRole.ROW_LABEL.style,
                    color = DS.ink,
                    maxLines = 1,
                    modifier = Modifier.weight(1f)
                )
                if (onAdd != null) {
                    ImasButton(
                        title = addTitle,
                        onClick = onAdd,
                        icon = Icons.Filled.Add,
                        role = ImasButtonRole.SECONDARY,
                        size = ImasButtonSize.SMALL,
                        isLoading = isBusy,
                        enabled = !isBusy
                    )
                }
            }
            if (message != null) {
                Text(message, style = ImasTextRole.NOTE.style, color = DS.danger)
            }
        }
    }
}

/** 選んだ数の帯 (iOS `ImasPickTray`)。まとめて選ぶ画面の下に固定する (「3公演 · 候補 94曲」)。[message] は選べなかったときの一言 (朱)。 */
@Composable
fun ImasPickTray(text: String, modifier: Modifier = Modifier, message: String? = null) {
    Column(modifier.fillMaxWidth().background(DS.surface).semantics(mergeDescendants = true) { }) {
        ImasPerforation(color = DS.perforation)
        Column(
            Modifier.fillMaxWidth().padding(horizontal = DS.Space.screen, vertical = DS.Space.gap),
            verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)
        ) {
            Text(text, style = ImasTextRole.ROW_LABEL.style, color = DS.ink)
            if (message != null) Text(message, style = ImasTextRole.NOTE.style, color = DS.danger)
        }
    }
}

/** 券 1 枚。残っている券は墨の線の紙、使った券は点線の空き枠。 */
@Composable
private fun VoteTicket(used: Boolean) {
    val shape = RoundedCornerShape(DS.rTag)
    val dash = DS.ink3
    if (used) {
        Box(
            Modifier
                .size(width = 22.dp, height = 30.dp)
                .drawBehind {
                    val w = 1.dp.toPx()
                    drawRoundRect(
                        color = dash,
                        topLeft = androidx.compose.ui.geometry.Offset(w / 2, w / 2),
                        size = androidx.compose.ui.geometry.Size(size.width - w, size.height - w),
                        cornerRadius = CornerRadius(DS.rTag.toPx()),
                        style = Stroke(w, pathEffect = PathEffect.dashPathEffect(floatArrayOf(3.dp.toPx(), 3.dp.toPx())))
                    )
                }
        )
    } else {
        Box(
            Modifier
                .size(width = 22.dp, height = 30.dp)
                .background(DS.ticket, shape)
                .border(1.5.dp, DS.ink, shape),
            contentAlignment = Alignment.Center
        ) {
            Icon(
                Icons.Filled.ThumbUp,
                contentDescription = null,
                tint = DS.ticketInk,
                modifier = Modifier.size(11.dp)
            )
        }
    }
}

// MARK: - ユニットの顔

/** [ImasUnitFace] と [ImasPairAvatar] に渡す 1 人ぶん (判子の名前・色・写真)。 */
data class ImasFaceMember(
    val label: String,
    val color: String? = null,
    val imageUrl: String? = null,
    val entityId: String? = null
)

/**
 * ユニットの顔。端末にユニットの画像があればそれ ([ImasUnitAvatar])、無ければメンバーから組む。
 *
 * - 用途: みんなの投票の候補・主役・一覧の行の顔。
 * - 使わない: ユニットの一覧・名札 ([ImasUnitCell] は今の [ImasUnitAvatar] のまま)。
 * - 構成: 48dp 以上は「集合」(メンバーの判子を円に寄せる。7 人以上は先頭 5 人 +「+N」)、未満は「縞」(メンバー色の縦縞)。
 * - 状態: メンバーが読めないとき・色が 1 つも無いときは [ImasUnitAvatar] (ブランド色 + 判子)。
 */
@Composable
fun ImasUnitFace(unit: ImasUnit, members: List<ImasFaceMember>, modifier: Modifier = Modifier, size: Dp = 40.dp) {
    val hasCustomImage = rememberCustomImage(unit.id, GalleryKind.UNIT) != null
    if (hasCustomImage || members.isEmpty()) {
        ImasUnitAvatar(unit, modifier, size)
        return
    }
    when (unitEmblemStyle(size.value.toDouble())) {
        UnitEmblemStyle.GATHER -> UnitGather(unit, members, modifier, size)
        UnitEmblemStyle.STRIPE -> UnitStripe(unit, members, modifier, size)
    }
}

@Composable
private fun UnitGather(unit: ImasUnit, members: List<ImasFaceMember>, modifier: Modifier, size: Dp) {
    val layout = unitGatherLayout(members.size.toUInt())
    Box(
        modifier
            .size(size)
            .clip(CircleShape)
            .background(DS.surface2)
            .border(1.dp, DS.line, CircleShape)
            .clearAndSetSemantics { contentDescription = unit.displayName }
    ) {
        layout.slots.forEachIndexed { index, slot ->
            val m = members.getOrNull(index) ?: return@forEachIndexed
            val d = size * slot.d.toFloat()
            ImasAvatar(
                label = m.label,
                seed = m.color,
                size = d,
                imageUrl = m.imageUrl,
                entityId = m.entityId,
                reservesPickRing = false,
                modifier = Modifier.offset(x = size * slot.x.toFloat() - d / 2, y = size * slot.y.toFloat() - d / 2)
            )
        }
        if (layout.overflow > 0u) {
            Text(
                "+${layout.overflow}",
                style = ImasType.mono((size.value * 0.16f).sp, FontWeight.Bold),
                color = DS.ink2,
                modifier = Modifier.offset(x = size * 0.7f, y = size * 0.72f)
            )
        }
    }
}

@Composable
private fun UnitStripe(unit: ImasUnit, members: List<ImasFaceMember>, modifier: Modifier, size: Dp) {
    val colors = unitStripeColors(members.map { it.color })
    if (colors.isEmpty()) {
        ImasUnitAvatar(unit, modifier, size)
        return
    }
    val dark = LocalImasColors.current.dark
    Row(
        modifier
            .size(size)
            .clip(CircleShape)
            .border(1.dp, DS.line, CircleShape)
            .clearAndSetSemantics { contentDescription = unit.displayName }
    ) {
        colors.forEach { hex ->
            Box(
                Modifier
                    .weight(1f)
                    .height(size)
                    .background(ImasTheme.derive(hex, dark).accent)
            )
        }
    }
}

// MARK: - ユニット全員の顔

/**
 * ユニット全員の顔を、枠の中にいちばん大きく並べる (段ごとに中央寄せ)。お題の結果の表彰台で使う (iOS `ImasUnitMembers` の `box`)。
 * 重ねず、「+N」で省かない。1 つの丸で足りる所は [ImasUnitFace]。
 */
@Composable
fun ImasUnitMembersBox(unitName: String, members: List<ImasFaceMember>, width: Dp, height: Dp, modifier: Modifier = Modifier) {
    val grid = unitFaceGrid(members.size.toUInt(), width.value.toDouble(), height.value.toDouble())
    val gap = grid.gap.dp
    Column(
        modifier.size(width, height).clearAndSetSemantics { contentDescription = unitName },
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(gap, Alignment.CenterVertically)
    ) {
        members.chunked(grid.columns.toInt()).forEach { row ->
            Row(horizontalArrangement = Arrangement.spacedBy(gap)) { row.forEach { MemberFace(it, grid.side.dp) } }
        }
    }
}

/** ユニット全員の顔を幅いっぱいに並べて折り返す。お題の結果の行の、名前の下 (iOS `ImasUnitMembers` の `line`)。 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun ImasUnitMembersLine(unitName: String, members: List<ImasFaceMember>, modifier: Modifier = Modifier) {
    val size = unitFaceLineSize(members.size.toUInt()).dp
    FlowRow(
        modifier.clearAndSetSemantics { contentDescription = unitName },
        horizontalArrangement = Arrangement.spacedBy(3.dp),
        verticalArrangement = Arrangement.spacedBy(3.dp)
    ) { members.forEach { MemberFace(it, size) } }
}

@Composable
private fun MemberFace(m: ImasFaceMember, size: Dp) {
    ImasAvatar(label = m.label, seed = m.color, size = size, imageUrl = m.imageUrl, entityId = m.entityId, reservesPickRing = false)
}

// MARK: - ペアの顔

/**
 * ペア (アイドル 2 人) の顔。1 人目を左上、2 人目を右下に重ねる (後ろの人に紙の色の縁)。
 *
 * - 用途: ペアのお題の候補の行・表彰台・主役の無い一覧の行の 1 位。
 * - 構成: [ImasAvatar] 2 つ。アイコンはいつも出す (写真か判子)。
 *
 * @param size 外形の一辺。1 人ぶんは 7 割。
 */
@Composable
fun ImasPairAvatar(first: ImasFaceMember, second: ImasFaceMember, modifier: Modifier = Modifier, size: Dp = 40.dp) {
    val d = size * 0.7f
    Box(
        modifier
            .size(size)
            .clearAndSetSemantics { contentDescription = L10n.Design.pairA11y(first = first.label, second = second.label).text() }
    ) {
        ImasAvatar(
            label = first.label, seed = first.color, size = d, imageUrl = first.imageUrl, entityId = first.entityId,
            reservesPickRing = false
        )
        Box(Modifier.offset(x = size - d, y = size - d).background(DS.surface, CircleShape).padding(1.5.dp)) {
            ImasAvatar(
                label = second.label, seed = second.color, size = d, imageUrl = second.imageUrl, entityId = second.entityId,
                reservesPickRing = false
            )
        }
    }
}

// MARK: - 重ねた顔

/** [ImasFaceStack] の顔の形。 */
enum class ImasFaceStackShape { ROUND, SQUARE }

/**
 * 顔を 3 つまで重ねる。1 つだけの顔 (1 位・主役) と見分けがつくので、順位を伏せたお題の行で
 * 「この中から選ぶ」を見せるのに使う。
 *
 * - 用途: 締切まで順位を伏せるお題の一覧の行 (投票する前)。
 * - 構成: 円い顔は上に 1 つ・下に 2 つ、四角い絵 (ジャケ) は左上から右下へずらす。手前ほど若い番号で、
 *   重なる境に紙の色の縁を付ける。1 つか 2 つしか無いときは、そのぶん大きくする。
 * - 使わない: 2 人の組そのもの ([ImasPairAvatar])・ユニット ([ImasUnitFace])。
 *
 * @param face 何番目の顔を、一辺いくつで描くか。
 */
@Composable
fun ImasFaceStack(
    count: Int,
    modifier: Modifier = Modifier,
    shape: ImasFaceStackShape = ImasFaceStackShape.ROUND,
    face: @Composable (index: Int, size: Dp) -> Unit
) {
    val slots = faceStackSlots(count, shape)
    Box(modifier.size(DS.Size.Face.stack).clearAndSetSemantics { }) {
        for (index in slots.indices.reversed()) {
            val slot = slots[index]
            // いちばん奥の顔には縁が要らない (下に何も無い)。
            val rim = if (index < slots.size - 1) 2.dp else 0.dp
            val rimShape = when (shape) {
                ImasFaceStackShape.ROUND -> CircleShape
                ImasFaceStackShape.SQUARE -> RoundedCornerShape(DS.rArtwork(slot.size) + rim)
            }
            Box(
                Modifier
                    .offset(x = slot.x - rim, y = slot.y - rim)
                    .size(slot.size + rim * 2)
                    .background(if (rim > 0.dp) DS.surface else Color.Transparent, rimShape)
            ) {
                Box(Modifier.offset(x = rim, y = rim).size(slot.size)) { face(index, slot.size) }
            }
        }
    }
}

private data class FaceStackSlot(val x: Dp, val y: Dp, val size: Dp)

private fun faceStackSlots(count: Int, shape: ImasFaceStackShape): List<FaceStackSlot> = when (shape) {
    ImasFaceStackShape.ROUND -> when {
        count < 1 -> emptyList()
        count == 1 -> listOf(FaceStackSlot(4.dp, 4.dp, 40.dp))
        count == 2 -> listOf(FaceStackSlot(2.dp, 2.dp, 30.dp), FaceStackSlot(16.dp, 16.dp, 30.dp))
        else -> listOf(FaceStackSlot(11.5.dp, 0.5.dp, 25.dp), FaceStackSlot(0.dp, 22.dp, 25.dp), FaceStackSlot(23.dp, 22.dp, 25.dp))
    }
    ImasFaceStackShape.SQUARE -> when {
        count < 1 -> emptyList()
        count == 1 -> listOf(FaceStackSlot(0.dp, 0.dp, 48.dp))
        count == 2 -> listOf(FaceStackSlot(0.dp, 0.dp, 36.dp), FaceStackSlot(12.dp, 12.dp, 36.dp))
        else -> listOf(FaceStackSlot(0.dp, 0.dp, 30.dp), FaceStackSlot(9.dp, 9.dp, 30.dp), FaceStackSlot(18.dp, 18.dp, 30.dp))
    }
}

// MARK: - 主役の名札

/**
 * お題の主役の名札。詳細の頭 (題の上) に置き、押すと主役の詳細を開く。
 *
 * - 構成: [顔 40] [印字 (「主役 · IDOL」) / 名前] [›]。面は `DS.surface`、角は `DS.rCard`。
 * - 使わない: 一覧の行 (行は題の上の印字 `pollRowImprint` で主役を言う)。
 */
@Composable
fun ImasSubjectPlate(
    imprint: String,
    name: String,
    modifier: Modifier = Modifier,
    onClick: (() -> Unit)? = null,
    face: @Composable () -> Unit
) {
    val shape = RoundedCornerShape(DS.rCard)
    Row(
        modifier
            .fillMaxWidth()
            .imasSurface(shape)
            .then(if (onClick != null) Modifier.imasPress(onClick = onClick) else Modifier)
            .padding(horizontal = DS.Space.rowH, vertical = DS.Space.gap)
            .semantics(mergeDescendants = true) {
                if (onClick != null) contentDescription = L10n.Design.pollSubjectOpenA11y(imprint = imprint, name = name).text()
            },
        horizontalArrangement = Arrangement.spacedBy(DS.Space.rowGap),
        verticalAlignment = Alignment.CenterVertically
    ) {
        face()
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(imprint, style = ImasTextRole.IMPRINT.style, color = DS.ink3, maxLines = 1)
            Text(name, style = ImasTextRole.ROW_TITLE.style, color = DS.ink, maxLines = 2)
        }
        if (onClick != null) ImasRowChevron()
    }
}

// MARK: - 見出しの右のメニュー

/**
 * 区画の見出しの右に置く絞り込みのメニュー (「すべて ⌄」)。押すとその場に選択肢が出る。
 *
 * - 用途: 一覧の区画の中身を端末で絞る (お題の種類)。値の多い切り替えを画面の頭のチップの列にしない。
 * - 構成: 記号 + 今の値 + 上下の矢印。文字は墨、地なし。
 */
@Composable
fun <T> ImasHeaderMenu(
    options: List<T>,
    selection: T,
    onSelect: (T) -> Unit,
    label: (T) -> String,
    modifier: Modifier = Modifier,
    icon: androidx.compose.ui.graphics.vector.ImageVector = Icons.Filled.FilterList
) {
    var expanded by remember { mutableStateOf(false) }
    Box(modifier) {
        ImasHeaderMenuLabel(label(selection), icon) { expanded = true }
        DropdownMenu(expanded = expanded, onDismissRequest = { expanded = false }) {
            options.forEach { option ->
                DropdownMenuItem(
                    text = { Text(label(option), color = DS.ink) },
                    onClick = { expanded = false; onSelect(option) }
                )
            }
        }
    }
}

/** 見出しの右のメニューの 1 区画 (見出しは任意)。 */
data class ImasHeaderMenuSection(val title: String?, val items: List<ImasHeaderMenuItem>)

/** 見出しの右のメニューの 1 項目。選んでいれば印が付く。 */
data class ImasHeaderMenuItem(val label: String, val selected: Boolean, val onSelect: () -> Unit)

/**
 * 見出しの右のメニューで、絞る軸が 2 つ以上あるもの (お題の種類 + カテゴリ)。iOS `ImasHeaderFilterMenu` と同じ。
 * 見た目は [ImasHeaderMenu] と同じ。中身は見出し付きの区画に分け、選んでいる項目に印を付ける。
 * `title` は今の値をまとめた言葉。
 */
@Composable
fun ImasHeaderFilterMenu(
    title: String,
    sections: List<ImasHeaderMenuSection>,
    modifier: Modifier = Modifier,
    icon: androidx.compose.ui.graphics.vector.ImageVector = Icons.Filled.FilterList
) {
    var expanded by remember { mutableStateOf(false) }
    Box(modifier) {
        ImasHeaderMenuLabel(title, icon) { expanded = true }
        DropdownMenu(expanded = expanded, onDismissRequest = { expanded = false }) {
            sections.forEach { section ->
                section.title?.let {
                    Text(
                        it, style = ImasTextRole.IMPRINT.style, color = DS.ink3, maxLines = 1,
                        modifier = Modifier.padding(horizontal = DS.Space.rowH, vertical = DS.Space.gapTight)
                    )
                }
                section.items.forEach { item ->
                    DropdownMenuItem(
                        text = { Text(item.label, color = DS.ink) },
                        trailingIcon = if (item.selected) {
                            { Icon(Icons.Filled.Check, contentDescription = L10n.Design.selectedA11y.resolve(), tint = DS.ink) }
                        } else null,
                        onClick = { expanded = false; item.onSelect() }
                    )
                }
            }
        }
    }
}

/** 見出しの右のメニューの顔: 記号 + 今の値 + 上下の矢印。文字は墨、地なし。 */
@Composable
private fun ImasHeaderMenuLabel(
    title: String,
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    onClick: () -> Unit
) {
    Row(
        Modifier
            .clickable(role = Role.DropdownList, onClick = onClick)
            .heightIn(min = DS.Size.touch)
            .padding(horizontal = DS.Space.gapTight)
            .semantics(mergeDescendants = true) { contentDescription = L10n.Design.filterMenuA11y(title = title).text() },
        horizontalArrangement = Arrangement.spacedBy(DS.Space.gapTight),
        verticalAlignment = Alignment.CenterVertically
    ) {
        val iconSize = with(LocalDensity.current) { 14.sp.toDp() }
        Icon(icon, contentDescription = null, tint = DS.ink, modifier = Modifier.size(iconSize))
        Text(title, style = ImasType.text(14.sp, FontWeight.SemiBold), color = DS.ink, maxLines = 1)
        Icon(Icons.Filled.UnfoldMore, contentDescription = null, tint = DS.ink, modifier = Modifier.size(iconSize))
    }
}
