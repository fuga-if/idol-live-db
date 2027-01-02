package com.fugaif.imaslivedb.ui.polls

import android.content.Context
import android.widget.Toast
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.requiredSize
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.wrapContentHeight
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Share
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.zIndex
import com.fugaif.imaslivedb.data.community.CommunityApi
import com.fugaif.imaslivedb.data.image.GalleryKind
import com.fugaif.imaslivedb.data.model.Brand
import com.fugaif.imaslivedb.data.model.Idol
import com.fugaif.imaslivedb.data.producercard.ProducerCardFiles
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasFitText
import com.fugaif.imaslivedb.ui.designsystem.ImasSelectionMark
import com.fugaif.imaslivedb.ui.share.PollSharePoster
import com.fugaif.imaslivedb.ui.share.PollShareType
import com.fugaif.imaslivedb.ui.share.ShareCardArtwork
import com.fugaif.imaslivedb.ui.share.ShareCardFiles
import com.fugaif.imaslivedb.ui.share.ShareCardSheet
import com.fugaif.imaslivedb.ui.share.ShareInk
import com.fugaif.imaslivedb.ui.share.SocialShare
import com.fugaif.imaslivedb.ui.share.rememberShareCardPalette
import com.fugaif.imaslivedb.ui.share.rememberXShareSender
import com.fugaif.imaslivedb.ui.theme.BrandColors
import com.fugaif.imaslivedb.ui.theme.DS
import java.util.TimeZone
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import uniffi.imas_core.BrandShortName
import uniffi.imas_core.PollCardEntryInput
import uniffi.imas_core.PollEntryBrand
import uniffi.imas_core.PollResultCardInput
import uniffi.imas_core.PollShareComments
import uniffi.imas_core.PollShareImage
import uniffi.imas_core.PollShareRank
import uniffi.imas_core.PollShareSet
import uniffi.imas_core.PollShareSetInput
import uniffi.imas_core.pollPairFlipsForBrand
import uniffi.imas_core.pollShareButtonLabel
import uniffi.imas_core.pollShareNote
import uniffi.imas_core.pollShareSet
import uniffi.imas_core.pollXPostedTime
import uniffi.imas_core.sharePollResultText
import uniffi.imas_core.unitFaceRow

// =============================================================================
// みんなの投票の結果をシェアする画像。iOS PollResultShareCard.swift の移植。
// 中身 (見出し・順位・載せる数) はコアの pollShareSet、絵は PollSharePoster。
// =============================================================================

/** 画像に載せる候補 1 つ (名前・差し色・焼き込む画像・画像の無いアイドルの判子の文字)。 */
data class PollResultShareItem(
    val name: String,
    val seed: String?,
    val image: ImageBitmap? = null,
    val monogram: String? = null,
    /** ペアの 2 人 (並べて描く)。ペアでなければ空。 */
    val partners: List<PollResultShareItem> = emptyList(),
    /** ユニットのメンバー (全員の顔を並べる)。ユニットでないとき・引けないときは空。 */
    val members: List<PollResultShareItem> = emptyList(),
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
    /** お題の主役 (引けたもの)。無ければ null。 */
    subject: PollCandidate?,
    brands: List<Brand>,
    /** ブランド限定のお題の注釈 (本文の題の後ろに書く)。 */
    scopeNote: String?,
    /** コメントだけの画像に載せるコメントを引く。null か 0 件ならその画像を出さない。 */
    loadComments: (suspend () -> PollShareComments?)? = null,
    /** 「Xに投稿済み」の付け外し (運営だけ)。2 つ目は失敗したときに呼ぶ。null ならチェックを出さない。 */
    setXPosted: ((Boolean, () -> Unit) -> Unit)? = null,
    isMarkingXPosted: Boolean = false,
    onDismiss: () -> Unit
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var set by remember { mutableStateOf<PollShareSet?>(null) }
    var items by remember { mutableStateOf<Map<String, PollResultShareItem>>(emptyMap()) }
    var subjectItem by remember { mutableStateOf<PollResultShareItem?>(null) }
    // 並べて見せる画像 (シェアする画像と同じ絵の、半分の大きさ)。できた順に足す。
    var previews by remember { mutableStateOf<Map<String, ImageBitmap>>(emptyMap()) }
    var selected by remember { mutableStateOf<Set<String>>(emptySet()) }
    var isBusy by remember { mutableStateOf(false) }
    val type = remember { PollShareType.bundled(context.assets) }
    val markXPosted: (Boolean) -> Unit = { posted ->
        setXPosted?.invoke(posted) {
            Toast.makeText(context, L10n.Polls.resultShareXMarkFailed.text(), Toast.LENGTH_SHORT).show()
        }
    }
    // 共有シートで X を選んだら「Xに投稿済み」を付ける。もう付いていれば何もしない (最初の日時のまま)。
    val xSender = rememberXShareSender(enabled = setXPosted != null) { if (detail.xPostedAtMs == null) markXPosted(true) }

    // 「Xに投稿済み」の付け外しでは画像を組み直さない (選んだ画像を保つ)。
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
        val comments = loadComments?.invoke()
        val input = PollShareSetInput(
            card = card,
            entryBrands = detail.entries.mapNotNull { e ->
                candidates[e.entityId]?.let { PollEntryBrand(e.entityId, it.countedBrandIds) }
            },
            brandOrder = brands.sortedBy { it.sortOrder }.map { it.id },
            brandNames = brands.map { BrandShortName(it.id, it.shortName) },
            // ブランド限定のお題は全体の画像の題の下にブランドの注釈を刷る。
            scopeBrandIds = if (detail.candidateScope == CommunityApi.PollCandidateScope.BRAND) detail.scopeBrandIds else emptyList(),
            comments = comments
        )
        val built = pollShareSet(input)
        val subjectImage = subject?.let { resolvePollShareItem(context, it).copy(name = it.title) }
        subjectItem = subjectImage
        // 初めから ✓ の付く画像の分を先に引いて見せ、各ブランドの画像は後から足す。
        val (first, later) = built.images.partition { it.selectedByDefault }
        var found = resolvePollShareItems(context, pollShareEntityIds(first), candidates)
        previews = emptyMap()
        previews = pollSharePreviews(built, first, found, subjectImage, type)
        items = found
        selected = first.map { it.key }.toSet()
        set = built
        found = found + resolvePollShareItems(context, pollShareEntityIds(later).filter { it !in found }, candidates)
        items = found
        for (image in later) previews = previews + pollSharePreviews(built, listOf(image), found, subjectImage, type)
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
                            preview = previews[image.key],
                            isSelected = image.key in selected,
                            onToggle = { selected = if (image.key in selected) selected - image.key else selected + image.key },
                            modifier = Modifier.weight(1f)
                        )
                    }
                    if (pair.size == 1) Box(Modifier.weight(1f))
                }
            }
            pollShareNote(selected.size.toUInt())?.let { note ->
                Text(note, fontSize = 13.sp, color = DS.ink2)
            }
        }
        ImasButton(
            title = if (ready == null) L10n.Polls.resultSharePreparing.resolve() else pollShareButtonLabel(selected.size.toUInt()),
            onClick = {
                if (ready == null) return@ImasButton
                val images = ready.images.filter { it.key in selected }
                scope.launch {
                    isBusy = true
                    val winner = ready.images.firstOrNull()?.card?.podium?.firstOrNull()?.entityId
                    val bitmaps = withContext(Dispatchers.Default) {
                        images.mapNotNull { image -> type?.let { PollSharePoster(image, items, subjectItem, winner, it).render() } }
                    }
                    isBusy = false
                    if (bitmaps.size != images.size) {
                        Toast.makeText(context, L10n.Polls.resultShareFailedTitle.text(), Toast.LENGTH_SHORT).show()
                        return@launch
                    }
                    // 本文はお題名・主役・1〜3 位の名前・立てた人の説明文・タグ (URL は付けない。画像に結果が刷ってある)。
                    val shareText = sharePollResultText(
                        detail.title, detail.description, scopeNote, subjectItem?.name, pollShareTopRanks(ready, items), detail.isActive
                    )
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

/** 見本を焼く (シェアする画像の半分の大きさ)。書体が読めなければ空。 */
private suspend fun pollSharePreviews(
    set: PollShareSet,
    images: List<PollShareImage>,
    items: Map<String, PollResultShareItem>,
    subject: PollResultShareItem?,
    type: PollShareType?
): Map<String, ImageBitmap> = withContext(Dispatchers.Default) {
    val winner = set.images.firstOrNull()?.card?.podium?.firstOrNull()?.entityId
    if (type == null) emptyMap()
    else images.associate { it.key to PollSharePoster(it, items, subject, winner, type).render(scale = 0.5f).asImageBitmap() }
}

/** その画像に名前と絵の要る候補 (重なりは除く)。 */
private fun pollShareEntityIds(images: List<PollShareImage>): List<String> = images.flatMap { image ->
    (image.card.podium + image.card.rest + image.digest.orEmpty().flatMap { it.rows }).map { it.entityId } +
        image.brandTops.orEmpty().flatten().flatMap { it.entityIds } +
        image.comments.orEmpty().mapNotNull { it.entityId }
}.distinct()

/** 本文に書く 1〜3 位 (全体の画像の行から)。 */
private fun pollShareTopRanks(set: PollShareSet, items: Map<String, PollResultShareItem>): List<PollShareRank> {
    val card = set.images.firstOrNull()?.card ?: return emptyList()
    return (card.podium + card.rest).filter { it.rank <= 3u }.map { PollShareRank(it.rank, items[it.entityId]?.name.orEmpty()) }
}

/** シェアのシートの画像 1 枚。押すと ✓ が付け外しされる (✓ は画像に重ねず、下の札の頭に置く)。 */
@Composable
private fun PollShareTile(
    label: String,
    /** 画像ができるまでは null (各ブランドの画像は後から焼き上がる)。 */
    preview: ImageBitmap?,
    isSelected: Boolean,
    onToggle: () -> Unit,
    modifier: Modifier = Modifier
) {
    Column(
        modifier
            .clickable(
                enabled = preview != null,
                onClickLabel = L10n.Polls.resultShareImageA11y(label = label).resolve(),
                onClick = onToggle
            )
            .semantics { selected = isSelected },
        verticalArrangement = Arrangement.spacedBy(DS.sp2)
    ) {
        val shape = RoundedCornerShape(DS.rSM)
        Box(
            Modifier
                .fillMaxWidth()
                .clip(shape)
                .border(if (isSelected) 2.dp else 1.dp, if (isSelected) DS.ink else DS.line, shape)
        ) {
            if (preview != null) {
                Image(preview, contentDescription = null, contentScale = ContentScale.FillWidth, modifier = Modifier.fillMaxWidth())
            } else {
                Box(Modifier.fillMaxWidth().aspectRatio(0.8f).background(DS.surface), contentAlignment = Alignment.Center) {
                    CircularProgressIndicator()
                }
            }
        }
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
 * 投票の画像 (結果・私の投票) に載せる候補の名前・色・画像を引く (焼き込みは読み込みを待たないので、
 * 先に ImageBitmap にしておく)。iOS PollShareItems.resolve の移植。
 */
internal suspend fun resolvePollShareItems(
    context: Context,
    ids: List<String>,
    candidates: Map<String, PollCandidate>
): Map<String, PollResultShareItem> = coroutineScope {
    // ジャケは 1 枚ずつ待つと遅いので、並べて読む。
    ids.mapNotNull { id -> candidates[id]?.let { id to async { resolvePollShareItem(context, it) } } }
        .associate { (id, item) -> id to item.await() }
}

/** 候補 1 つの名前・色・絵。 */
internal suspend fun resolvePollShareItem(context: Context, c: PollCandidate): PollResultShareItem {
    val store = AppModule.from(context).customImageStore
    suspend fun localImage(id: String, kind: GalleryKind, maxPixels: Int = 600): ImageBitmap? = withContext(Dispatchers.IO) {
        store.primaryImageFile(id, kind)?.let { ProducerCardFiles.decodeBounded(it, maxPixels = maxPixels) }?.asImageBitmap()
    }
    suspend fun idolItem(idol: Idol) =
        PollResultShareItem(idol.name, idol.color, localImage(idol.id, GalleryKind.IDOL), idol.shortName, brandId = idol.brandId)
    return when (val face = c.face) {
        is PollFace.IdolFace -> idolItem(face.idol)
        is PollFace.UnitFace -> PollResultShareItem(
            // ユニットは全員の顔を並べる。メンバーが引けないときだけユニットの画像。
            c.title, BrandColors.hex(face.unit.brandId),
            if (face.members.isEmpty()) localImage(face.unit.id, GalleryKind.UNIT) else null,
            members = face.members.map { m ->
                // 人数が多いほど小さく描くので、読む大きさも抑える (人数ぶんの写真を同時に持つ)。
                val pixels = if (face.members.size <= 6) 360 else 200
                PollResultShareItem(m.label, m.color, m.entityId?.let { localImage(it, GalleryKind.IDOL, pixels) }, monogram = m.label)
            }
        )
        is PollFace.SongFace -> PollResultShareItem(
            c.title, BrandColors.hex(face.song.brandId), ShareCardArtwork.load(context, face.song.artworkUrl)
        )
        is PollFace.PerformanceFace -> PollResultShareItem(
            c.title, BrandColors.hex(face.song.brandId), ShareCardArtwork.load(context, face.song.artworkUrl)
        )
        // ペアは 2 人を並べる。
        is PollFace.PairFace -> PollResultShareItem.pair(idolItem(face.a), idolItem(face.b))
        is PollFace.EventFace -> PollResultShareItem(c.title, BrandColors.hex(c.brandId), null, stubDate = face.date?.let(::stubParts))
        is PollFace.ShowFace -> PollResultShareItem(c.title, BrandColors.hex(c.brandId), null, stubDate = stubParts(face.show.date))
    }
}

/** `yyyy-MM-dd` の月と日 (半券の日付)。 */
private fun stubParts(ymd: String): Pair<String, String>? {
    val parts = ymd.split("-")
    return if (parts.size == 3) parts[1] to parts[2] else null
}

/** ユニット全員の顔を 1 行に並べる。入らない分だけ重ねる (左の人ほど手前)。 */
@Composable
internal fun PollShareMembers(members: List<PollResultShareItem>, width: Dp) {
    val row = unitFaceRow(members.size.toUInt(), width.value.toDouble(), width.value.toDouble())
    val side = row.side.dp
    Box(Modifier.width(width), contentAlignment = Alignment.Center) {
        Box(Modifier.size(row.width.dp, side)) {
            members.forEachIndexed { index, member ->
                Box(Modifier.offset(x = (row.step * index).dp).zIndex((members.size - index).toFloat())) {
                    if (row.edge > 0) {
                        val shape = if (member.image == null) CircleShape else RoundedCornerShape(side * 0.08f)
                        Box(Modifier.align(Alignment.Center).requiredSize(side + (row.edge * 2).dp).background(ShareInk.nearBlack, shape))
                    }
                    PollShareVisual(member, side)
                }
            }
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
    val members = item?.members.orEmpty()
    val stub = item?.stubDate
    when {
        members.isNotEmpty() -> {
            // ユニット: 全員の顔を 1 行に。
            Box(Modifier.size(side), contentAlignment = Alignment.Center) { PollShareMembers(members, side) }
        }
        partners.size == 2 -> Row(
            // ペア: 2 人を同じ大きさで横に並べる (左が先の名前)。
            Modifier.size(side), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(side * 0.04f)
        ) {
            PollShareVisual(partners[0], side * 0.48f)
            PollShareVisual(partners[1], side * 0.48f)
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
