package com.fugaif.imaslivedb.ui.polls

import android.content.Context
import android.widget.Toast
import androidx.compose.foundation.clickable
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Share
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import com.fugaif.imaslivedb.data.model.Brand
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasFitText
import com.fugaif.imaslivedb.ui.designsystem.ImasSelectionMark
import com.fugaif.imaslivedb.ui.share.ShareCardCanvas
import com.fugaif.imaslivedb.ui.share.ShareCardCapture
import com.fugaif.imaslivedb.ui.share.ShareCardFiles
import com.fugaif.imaslivedb.ui.share.SocialShare
import com.fugaif.imaslivedb.ui.share.rememberShareCardCapture
import com.fugaif.imaslivedb.ui.share.rememberXShareSender
import kotlinx.coroutines.launch
import uniffi.imas_core.BrandShortName
import uniffi.imas_core.PollEntryBrand
import uniffi.imas_core.PollShareSet
import uniffi.imas_core.PollShareImage
import uniffi.imas_core.PollBrandTop
import uniffi.imas_core.PollDigestBrand
import uniffi.imas_core.PollShareSetInput
import uniffi.imas_core.PollShareCommentPick
import uniffi.imas_core.PollCardComment
import uniffi.imas_core.pollShareButtonLabel
import uniffi.imas_core.pollShareNote
import uniffi.imas_core.pollPairFlipsForBrand
import uniffi.imas_core.pollShareSet
import uniffi.imas_core.pollXPostedTime
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.draw.drawBehind
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.wrapContentHeight
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.LineHeightStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.fugaif.imaslivedb.data.community.CommunityApi
import com.fugaif.imaslivedb.data.image.GalleryKind
import com.fugaif.imaslivedb.data.model.Idol
import com.fugaif.imaslivedb.data.model.ImasUnit
import com.fugaif.imaslivedb.data.model.Song
import com.fugaif.imaslivedb.data.producercard.ProducerCardFiles
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.share.PosterShareScaffold
import com.fugaif.imaslivedb.ui.share.ShareCardArtwork
import com.fugaif.imaslivedb.ui.share.ShareCardRatio
import com.fugaif.imaslivedb.ui.share.ShareCardSheet
import com.fugaif.imaslivedb.ui.share.ShareCardSize
import com.fugaif.imaslivedb.ui.share.ShareInk
import com.fugaif.imaslivedb.ui.share.rememberShareCardPalette
import com.fugaif.imaslivedb.ui.theme.BrandColors
import java.util.TimeZone
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import uniffi.imas_core.PollCardEntryInput
import uniffi.imas_core.PollCardRow
import uniffi.imas_core.PollCardTarget
import uniffi.imas_core.PollResultCard
import uniffi.imas_core.PollResultCardInput

// =============================================================================
// みんなの投票の結果をシェアする画像。iOS PollResultShareCard.swift の移植。
// 中身 (見出し・順位・載せる数) はコアの pollResultCard、組みはソートメーカーの画像と同じ。
// =============================================================================

/** 画像に載せる候補 1 つ (名前・差し色・焼き込む画像・画像の無いアイドルの判子の文字)。 */
data class PollResultShareItem(
    val name: String,
    val seed: String?,
    val image: ImageBitmap? = null,
    val monogram: String? = null,
    /** ペアの 2 人 (重ねて描く)。ペアでなければ空。 */
    val partners: List<PollResultShareItem> = emptyList(),
    /** ライブ・公演の半券の日付 (月・日)。ライブ・公演でなければ null。 */
    val stubDate: Pair<String, String>? = null,
    /** ペアの 1 人のブランド (ブランド別でどちらを先に出すかに使う)。 */
    val brandId: String? = null
) {
    /** ブランド別の画像に載せるときの形。ペアはそのブランドの子を先にする (規則はコア)。 */
    fun ledBy(brandId: String?): PollResultShareItem {
        if (brandId == null || partners.size != 2 ||
            !pollPairFlipsForBrand(partners[0].brandId.orEmpty(), partners[1].brandId.orEmpty(), brandId)
        ) return this
        return pair(partners[1], partners[0])
    }

    companion object {
        /** ペアの 2 人から作る。 */
        fun pair(a: PollResultShareItem, b: PollResultShareItem) =
            PollResultShareItem("${a.name} × ${b.name}", a.seed, partners = listOf(a, b))
    }
}

/**
 * お題のシェア。全体とブランド別の結果画像を並べ、✓ を付けた画像と本文をまとめて OS の共有シートに渡す。
 * 並べる画像・✓ の初期・ボタンの文言はコアの pollShareSet / pollShareButtonLabel / pollShareNote。
 * iOS PollShareSheet の移植。
 */
@Composable
fun PollShareSheet(
    detail: CommunityApi.PollDetail,
    candidates: Map<String, PollCandidate>,
    brands: List<Brand>,
    shareText: String,
    /** 全体の画像に載せられるコメント (♥ の多い上位 1 件) を引く。null ならコメントの行を出さない。 */
    loadComment: (suspend () -> PollShareCommentPick?)? = null,
    /** 「Xに投稿済み」の付け外し (運営だけ)。2 つ目は失敗したときに呼ぶ。null ならチェックを出さない。 */
    setXPosted: ((Boolean, () -> Unit) -> Unit)? = null,
    isMarkingXPosted: Boolean = false,
    onDismiss: () -> Unit
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var set by remember { mutableStateOf<PollShareSet?>(null) }
    var items by remember { mutableStateOf<Map<String, PollResultShareItem>>(emptyMap()) }
    var selected by remember { mutableStateOf<Set<String>>(emptySet()) }
    var isBusy by remember { mutableStateOf(false) }
    var cardInput by remember { mutableStateOf<PollShareSetInput?>(null) }
    var commentPick by remember { mutableStateOf<PollShareCommentPick?>(null) }
    var includesComment by remember { mutableStateOf(false) }
    val markXPosted: (Boolean) -> Unit = { posted ->
        setXPosted?.invoke(posted) {
            Toast.makeText(context, L10n.Polls.resultShareXMarkFailed.text(), Toast.LENGTH_SHORT).show()
        }
    }
    // 共有シートで X を選んだら「Xに投稿済み」を付ける。もう付いていれば何もしない (最初の日時のまま)。
    val xSender = rememberXShareSender(enabled = setXPosted != null) { if (detail.xPostedAtMs == null) markXPosted(true) }
    // 全部を常に組んでおく (シートの外にはみ出した画像も撮れるように)。
    val captures = remember { HashMap<String, ShareCardCapture>() }

    // 「Xに投稿済み」の付け外しでは画像を組み直さない (選んだ画像とコメントの付け外しを保つ)。
    LaunchedEffect(detail.copy(xPostedAtMs = null)) {
        val now = System.currentTimeMillis()
        val isActive = detail.isActive
        // 締切が未知の値 (Long.MAX_VALUE) は開催中扱いなので、刷るのは今日の日付。
        val card = PollResultCardInput(
            title = detail.title,
            target = detail.target,
            isActive = isActive,
            endsAtEpochMs = detail.endsAtMs,
            nowEpochMs = now,
            tzOffsetSeconds = TimeZone.getDefault().getOffset(if (isActive) now else detail.endsAtMs) / 1000,
            totalVotes = detail.totalVotes.coerceAtLeast(0).toUInt(),
            entries = detail.entries.map { PollCardEntryInput(it.entityId, it.voteCount.coerceAtLeast(0).toUInt()) }
        )
        val pick = loadComment?.invoke()
        val input = PollShareSetInput(
            card = card,
            entryBrands = detail.entries.mapNotNull { e ->
                candidates[e.entityId]?.let { PollEntryBrand(e.entityId, it.countedBrandIds) }
            },
            brandOrder = brands.sortedBy { it.sortOrder }.map { it.id },
            brandNames = brands.map { BrandShortName(it.id, it.shortName) },
            // ブランド限定のお題は全体の画像の小見出しにブランドを刷る。
            scopeBrandIds = if (detail.candidateScope == CommunityApi.PollCandidateScope.BRAND) detail.scopeBrandIds else emptyList(),
            comment = null
        )
        // 名前を引く候補は、コメントを載せないとき (行の多い方) で集める。
        val built = pollShareSet(input)
        val rows = built.images.flatMap { it.card.podium + it.card.rest + it.digest.orEmpty().flatMap { b -> b.rows } }
        // ブランド別 1 位は全員の絵を並べる (名前と絵は、そのブランドの画像の表彰台と同じ候補)。
        val topIds = built.images.flatMap { it.brandTops.orEmpty().flatten() }.flatMap { it.entityIds }
        items = resolvePollShareItems(
            context = context,
            ids = (rows.map { it.entityId } + topIds + listOfNotNull(pick?.comment?.entityId)).distinct(),
            imageIds = (built.images.flatMap { it.card.podium }.map { it.entityId } + topIds).toSet(),
            candidates = candidates
        )
        selected = built.images.filter { it.selectedByDefault }.map { it.key }.toSet()
        commentPick = pick
        includesComment = pick?.selectedByDefault ?: false
        cardInput = input
        set = if (includesComment) pollShareSet(input.copy(comment = pick?.comment)) else built
    }

    ShareCardSheet(title = L10n.Polls.share.resolve(), onDismiss = onDismiss) {
        val ready = set
        if (ready == null) {
            Box(Modifier.fillMaxWidth().height(240.dp), contentAlignment = Alignment.Center) { CircularProgressIndicator() }
        } else {
            ready.images.chunked(2).forEach { pair ->
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(DS.sp4)) {
                    pair.forEach { image ->
                        PollShareTile(
                            label = image.label,
                            isSelected = image.key in selected,
                            onToggle = { selected = if (image.key in selected) selected - image.key else selected + image.key },
                            modifier = Modifier.weight(1f)
                        ) {
                            val capture = rememberShareCardCapture()
                            SideEffect { captures[image.key] = capture }
                            ShareCardCanvas(size = ShareCardRatio.PORTRAIT.size, capture = capture) {
                                PollShareImageCard(image = image, items = items, size = ShareCardRatio.PORTRAIT.size)
                            }
                        }
                    }
                    if (pair.size == 1) Box(Modifier.weight(1f))
                }
            }
            commentPick?.let { pick ->
                PollShareCommentToggle(pick = pick, isOn = includesComment) {
                    includesComment = !includesComment
                    // コメントの付け外しで全体の画像を組み直す (候補の名前・画像は読み直さない)。
                    cardInput?.let { set = pollShareSet(it.copy(comment = if (includesComment) pick.comment else null)) }
                }
            }
            pollShareNote(selected.size.toUInt())?.let { note ->
                Text(note, fontSize = 13.sp, color = DS.ink2)
            }
        }
        ImasButton(
            title = if (ready == null) L10n.Polls.resultSharePreparing.resolve() else pollShareButtonLabel(selected.size.toUInt()),
            onClick = {
                val images = ready?.images?.filter { it.key in selected } ?: return@ImasButton
                scope.launch {
                    isBusy = true
                    val bitmaps = images.mapNotNull { captures[it.key]?.toBitmap() }
                    isBusy = false
                    if (bitmaps.size != images.size) {
                        Toast.makeText(context, L10n.Polls.resultShareFailedTitle.text(), Toast.LENGTH_SHORT).show()
                        return@launch
                    }
                    when (bitmaps.size) {
                        0 -> SocialShare.shareText(context, shareText, xSender)
                        1 -> ShareCardFiles.share(context, bitmaps.first(), "poll_result", shareText, xSender)
                        else -> ShareCardFiles.shareAll(context, bitmaps, "poll_result", shareText, xSender)
                    }
                }
            },
            icon = if (ready == null) null else Icons.Filled.Share,
            role = ImasButtonRole.PRIMARY,
            size = ImasButtonSize.LARGE,
            enabled = ready != null && !isBusy,
            isLoading = isBusy
        )
        if (setXPosted != null) {
            PollShareXPostedToggle(postedAtMs = detail.xPostedAtMs, enabled = !isMarkingXPosted) {
                markXPosted(detail.xPostedAtMs == null)
            }
        }
    }
}

/** シェアのシートの「Xに投稿済みにする」(運営だけ)。付けると日時が添い、もう一度押すと外れる。iOS と同じ。 */
@Composable
private fun PollShareXPostedToggle(postedAtMs: Long?, enabled: Boolean, onToggle: () -> Unit) {
    val isOn = postedAtMs != null
    val label = (if (isOn) L10n.Polls.resultShareXMarked else L10n.Polls.resultShareXMark).resolve()
    Row(
        Modifier
            .fillMaxWidth()
            .heightIn(min = 48.dp)
            .clickable(enabled = enabled, onClickLabel = label, onClick = onToggle)
            .semantics { selected = isOn },
        horizontalArrangement = Arrangement.spacedBy(DS.sp2)
    ) {
        ImasSelectionMark(isSelected = isOn, color = DS.ink, size = 20.dp)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(DS.sp1)) {
            // 丸 (20) と 1 行目の中心を揃える。日時が付いても動かない。
            Text(
                label, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = if (isOn) DS.ink else DS.ink2,
                modifier = Modifier.heightIn(min = 20.dp).wrapContentHeight()
            )
            if (postedAtMs != null) Text(pollXPostedTime(postedAtMs), fontSize = 12.sp, color = DS.ink2)
        }
    }
}

/** シェアのシートの「上位のコメントを載せる」。押すと全体の画像にコメントが付け外しされる。iOS と同じ。 */
@Composable
private fun PollShareCommentToggle(pick: PollShareCommentPick, isOn: Boolean, onToggle: () -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .clickable(onClickLabel = pick.label, onClick = onToggle)
            .semantics { selected = isOn },
        horizontalArrangement = Arrangement.spacedBy(DS.sp2)
    ) {
        ImasSelectionMark(isSelected = isOn, color = DS.ink, size = 20.dp)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(DS.sp1)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(DS.sp2)) {
                Text(pick.label, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = if (isOn) DS.ink else DS.ink2)
                if (pick.caption.isNotEmpty()) Text(pick.caption, fontSize = 12.sp, color = DS.ink2)
            }
            Text(pick.comment.body, fontSize = 13.sp, color = DS.ink2, maxLines = 2, overflow = TextOverflow.Ellipsis)
        }
    }
}

/** シェアのシートの画像 1 枚。押すと ✓ が付け外しされる (✓ は画像に重ねず、下の札の頭に置く)。 */
@Composable
private fun PollShareTile(
    label: String,
    isSelected: Boolean,
    onToggle: () -> Unit,
    modifier: Modifier = Modifier,
    card: @Composable () -> Unit
) {
    Column(
        modifier
            .clickable(onClickLabel = L10n.Polls.resultShareImageA11y(label = label).resolve(), onClick = onToggle)
            .semantics { selected = isSelected },
        verticalArrangement = Arrangement.spacedBy(DS.sp2)
    ) {
        val shape = RoundedCornerShape(DS.rSM)
        Box(
            Modifier
                .fillMaxWidth()
                .clip(shape)
                .border(if (isSelected) 2.dp else 1.dp, if (isSelected) DS.ink else DS.line, shape)
        ) { card() }
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(DS.sp2)) {
            ImasSelectionMark(isSelected = isSelected, color = DS.ink, size = 20.dp)
            Text(
                label,
                fontSize = 13.sp, fontWeight = FontWeight.SemiBold,
                color = if (isSelected) DS.ink else DS.ink2,
                maxLines = 1, overflow = TextOverflow.Ellipsis
            )
        }
    }
}

/**
 * 投票の画像 (結果・私の投票) に載せる候補の名前・色・画像を引く。`imageIds` の分だけ画像を読む
 * (焼き込みは読み込みを待たないので、先に ImageBitmap にしておく)。iOS PollShareItems.resolve の移植。
 */
internal suspend fun resolvePollShareItems(
    context: Context,
    ids: List<String>,
    imageIds: Set<String>,
    candidates: Map<String, PollCandidate>
): Map<String, PollResultShareItem> {
    val store = AppModule.from(context).customImageStore
    suspend fun localImage(id: String, kind: GalleryKind): ImageBitmap? = withContext(Dispatchers.IO) {
        store.primaryImageFile(id, kind)?.let { ProducerCardFiles.decodeBounded(it, maxPixels = 600) }?.asImageBitmap()
    }
    suspend fun idolItem(idol: Idol, withImage: Boolean) =
        PollResultShareItem(idol.name, idol.color, if (withImage) localImage(idol.id, GalleryKind.IDOL) else null, idol.shortName, brandId = idol.brandId)
    val resolved = mutableMapOf<String, PollResultShareItem>()
    for (id in ids) {
        val c = candidates[id] ?: continue
        val withImage = id in imageIds
        resolved[id] = when (val face = c.face) {
            is PollFace.IdolFace -> idolItem(face.idol, withImage)
            is PollFace.UnitFace -> PollResultShareItem(
                c.title, BrandColors.hex(face.unit.brandId), if (withImage) localImage(face.unit.id, GalleryKind.UNIT) else null
            )
            is PollFace.SongFace -> PollResultShareItem(
                c.title, BrandColors.hex(face.song.brandId), if (withImage) ShareCardArtwork.load(context, face.song.artworkUrl) else null
            )
            is PollFace.PerformanceFace -> PollResultShareItem(
                c.title, BrandColors.hex(face.song.brandId), if (withImage) ShareCardArtwork.load(context, face.song.artworkUrl) else null
            )
            // ペアは 2 人を重ねる (表彰台の顔)。
            is PollFace.PairFace -> PollResultShareItem.pair(idolItem(face.a, withImage), idolItem(face.b, withImage))
            is PollFace.EventFace -> PollResultShareItem(c.title, BrandColors.hex(c.brandId), null, stubDate = face.date?.let(::stubParts))
            is PollFace.ShowFace -> PollResultShareItem(c.title, BrandColors.hex(c.brandId), null, stubDate = stubParts(face.show.date))
        }
    }
    return resolved
}

/** `yyyy-MM-dd` の月と日 (半券の日付)。 */
private fun stubParts(ymd: String): Pair<String, String>? {
    val parts = ymd.split("-")
    return if (parts.size == 3) parts[1] to parts[2] else null
}

/**
 * 画像: 投票結果のポスター。骨格は [PosterShareScaffold]、中身は 1〜3 位の表彰台 (2 位・1 位・3 位の順) と
 * 4 位以降の 2 列。票数は表彰台の名前の下と行末に刷る。焼き込む固定キャンバスなので色は固定色、文字は固定 sp。
 */
/** シェアの画像 1 枚の絵。ブランド別 1 位・ブランド別のまとめはそれぞれの組み、ほかは表彰台のポスター。 */
@Composable
private fun PollShareImageCard(image: PollShareImage, items: Map<String, PollResultShareItem>, size: ShareCardSize) {
    val digest = image.digest
    val tops = image.brandTops
    if (tops != null) PollBrandTopsShareCard(image.card, tops, items, size)
    else if (digest != null) PollBrandDigestShareCard(image.card, digest, items, size)
    else PollResultShareCard(image.card, items.mapValues { it.value.ledBy(image.brandId) }, size)
}

/** ブランド別 1 位の字の大きさ。1 段に並ぶ数 (いちばん多い段) で決める。iOS と同じ値。 */
private class BrandTopMetrics(columns: Int) {
    val labelSize: Float
    val nameSize: Float
    val votesSize: Float

    init {
        val (label, name, votes) = when {
            columns <= 2 -> Triple(15f, 20f, 36f)
            columns == 3 -> Triple(13f, 16f, 30f)
            columns == 4 -> Triple(12f, 14f, 26f)
            else -> Triple(10f, 12f, 22f)
        }
        labelSize = label
        nameSize = name
        votesSize = votes
    }

    val labelHeight: Dp get() = (labelSize * 1.3f).dp
    val votesHeight: Dp get() = (votesSize * 1.15f).dp
    fun namesHeight(lines: Int): Dp = (nameSize * 1.25f * lines).dp

    /** 絵を除いた枠の高さ (札・名前・票と、その間)。 */
    fun textHeight(lines: Int): Dp = labelHeight + 16.dp + namesHeight(lines) + 2.dp + votesHeight
}

private val BRAND_TOP_SLOT_SPACING = 12.dp
private val BRAND_TOP_ROW_SPACING = 18.dp

/**
 * 画像: ブランド別 1 位。ブランドの札・1 位の絵・名前・票を 1 つの枠にして、コアの決めた段で並べる。
 * 絵は表彰台と同じ ([PollShareVisual])。同票の 1 位は 2 つの絵を斜めに重ね、名前を 2 行で出す。iOS と同じ組み。
 */
@Composable
private fun PollBrandTopsShareCard(
    card: PollResultCard,
    /** 外側が段、内側が左からの並び。 */
    rows: List<List<PollBrandTop>>,
    items: Map<String, PollResultShareItem>,
    size: ShareCardSize
) {
    val columns = (rows.maxOfOrNull { it.size } ?: 1).coerceAtLeast(1)
    val metrics = remember(columns) { BrandTopMetrics(columns) }
    val measurer = rememberTextMeasurer()
    val density = LocalDensity.current
    PosterShareScaffold(
        palette = rememberShareCardPalette(seed = null),
        width = size.widthUnits.dp,
        height = size.heightUnits.dp,
        kicker = card.kicker,
        trailingKicker = card.imprint,
        title = card.title,
        titleSize = 38.sp,
        subtitle = card.subtitle
    ) {
        // 題が 1 行か 2 行かで残りの高さが変わるので、測ってから絵の大きさを決める。
        // 足の上の Spacer (重み 1) に余りを取られないよう重みを大きくし、足との間は下の余白で空ける。
        BoxWithConstraints(
            Modifier.weight(1000f).fillMaxWidth().padding(top = 20.dp, bottom = 22.dp),
            contentAlignment = Alignment.Center
        ) {
            val slotWidth = (maxWidth - BRAND_TOP_SLOT_SPACING * (columns - 1)) / columns
            // その段の名前に要る行数。同票か、少し縮めても 1 行に収まらない名前があれば 2 行。
            val lines = rows.map { row ->
                val needsTwo = row.any { top ->
                    top.entityIds.size > 1 || measurer.measure(
                        items[top.entityIds.firstOrNull()]?.ledBy(top.brandId)?.name.orEmpty(),
                        style = TextStyle(fontSize = (metrics.nameSize * 0.9f).sp, fontWeight = FontWeight.Bold),
                        maxLines = 1, softWrap = false, density = density
                    ).size.width > with(density) { slotWidth.toPx() }
                }
                if (needsTwo) 2 else 1
            }
            val textHeight = lines.fold(0.dp) { sum, n -> sum + metrics.textHeight(n) }
            val free = maxHeight - BRAND_TOP_ROW_SPACING * (rows.size - 1) - textHeight
            val side = minOf(200.dp, slotWidth - 4.dp, free / rows.size.coerceAtLeast(1)).coerceAtLeast(40.dp)
            Column(verticalArrangement = Arrangement.spacedBy(BRAND_TOP_ROW_SPACING), horizontalAlignment = Alignment.CenterHorizontally) {
                rows.forEachIndexed { index, row ->
                    Row(horizontalArrangement = Arrangement.spacedBy(BRAND_TOP_SLOT_SPACING), verticalAlignment = Alignment.Top) {
                        row.forEach { BrandTopSlot(it, items, slotWidth, side, lines[index], metrics) }
                    }
                }
            }
        }
    }
}

@Composable
private fun BrandTopSlot(
    top: PollBrandTop,
    items: Map<String, PollResultShareItem>,
    width: Dp,
    side: Dp,
    lines: Int,
    metrics: BrandTopMetrics
) {
    val empty = PollResultShareItem("", null)
    val found = top.entityIds.map { items[it]?.ledBy(top.brandId) ?: empty }
    // 同票の 2 つはペアと同じ重ね方で描く。
    val visual = if (found.size == 2) empty.copy(partners = found) else found.firstOrNull()
    // 名前の行。同票の 2 つは 1 行ずつ、3 つ以上は 1 つ目と残りの数。
    // ペアの名前が 1 行に収まらない段は「×」で折る (名前の途中で折れないように)。
    val pair = found.singleOrNull()?.partners.orEmpty()
    val names = when {
        found.size > 1 -> listOf(found[0].name, top.moreLabel ?: found[1].name)
        lines > 1 && pair.size == 2 -> listOf("${pair[0].name} ×", pair[1].name)
        else -> listOf(found.firstOrNull()?.name.orEmpty())
    }
    Column(Modifier.width(width), horizontalAlignment = Alignment.CenterHorizontally) {
        Row(
            Modifier.height(metrics.labelHeight),
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(5.dp)
        ) {
            Box(
                Modifier.width(4.dp).height((metrics.labelSize + 1f).dp)
                    .background(rememberShareCardPalette(seed = BrandColors.hex(top.brandId)).accent)
            )
            ImasFitText(
                top.label, style = TextStyle(fontSize = metrics.labelSize.sp, fontWeight = FontWeight.ExtraBold),
                color = Color.White, maxLines = 1, minScale = 0.7f,
                // 行の高さが枠より少し高い書体でも、縮めるのは幅に入らないときだけ。
                modifier = Modifier.wrapContentHeight(unbounded = true)
            )
        }
        Box(Modifier.padding(vertical = 8.dp)) { PollShareVisual(visual, side) }
        Column(
            Modifier.width(width).height(metrics.namesHeight(lines)),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            names.forEach { text ->
                ImasFitText(
                    text,
                    style = TextStyle(
                        fontSize = metrics.nameSize.sp, lineHeight = (metrics.nameSize * 1.25f).sp,
                        fontWeight = FontWeight.Bold
                    ),
                    color = Color.White, maxLines = if (names.size > 1) 1 else lines, minScale = 0.75f,
                    textAlign = TextAlign.Center,
                    // 2 行に分けた名前は 1 行ずつ同じ高さを取る (1 行目が高さを使い、2 行目だけ縮むのを防ぐ)。
                    modifier = if (names.size > 1) Modifier.height(metrics.namesHeight(1)).wrapContentHeight(unbounded = true) else Modifier
                )
            }
        }
        Row(
            Modifier.padding(top = 2.dp).height(metrics.votesHeight),
            verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(2.dp)
        ) {
            Text(
                "${top.voteCount}", fontSize = metrics.votesSize.sp, lineHeight = (metrics.votesSize * 1.15f).sp,
                fontWeight = FontWeight.ExtraBold, color = Color.White
            )
            Text(
                L10n.Polls.unitVotes.resolve(), fontSize = 11.sp, fontWeight = FontWeight.SemiBold,
                color = Color.White.copy(alpha = 0.6f), modifier = Modifier.padding(bottom = 3.dp)
            )
        }
    }
}

/** 画像: ブランド別のまとめ。ブランドごとに上位 3 つを 2 列に詰める (ブランドの印はブランド色の棒)。iOS と同じ組み。 */
@Composable
private fun PollBrandDigestShareCard(
    card: PollResultCard,
    brands: List<PollDigestBrand>,
    items: Map<String, PollResultShareItem>,
    size: ShareCardSize
) {
    // ブランドが 6 つまでなら 3 段に収まるので字を大きくする (7 つ以上は 4〜5 段に詰める)。
    val roomy = brands.size <= 6
    PosterShareScaffold(
        palette = rememberShareCardPalette(seed = null),
        width = size.widthUnits.dp,
        height = size.heightUnits.dp,
        kicker = card.kicker,
        trailingKicker = card.imprint,
        title = card.title,
        titleSize = 38.sp,
        subtitle = card.subtitle
    ) {
        Column(
            Modifier.fillMaxWidth().padding(top = if (roomy) 26.dp else 18.dp),
            verticalArrangement = Arrangement.spacedBy(if (roomy) 26.dp else 14.dp)
        ) {
            brands.chunked(2).forEach { pair ->
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(22.dp)) {
                    pair.forEach { DigestBlock(it, items, roomy, Modifier.weight(1f)) }
                    if (pair.size == 1) Box(Modifier.weight(1f))
                }
            }
        }
    }
}

/** まとめの字。行の高さを字の 1.2 倍 (iOS と同じくらい) に揃え、ブランドが多くても足を押し出さないようにする。 */
private fun digestText(size: Float, weight: FontWeight) = TextStyle(
    fontSize = size.sp, fontWeight = weight, lineHeight = (size * 1.2f).sp,
    lineHeightStyle = LineHeightStyle(LineHeightStyle.Alignment.Center, LineHeightStyle.Trim.None)
)

@Composable
private fun DigestBlock(brand: PollDigestBrand, items: Map<String, PollResultShareItem>, roomy: Boolean, modifier: Modifier) {
    val accent = rememberShareCardPalette(seed = BrandColors.hex(brand.brandId)).accent
    Column(modifier, verticalArrangement = Arrangement.spacedBy(if (roomy) 8.dp else 5.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(7.dp)) {
            Box(Modifier.width(4.dp).height(if (roomy) 17.dp else 13.dp).background(accent))
            Text(brand.label, style = digestText(if (roomy) 17f else 13f, FontWeight.ExtraBold), color = Color.White, maxLines = 1)
        }
        brand.rows.forEach { row ->
            val first = row.rank == 1u
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(7.dp)) {
                Text(
                    "${row.rank}", style = digestText(if (roomy) 20f else 15f, FontWeight.ExtraBold),
                    color = if (first) Color.White else Color.White.copy(alpha = 0.5f), textAlign = TextAlign.End,
                    modifier = Modifier.width(if (roomy) 18.dp else 14.dp)
                )
                Text(
                    items[row.entityId]?.ledBy(brand.brandId)?.name.orEmpty(),
                    style = digestText(if (roomy) 15f else 12f, if (first) FontWeight.Bold else FontWeight.SemiBold),
                    color = Color.White.copy(alpha = if (first) 1f else 0.85f),
                    maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f)
                )
                Text(
                    "${row.voteCount}", style = digestText(if (roomy) 18f else 14f, FontWeight.ExtraBold),
                    color = Color.White.copy(alpha = 0.7f)
                )
            }
        }
    }
}

@Composable
private fun PollResultShareCard(card: PollResultCard, items: Map<String, PollResultShareItem>, size: ShareCardSize) {
    val palette = rememberShareCardPalette(seed = card.podium.firstOrNull()?.let { items[it.entityId]?.seed })

    PosterShareScaffold(
        palette = palette,
        width = size.widthUnits.dp,
        height = size.heightUnits.dp,
        kicker = card.kicker,
        trailingKicker = card.imprint,
        title = card.title,
        titleSize = 38.sp,
        subtitle = card.subtitle
    ) {
        val order = listOf(1, 0, 2).filter { it < card.podium.size }
        Row(
            modifier = Modifier.fillMaxWidth().padding(top = if (card.comment == null) 18.dp else 12.dp),
            horizontalArrangement = Arrangement.spacedBy(14.dp, Alignment.CenterHorizontally),
            verticalAlignment = Alignment.Bottom
        ) {
            order.forEach { i -> PodiumSlot(card.podium[i], items[card.podium[i].entityId], isFirst = i == 0, accent = palette.accent, compact = card.comment != null) }
        }
        if (card.rest.isNotEmpty()) {
            Box(Modifier.fillMaxWidth().padding(top = 16.dp).height(1.dp).background(Color.White.copy(alpha = 0.12f)))
            // 縦に読めるよう左列に前半 (7 件なら 4 件)、右列に残り。
            val half = (card.rest.size + 1) / 2
            Row(modifier = Modifier.padding(top = 14.dp), horizontalArrangement = Arrangement.spacedBy(20.dp)) {
                RestColumn(card.rest.take(half), items, Modifier.weight(1f))
                RestColumn(card.rest.drop(half), items, Modifier.weight(1f))
            }
        }
        card.comment?.let { comment ->
            // コメントは表彰台と 4 位以降・足を置いた余りの高さに収める (長い題や行の多い結果でも足を押し出さない)。
            // Column は重みの無い子を先に測るので、重みを付けて足より後に測らせる。足の上の Spacer (重み 1) に
            // 余りを取られないよう重みを大きくし、足との間は下の余白で空ける。iOS の layoutPriority(-1) と同じ。
            Box(Modifier.weight(1000f).padding(top = if (card.rest.isEmpty()) 22.dp else 16.dp, bottom = 22.dp)) {
                CommentBlock(comment, items)
            }
        }
    }
}

/** 下に刷るコメント。左に投票先の色の棒、本文、書いた人と投票先。iOS と同じ組み。本文は与えられた高さで切る。 */
@Composable
private fun CommentBlock(comment: PollCardComment, items: Map<String, PollResultShareItem>) {
    val voted = comment.entityId?.let { items[it] }
    val bar = if (voted != null) rememberShareCardPalette(seed = voted.seed).accent else Color.White.copy(alpha = 0.35f)
    Column(
        Modifier
            .fillMaxWidth()
            // 棒は中身の高さに合わせる (fillMaxHeight の棒だと与えられた高さを全部取りに行く)。
            .drawBehind { drawRect(bar, size = Size(4.dp.toPx(), size.height)) }
            .padding(start = 16.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        // 書いた人の行を先に測らせ、本文は残りの高さで省略する。
        Text(
            comment.body, fontSize = 16.sp, lineHeight = 22.sp, fontWeight = FontWeight.Bold,
            color = Color.White, maxLines = 4, overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f, fill = false)
        )
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            Text(
                comment.authorName, fontSize = 11.sp, fontWeight = FontWeight.SemiBold,
                color = Color.White.copy(alpha = 0.7f), maxLines = 1, overflow = TextOverflow.Ellipsis
            )
            if (voted != null) {
                Text(
                    L10n.Polls.resultShareVotedFor(name = voted.name).resolve(), fontSize = 11.sp, fontWeight = FontWeight.SemiBold,
                    color = Color.White.copy(alpha = 0.5f), maxLines = 1, overflow = TextOverflow.Ellipsis
                )
            }
        }
    }
}

@Composable
private fun PodiumSlot(row: PollCardRow, item: PollResultShareItem?, isFirst: Boolean, accent: Color, compact: Boolean = false) {
    // コメントを載せるときは表彰台の画像を小さくして、コメントの行を空ける。iOS と同じ。
    val side = if (isFirst) (if (compact) 108.dp else 148.dp) else (if (compact) 84.dp else 112.dp)
    // 名前の幅は小さくしない (縦に増えないし、曲名が余計に折れる)。
    val nameWidth = (if (isFirst) 148.dp else 112.dp) + 12.dp
    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Text(
            "${row.rank}", fontSize = if (isFirst) (if (compact) 36.sp else 44.sp) else (if (compact) 28.sp else 32.sp), fontWeight = FontWeight.Black,
            color = if (row.rank == 1u) accent else Color.White.copy(alpha = 0.75f)
        )
        PollShareVisual(item, side)
        Text(
            item?.name.orEmpty(), fontSize = if (isFirst) 15.sp else 12.sp, fontWeight = FontWeight.Bold, color = Color.White,
            textAlign = TextAlign.Center, maxLines = 2, overflow = TextOverflow.Ellipsis,
            modifier = Modifier.width(nameWidth).height(if (isFirst) 40.dp else 32.dp)
        )
        Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(2.dp)) {
            Text("${row.voteCount}", fontSize = if (isFirst) 26.sp else 20.sp, fontWeight = FontWeight.ExtraBold, color = Color.White)
            Text(L10n.Polls.unitVotes.resolve(), fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = Color.White.copy(alpha = 0.6f), modifier = Modifier.padding(bottom = 3.dp))
        }
    }
}

/** 画像は大きさの決まった枠に上寄せで切る (縦長の写真で顔が切れにくい)。無ければアイドルは判子、曲・ユニットは名前の札。 */
@Composable
internal fun PollShareVisual(item: PollResultShareItem?, side: Dp) {
    val shape = RoundedCornerShape(side * 0.08f)
    val image = item?.image
    val monogram = item?.monogram
    val partners = item?.partners.orEmpty()
    val stub = item?.stubDate
    when {
        partners.size == 2 -> Box(Modifier.size(side)) {
            // ペア: 2 人を斜めに重ねる。
            PollShareVisual(partners[0], side * 0.68f)
            Box(Modifier.offset(x = side * 0.32f, y = side * 0.32f)) { PollShareVisual(partners[1], side * 0.68f) }
        }
        stub != null -> {
            // ライブ・公演: 半券の日付 (月・日を太字で)。
            val palette = rememberShareCardPalette(seed = item.seed)
            Column(
                Modifier.size(side).clip(shape).background(palette.accentDeep),
                horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center
            ) {
                Text(stub.first, fontSize = (side.value * 0.16f).sp, fontWeight = FontWeight.Bold, color = palette.accent)
                Text(stub.second, fontSize = (side.value * 0.42f).sp, fontWeight = FontWeight.Black, color = Color.White)
            }
        }
        image != null -> Image(
            bitmap = image, contentDescription = null, contentScale = ContentScale.Crop, alignment = Alignment.TopCenter,
            modifier = Modifier.size(side).clip(shape)
        )
        monogram != null -> {
            val palette = rememberShareCardPalette(seed = item.seed)
            Box(
                Modifier.size(side).clip(CircleShape).background(palette.accentDeep).border(side * 0.03f, palette.accent, CircleShape),
                contentAlignment = Alignment.Center
            ) {
                ImasFitText(
                    monogram,
                    style = TextStyle(fontSize = (side.value * (if (monogram.length >= 3) 0.24f else 0.32f)).sp, fontWeight = FontWeight.Black),
                    color = palette.accent, maxLines = 1, minScale = 0.5f,
                    modifier = Modifier.padding(side * 0.12f)
                )
            }
        }
        else -> {
            val fallback = rememberShareCardPalette(seed = item?.seed).accentDeep
            Box(Modifier.size(side).clip(shape).background(fallback), contentAlignment = Alignment.Center) {
                Text(
                    item?.name.orEmpty(), fontSize = (side.value * 0.12f).sp, fontWeight = FontWeight.Bold,
                    color = Color.White.copy(alpha = 0.8f), textAlign = TextAlign.Center, maxLines = 3,
                    overflow = TextOverflow.Ellipsis, modifier = Modifier.padding(side * 0.1f)
                )
            }
        }
    }
}

@Composable
private fun RestColumn(rows: List<PollCardRow>, items: Map<String, PollResultShareItem>, modifier: Modifier = Modifier) {
    Column(modifier = modifier, verticalArrangement = Arrangement.spacedBy(9.dp)) {
        rows.forEach { row ->
            val item = items[row.entityId]
            val rowAccent = rememberShareCardPalette(seed = item?.seed).accent
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(
                    "${row.rank}", fontSize = 20.sp, fontWeight = FontWeight.ExtraBold, color = Color.White.copy(alpha = 0.5f),
                    modifier = Modifier.width(22.dp), textAlign = TextAlign.End
                )
                Box(Modifier.width(3.dp).height(14.dp).clip(RoundedCornerShape(1.5.dp)).background(rowAccent))
                Text(
                    item?.name.orEmpty(), fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Color.White.copy(alpha = 0.92f),
                    maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f)
                )
                Text("${row.voteCount}", fontSize = 15.sp, fontWeight = FontWeight.ExtraBold, color = Color.White.copy(alpha = 0.7f))
            }
        }
    }
}
