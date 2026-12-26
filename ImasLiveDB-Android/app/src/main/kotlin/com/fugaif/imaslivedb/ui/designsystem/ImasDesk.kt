package com.fugaif.imaslivedb.ui.designsystem

import androidx.compose.foundation.background
import androidx.compose.material.icons.filled.FilterList
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasText
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.ui.theme.ImasType
import com.fugaif.imaslivedb.ui.theme.hexToColor

// =============================================================================
// Pデスク (プロデュースタブ) の部品 (iOS `ImasDesk.swift`)
//
// 日ごとの見出し (`ImasDeskDayHeader`) の下に、面 1 枚 (`ImasCardList`) で行 (`ImasDeskRow`) を
// 新しい順に並べる。行は 頭 (40) + 種類の行 (短い色の棒 + 12sp 灰) + 題 (15sp 太字) + 詳細 (13sp 灰)。
// 色は種類の行の棒と頭の記号だけに出す (地は敷かない)。光・ぼかし・グラデーションは無し。
// =============================================================================

private val LEADING = 40.dp

/** Pデスクの 1 行。押すと [onClick] (行き先は呼び手が決める)。 */
@Composable
fun ImasDeskRow(
    kicker: String,
    title: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    accentHex: String? = null,
    detail: String? = null,
    showsDivider: Boolean = false,
    /** 未読 (行頭に小さな墨の点)。既読の行は地を一段沈め (`DS.sunk`)、文字も一段薄くする (墨→灰、灰→薄灰)。 */
    isUnread: Boolean = false,
    leading: @Composable () -> Unit
) {
    ImasPressableRow(modifier = modifier.fillMaxWidth(), onClick = onClick) {
        Column(Modifier.fillMaxWidth().then(if (isUnread) Modifier else Modifier.background(DS.sunk))) {
            if (showsDivider) ImasRowDivider(inset = DS.Space.rowH + LEADING + 12.dp)
            Box(Modifier.fillMaxWidth()) {
            if (isUnread) {
                Box(Modifier.padding(start = 5.dp, top = 28.dp).size(6.dp).background(DS.ink, androidx.compose.foundation.shape.CircleShape))
            }
            Row(
                Modifier.fillMaxWidth().padding(horizontal = DS.Space.rowH, vertical = 12.dp),
                horizontalArrangement = Arrangement.spacedBy(12.dp),
                verticalAlignment = Alignment.Top
            ) {
                Box(Modifier.size(LEADING), contentAlignment = Alignment.Center) { leading() }
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        Box(
                            Modifier.width(3.dp).height(10.dp)
                                .background(accentHex?.let { runCatching { hexToColor(it) }.getOrNull() } ?: DS.ink)
                        )
                        ImasText(kicker, ImasTextRole.META, color = if (isUnread) DS.ink2 else DS.ink3, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    }
                    Text(
                        title,
                        style = ImasType.text(15.sp, FontWeight.Bold),
                        color = if (isUnread) DS.ink else DS.ink2,
                        maxLines = 3,
                        overflow = TextOverflow.Ellipsis
                    )
                    if (!detail.isNullOrEmpty()) {
                        ImasText(detail, ImasTextRole.ROW_SUBTITLE, color = if (isUnread) DS.ink2 else DS.ink3, maxLines = 2, overflow = TextOverflow.Ellipsis)
                    }
                }
            }
            }
        }
    }
}

/**
 * Pデスクの動画の行 (iOS `ImasDeskVideoRow`)。16:9 のサムネを左に大きめに、右に 種類の行 (チャンネル・何時間前)・
 * 題 (2 行まで)。再生の記号や影は重ねない。
 */
@Composable
fun ImasDeskVideoRow(
    kicker: String,
    title: String,
    thumbnailUrl: String?,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    showsDivider: Boolean = false,
    isUnread: Boolean = false
) {
    val thumbW = 128.dp
    ImasPressableRow(modifier = modifier.fillMaxWidth(), onClick = onClick) {
        Column(Modifier.fillMaxWidth().then(if (isUnread) Modifier else Modifier.background(DS.sunk))) {
            if (showsDivider) ImasRowDivider(inset = DS.Space.rowH + thumbW + 12.dp)
            Box(Modifier.fillMaxWidth()) {
                if (isUnread) {
                    Box(Modifier.padding(start = 5.dp, top = 30.dp).size(6.dp).background(DS.ink, androidx.compose.foundation.shape.CircleShape))
                }
                Row(
                    Modifier.fillMaxWidth().padding(horizontal = DS.Space.rowH, vertical = 12.dp),
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                    verticalAlignment = Alignment.Top
                ) {
                    coil3.compose.AsyncImage(
                        model = thumbnailUrl,
                        contentDescription = null,
                        contentScale = androidx.compose.ui.layout.ContentScale.Crop,
                        modifier = Modifier.width(thumbW).height(thumbW * 9 / 16)
                            .background(DS.surface2, RoundedCornerShape(DS.rXS))
                            .clip(RoundedCornerShape(DS.rXS))
                    )
                    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        ImasText(kicker, ImasTextRole.META, color = if (isUnread) DS.ink2 else DS.ink3, maxLines = 2, overflow = TextOverflow.Ellipsis)
                        Text(title, style = ImasType.text(15.sp, FontWeight.Bold), color = if (isUnread) DS.ink else DS.ink2, maxLines = 2, overflow = TextOverflow.Ellipsis)
                    }
                }
            }
        }
    }
}

/** 既読の区切り (iOS `ImasReadMarker`)。文字は置かず、墨の細い線 1 本だけ。読み上げだけ「ここから既読」。 */
@Composable
fun ImasReadMarker(modifier: Modifier = Modifier) {
    Box(
        modifier.fillMaxWidth().padding(horizontal = DS.Space.rowH, vertical = 6.dp).height(1.dp).background(DS.ink3)
            .semantics { contentDescription = L10n.Design.readDividerA11y.text() }
    )
}

/** 公式ニュースの札 (墨の四角に NEWS)。 */
@Composable
fun ImasNewsPlate(modifier: Modifier = Modifier) {
    Box(
        modifier.size(LEADING).background(DS.ink, RoundedCornerShape(10.dp)),
        contentAlignment = Alignment.Center
    ) {
        Text("NEWS", style = ImasType.text(10.sp, FontWeight.Bold).copy(letterSpacing = 0.4.sp), color = DS.bg)
    }
}

/** 日ごとの見出し (`今日 12/3` / `12月1日 (月)`)。 */
@Composable
fun ImasDeskDayHeader(title: String, sub: String, modifier: Modifier = Modifier) {
    Row(
        modifier.fillMaxWidth().padding(start = 4.dp, end = 4.dp, top = 6.dp).semantics(mergeDescendants = true) { heading() },
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        verticalAlignment = Alignment.Bottom
    ) {
        Text(title, style = ImasType.heading(18.sp, FontWeight.Bold), color = DS.ink)
        ImasText(sub, ImasTextRole.META, color = DS.ink2, modifier = Modifier.padding(bottom = 2.dp))
    }
}

/** Pデスクのブランドの絞り込みの見出しの 1 件 (短い名前と色)。 */
data class ImasDeskBrand(val id: String, val label: String, val hex: String?)

/**
 * Pデスクのブランドの絞り込みの見出し (絞りの記号・選んでいるブランドの色の棒と短い名前。iOS `ImasDeskBrandFilterLabel`)。
 * 押すと開くメニューは画面側。何も選んでいなければ「すべてのブランド」。
 */
@Composable
fun ImasDeskBrandFilterLabel(brands: List<ImasDeskBrand>, modifier: Modifier = Modifier) {
    Row(
        modifier.fillMaxWidth().padding(horizontal = DS.sp2, vertical = DS.sp1),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(DS.sp4)
    ) {
        androidx.compose.material3.Icon(
            androidx.compose.material.icons.Icons.Filled.FilterList, contentDescription = null, tint = DS.ink2, modifier = Modifier.size(16.dp)
        )
        if (brands.isEmpty()) {
            ImasText(L10n.Design.allBrands.resolve(), ImasTextRole.META, color = DS.ink2)
        } else {
            brands.forEach { b ->
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(DS.sp2)) {
                    Box(Modifier.width(3.dp).height(11.dp).background(b.hex?.let { runCatching { hexToColor(it) }.getOrNull() } ?: DS.ink))
                    ImasText(b.label, ImasTextRole.META, color = DS.ink, maxLines = 1)
                }
            }
        }
    }
}
