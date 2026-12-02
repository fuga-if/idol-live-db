package com.fugaif.imaslivedb.ui.designsystem

import android.util.Log
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.composed
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.layout.LayoutCoordinates
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import com.fugaif.imaslivedb.ui.theme.DS
import uniffi.imas_core.LayoutAuditInput
import uniffi.imas_core.LayoutBox
import uniffi.imas_core.LayoutBoxKind
import uniffi.imas_core.LayoutGrid
import uniffi.imas_core.LayoutViolation
import uniffi.imas_core.auditLayout

/**
 * 画面の崩れの機械的な検知 (iOS `ImasLayoutAudit`。規則は imas-core `layout_audit.rs`)。
 *
 * 面を描く部品 ([imasSurfaceEdge] を通る面・数の格子のマス) が自分の位置を報告し、[ImasPage] が集めて
 * コアの `auditLayout` に渡す。崩れがあれば面を赤枠で囲み、Logcat (タグ `layout-audit`) に書き、
 * 伏せた要素 (testTag `imas.layoutAudit`、説明に崩れを改行で並べる) に出す。
 *
 * 既定では切れている。デバッグ版で `adb shell am start -n …/.MainActivity --ez layout_audit true` と
 * 起動したとき、またはテストが [enabled] を立てたときだけ動く。切れているときは何も報告せず、描き方も変えない。
 */
object ImasLayoutAudit {
    @Volatile
    var enabled: Boolean = false

    const val TEST_TAG = "imas.layoutAudit"
    internal const val LOG_TAG = "layout-audit"
}

/** 1 画面ぶんの報告を集める。 */
internal class LayoutAuditCollector {
    var origin: LayoutCoordinates? = null
    var pageWidthDp by mutableStateOf(0.0)
    val boxes = mutableStateMapOf<Any, LayoutBox>()

    val violations by derivedStateOf {
        if (pageWidthDp <= 0.0) return@derivedStateOf emptyList()
        val all = boxes.values.toList()
        // 格子の形 (列と枚数) はマスの報告から組む。Android の格子は全部組むので、マスの数 = 枚数。
        val grids = all.filter { it.kind == LayoutBoxKind.GRID_CELL && it.gridId != null }
            .groupBy { it.gridId!! }
            .map { (id, cells) ->
                LayoutGrid(id = id, columns = gridColumns[id]?.toUInt() ?: 1u, itemCount = cells.size.toUInt())
            }
        auditLayout(
            LayoutAuditInput(
                pageWidth = pageWidthDp,
                minGap = DS.Space.gapTight.value.toDouble(),
                boxes = all,
                grids = grids
            )
        )
    }

    /** 格子の id → 列の数 (格子が報告する)。 */
    val gridColumns = mutableStateMapOf<String, Int>()
}

internal val LocalLayoutAuditCollector = compositionLocalOf<LayoutAuditCollector?> { null }

/** 中にいる数の格子 (崩れの検知でマスを格子に結ぶ)。 */
internal val LocalImasAuditGridId = compositionLocalOf<String?> { null }

/**
 * この面の枠を崩れの検知に報告する。検知が切れているとき・ページの外では何もしない。
 * [id] は崩れの説明に出る名前。
 */
internal fun Modifier.imasAuditBox(
    id: String,
    kind: LayoutBoxKind = LayoutBoxKind.SURFACE,
    gridId: String? = null
): Modifier = composed {
    val collector = LocalLayoutAuditCollector.current ?: return@composed Modifier
    val key = remember { Any() }
    val density = LocalDensity.current
    DisposableEffect(collector, key) { onDispose { collector.boxes.remove(key) } }
    Modifier.onGloballyPositioned { coords ->
        val origin = collector.origin ?: return@onGloballyPositioned
        if (!origin.isAttached || !coords.isAttached) return@onGloballyPositioned
        val r = origin.localBoundingBoxOf(coords, clipBounds = false)
        with(density) {
            collector.boxes[key] = LayoutBox(
                id = id,
                kind = kind,
                x = r.left.toDp().value.toDouble(),
                y = r.top.toDp().value.toDouble(),
                width = r.width.toDp().value.toDouble(),
                height = r.height.toDp().value.toDouble(),
                gridId = gridId
            )
        }
    }
}

/** 中の面を崩れの検知から外す (横に流れる列など、本文の幅の外へ出るのが正しい場所)。 */
@Composable
internal fun ImasAuditExcluded(content: @Composable () -> Unit) {
    androidx.compose.runtime.CompositionLocalProvider(LocalLayoutAuditCollector provides null, content = content)
}

/**
 * 本文の Column に付けて、中の報告を集めて判定し、赤枠・ログ・伏せた要素で出す ([ImasPage] が使う)。
 * 付けた要素の左上が座標の原点、幅が本文の幅。返す collector は [LocalLayoutAuditCollector] で中へ配る。
 */
@Composable
internal fun rememberLayoutAuditCollector(): LayoutAuditCollector? =
    if (ImasLayoutAudit.enabled) remember { LayoutAuditCollector() } else null

internal fun Modifier.imasLayoutAuditRoot(collector: LayoutAuditCollector?): Modifier {
    if (collector == null) return this
    return composed {
        val density = LocalDensity.current
        val found = collector.violations
        LaunchedEffect(found) {
            found.forEach { Log.w(ImasLayoutAudit.LOG_TAG, "崩れ: ${it.message}") }
        }
        this
            .onGloballyPositioned {
                collector.origin = it
                collector.pageWidthDp = with(density) { it.size.width.toDp().value.toDouble() }
            }
            .semantics { contentDescription = found.joinToString("\n") { it.message } }
            .testTag(ImasLayoutAudit.TEST_TAG)
            .drawWithContent {
                drawContent()
                val ids = found.flatMap(LayoutViolation::ids).toSet()
                collector.boxes.values.filter { it.id in ids }.forEach { b ->
                    drawRect(
                        Color.Red,
                        topLeft = Offset(b.x.toFloat() * density.density, b.y.toFloat() * density.density),
                        size = Size(b.width.toFloat() * density.density, b.height.toFloat() * density.density),
                        style = Stroke(width = 2 * density.density)
                    )
                }
            }
    }
}
