package com.fugaif.imaslivedb.ui.designsystem

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.rememberTransformableState
import androidx.compose.foundation.gestures.transformable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.OpenInNew
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import coil3.compose.AsyncImage
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasType
import com.fugaif.imaslivedb.ui.theme.imasPress
import java.io.File

// =============================================================================
// ライブのバナー (公式の横長の告知画像、1200×630)。iOS ImasEventBanner.swift と対。
//
// ImasEventBanner       バナー 1 枚。切らずに全体を出す (縦横比 1200:630 の枠に収める)。
// ImasEventBannerCard   ライブ一覧をバナーで並べるときの 1 件。上にバナー、下に題と期間。
//                       バナーの無いライブは、いつもの半券の行 (ImasStubRow) で出す。
// ImasEventBannerViewer バナーを全画面で見る (2 本指で拡大・2 回押しで拡大)。
// ImasQuietLink         公演ページの頭の「公式ページを開く ↗」。
//
// 画像は利用者が取り込んだ端末内のファイル (EventBannerStore)。アプリには同梱しない。
// =============================================================================

private const val BANNER_RATIO = 1200f / 630f

/** バナー 1 枚。枠は 1200:630 で、画像は切らずに収める (比率の違う画像は上下か左右に地が出る)。 */
@Composable
fun ImasEventBanner(file: File, modifier: Modifier = Modifier, cornerRadius: Dp = 0.dp) {
    Box(
        modifier
            .fillMaxWidth()
            .aspectRatio(BANNER_RATIO)
            .clip(RoundedCornerShape(cornerRadius))
            .background(DS.surface2)
            .semantics { contentDescription = L10n.Design.eventBannerA11y.text() },
        contentAlignment = Alignment.Center
    ) {
        AsyncImage(
            model = file,
            contentDescription = null,
            contentScale = ContentScale.Fit,
            modifier = Modifier.fillMaxSize()
        )
    }
}

/**
 * ライブ一覧をバナーで並べるときの 1 件。
 *
 * @param meta 題の下の 1 行 (期間)。
 */
@Composable
fun ImasEventBannerCard(
    title: String,
    banner: File,
    modifier: Modifier = Modifier,
    meta: String? = null,
    brand: String? = null,
    rainbow: Boolean = false
) {
    val shape = RoundedCornerShape(12.dp)
    Column(
        modifier
            .fillMaxWidth()
            .clip(shape)
            .background(DS.surface, shape)
            .semantics(mergeDescendants = true) {
                contentDescription = listOfNotNull(title, meta).joinToString("、")
            }
    ) {
        ImasEventBanner(banner)
        Row(
            Modifier.padding(horizontal = 14.dp, vertical = 10.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            ImasLeadBar(brandId = brand, height = 34.dp, rainbow = rainbow)
            Column(
                Modifier.padding(start = 10.dp).weight(1f),
                verticalArrangement = Arrangement.spacedBy(3.dp)
            ) {
                Text(
                    title,
                    style = ImasType.heading(14.5.sp, FontWeight.ExtraBold),
                    color = DS.ink,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis
                )
                if (meta != null) {
                    Text(meta, style = ImasType.mono(11.sp, FontWeight.Medium), color = DS.ink2, maxLines = 1)
                }
            }
        }
    }
}

/** バナーを全画面で見る。暗い地に画面いっぱいで収め、2 本指か 2 回押しで拡大できる。「閉じる」で戻る。 */
@Composable
fun ImasEventBannerViewer(file: File, onClose: () -> Unit) {
    Dialog(onDismissRequest = onClose, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        var scale by remember { mutableFloatStateOf(1f) }
        val transform = rememberTransformableState { zoom, _, _ -> scale = (scale * zoom).coerceIn(1f, 4f) }
        Box(Modifier.fillMaxSize().background(Color.Black)) {
            AsyncImage(
                model = file,
                contentDescription = L10n.Design.eventBannerA11y.resolve(),
                contentScale = ContentScale.Fit,
                modifier = Modifier
                    .fillMaxSize()
                    .graphicsLayer(scaleX = scale, scaleY = scale)
                    .transformable(transform)
                    .pointerInput(Unit) {
                        detectTapGestures(onDoubleTap = { scale = if (scale > 1f) 1f else 2f })
                    }
            )
            Box(
                Modifier
                    .align(Alignment.TopEnd)
                    .padding(16.dp)
                    .size(36.dp)
                    .clip(CircleShape)
                    .background(Color.White.copy(alpha = 0.18f))
                    .imasPress(onClick = onClose)
                    .semantics { contentDescription = L10n.Common.actionClose.text() },
                contentAlignment = Alignment.Center
            ) {
                Icon(Icons.Filled.Close, contentDescription = null, tint = Color.White, modifier = Modifier.size(18.dp))
            }
        }
    }
}

/** 会場の行の下に置く、公式ページへのリンク (「公式ページを開く ↗」)。押すとブラウザで開く。 */
@Composable
fun ImasQuietLink(title: String, onClick: () -> Unit, modifier: Modifier = Modifier) {
    val shape = RoundedCornerShape(999.dp)
    Row(
        modifier
            .clip(shape)
            .background(DS.surface, shape)
            .border(1.dp, DS.line, shape)
            .imasPress(onClick = onClick)
            .padding(horizontal = 12.dp, vertical = 5.dp)
            .semantics(mergeDescendants = true) { contentDescription = L10n.Design.openBrowserTitleA11y(title = title).text() },
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(4.dp)
    ) {
        Text(title, style = ImasType.text(13.sp, FontWeight.SemiBold), color = DS.stamp)
        Icon(Icons.AutoMirrored.Filled.OpenInNew, contentDescription = null, tint = DS.stamp, modifier = Modifier.size(12.dp))
    }
}
