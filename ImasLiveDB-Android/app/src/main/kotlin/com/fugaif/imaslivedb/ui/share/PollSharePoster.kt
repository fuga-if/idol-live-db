package com.fugaif.imaslivedb.ui.share

import android.content.res.AssetManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Path
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Typeface
import androidx.compose.ui.graphics.asAndroidBitmap
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.polls.PollResultShareItem
import kotlin.math.ceil
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min
import kotlin.math.round
import uniffi.imas_core.PollBrandTop
import uniffi.imas_core.PollCardComment
import uniffi.imas_core.PollCardRow
import uniffi.imas_core.PollDigestBrand
import uniffi.imas_core.PollShareImage
import uniffi.imas_core.ThemeRgb
import uniffi.imas_core.sharePosterColors
import uniffi.imas_core.sharePosterText
import uniffi.imas_core.unitFaceRow
import uniffi.imas_core.UnitFaceRow

/** 画像の書体 (LINE Seed JP の Regular と Bold)。書体に無い字は OS が端末の書体で補う。 */
class PollShareType(private val regular: Typeface, private val bold: Typeface) {
    fun of(isBold: Boolean): Typeface = if (isBold) bold else regular

    companion object {
        /** 同梱の書体。読めなければ null (画像を作れない)。 */
        fun bundled(assets: AssetManager): PollShareType? = runCatching {
            PollShareType(
                Typeface.createFromAsset(assets, "line-seed-jp/LINESeedJP-Regular.ttf"),
                Typeface.createFromAsset(assets, "line-seed-jp/LINESeedJP-Bold.ttf")
            )
        }.getOrNull()
    }
}

/**
 * お題の結果のシェア画像 (全体・ブランド別 1 位・ブランド別まとめ・コメント・各ブランド) を描く。iOS `PollSharePoster` の移植。
 *
 * 縦長 (幅 1080px、高さは中身で 1350〜1920px)。地は 1 位の色を暗くした 1 色だけで、飾りは置かない。
 * 上に主役の絵・名前とお題、1〜3 位は順に小さくなる大きな絵、4 位からは 2 列。
 * ペアの 2 人は同じ大きさで横に並べ、重ねない。ユニットは全員の顔を枠の中に同じ大きさで並べる (1 人も省かない)。
 *
 * 何を載せるか・色・折ってよい所はコア (`pollShareSet` / `sharePosterColors` / `sharePosterText`)。
 * 字の幅を測って大きさと高さを決めるので、Compose ではなく Canvas で描く。数の意味と並びは iOS と同じにする。
 *
 * @param subject お題の主役。無ければ null。
 * @param winner 全体の 1 位 (ブランド別 1 位・まとめ・コメントの地の色にする)。
 */
class PollSharePoster(
    private val image: PollShareImage,
    items: Map<String, PollResultShareItem>,
    private val subject: PollResultShareItem?,
    winner: String?,
    private val type: PollShareType
) {
    companion object {
        const val WIDTH = 1080f
        const val MIN_HEIGHT = 1350f
        const val MAX_HEIGHT = 1920f

        private const val MARGIN = 72f
        private const val TOP = 88f

        /** いちばん下の行から画像の下端まで (足下の 1 行を含む)。 */
        private const val BOTTOM = 142f

        /** 順位の列の幅。 */
        private const val RANK_COLUMN = 66f
        private const val INNER = WIDTH - MARGIN * 2

        /** ユニットの顔を並べる枠の、高さに対する幅 (1〜3 位 / 4 位からの 1 列 / ブランド別まとめ・コメント)。 */
        private const val BIG_WIDE = 1.8f
        private const val LINE_WIDE = 3.6f
        private const val SMALL_WIDE = 1.8f

        /** 同票のユニットの間。 */
        private const val GROUP_GAP = 28f

        private val WHITE = white(1f)

        private fun white(alpha: Float): Int = (round(alpha * 255).toInt() shl 24) or 0xFFFFFF

        private fun color(c: ThemeRgb): Int {
            fun channel(v: Double) = round(v * 255).toInt().coerceIn(0, 255)
            return (0xFF shl 24) or (channel(c.r) shl 16) or (channel(c.g) shl 8) or channel(c.b)
        }

        /** ひらがなのあとと、句読点のあとで分ける (iOS `DailyPollRowLayout.pieces` と同じ)。 */
        private fun splitAfterKana(text: String): List<String> {
            fun isKana(c: Char) = c in 'ぁ'..'ん'
            val out = mutableListOf("")
            for (c in text) {
                val last = out.last().lastOrNull()
                if (last != null && (isKana(last) || last in "、。？」）") && !isKana(c) && c !in "ー、。？」）") out.add("")
                out[out.lastIndex] = out.last() + c
            }
            return out
        }
    }

    /** 各ブランドの画像では、ペアのそのブランドの子を先に出す (地の色もその子の色になる)。 */
    private val items = if (image.brandId == null) items else items.mapValues { it.value.ledBy(image.brandId) }

    private val ground: Int
    private val sub: Int
    private val tile: Int
    private val unit: String

    private val textPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG or Paint.LINEAR_TEXT_FLAG).apply {
        fontFeatureSettings = "'palt' 1"
    }
    private val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val imagePaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)

    init {
        val first = image.card.podium.firstOrNull()?.entityId ?: winner
        val colors = sharePosterColors(first?.let { this.items[it]?.seed })
        ground = color(colors.ground)
        sub = color(colors.sub)
        tile = color(colors.tile)
        val votes = L10n.Polls.unitVotes.text()
        // 「11票」はそのまま、「11 votes」は間を空ける。
        unit = if ((votes.firstOrNull() ?: '票').code < 128) " $votes" else votes
    }

    /** [scale] 1 で幅 1080px。見本の表示には小さくして使う。 */
    fun render(scale: Float = 1f): Bitmap {
        val plan = plan()
        val height = round(plan.height)
        val bitmap = Bitmap.createBitmap(round(WIDTH * scale).toInt(), round(height * scale).toInt(), Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        canvas.drawColor(ground)
        canvas.scale(scale, scale)
        plan.draw(canvas)
        footer(height, canvas)
        return bitmap
    }

    /** 測り終えた 1 枚。高さが決まってから描く。 */
    private class Plan(val height: Float, val draw: (Canvas) -> Unit)

    private fun plan(): Plan {
        image.comments?.let { return commentsPlan(it) }
        image.brandTops?.let { return topsPlan(it.flatten()) }
        image.digest?.let { return digestPlan(it) }
        return rankingPlan(image.card.podium + image.card.rest)
    }

    // MARK: - 上の部分

    /** [bottom] は中身を置き始める所。 */
    private class Header(val bottom: Float, val draw: (Canvas) -> Unit)

    /** 主役があれば左に大きな絵、右に名前とお題。無ければお題だけ。[heading] は何の画像か (「ブランド別 1位」)。 */
    private fun header(heading: String?): Header {
        val bottom: Float
        val body: (Canvas) -> Unit
        if (subject != null) {
            val grouped = subject.members.isNotEmpty()
            // ユニットは全員を 1 行に並べるので、枠を広く取る。
            val side = if (!hasVisual(subject)) 0f else if (grouped) 340f else 232f
            val x = MARGIN + if (side > 0) side + 36 else 0f
            val room = WIDTH - MARGIN - x
            val name = wrapOrFold(subject.name, size = if (side > 0) 82f else 92f, room = room, min = 46f)
            val question = wrapOrFold(image.card.title, size = 56f, room = room, min = 40f)
            val nameHeight = name.height(1.16f)
            val total = nameHeight + 30 + question.height(1.26f)
            val height = max(if (grouped) 160f else side, total)
            bottom = TOP + height + 60
            body = { canvas ->
                if (side > 0) visual(subject, MARGIN, TOP + (height - side) / 2, side, 12f, canvas)
                val y = TOP + (height - total) / 2
                lines(name, true, WHITE, x - 3, y + name.size * 0.88f, 1.16f, canvas)
                lines(question, true, WHITE, x - 2, y + nameHeight + 30 + question.size * 0.9f, 1.26f, canvas)
            }
        } else {
            val question = wrapOrFold(image.card.title, size = 76f, room = INNER, min = 48f)
            bottom = TOP + question.height(1.26f) + 60
            body = { canvas -> lines(question, true, WHITE, MARGIN - 2, TOP + question.size * 0.9f, 1.26f, canvas) }
        }
        if (heading == null) return Header(bottom + 12, body)
        return Header(bottom + 52) { canvas ->
            body(canvas)
            text(heading, false, 38f, sub, MARGIN, bottom - 4, canvas)
        }
    }

    private fun hasVisual(item: PollResultShareItem): Boolean =
        item.image != null || item.monogram != null || item.stubDate != null || item.partners.isNotEmpty() || item.members.isNotEmpty()

    private fun footer(height: Float, canvas: Canvas) {
        val tag = "#アイドルライブDB"
        val baseline = height - 58
        val tagWidth = width(tag, true, 25f)
        text(tag, true, 25f, white(0.95f), WIDTH - MARGIN - tagWidth, baseline, canvas)
        val note = image.card.subtitle
        text(note, false, shrink(note, false, 25f, room = INNER - tagWidth - 32, min = 16f), white(0.8f), MARGIN, baseline, canvas)
    }

    // MARK: - 全体・各ブランド

    private fun rankingPlan(rows: List<PollCardRow>): Plan {
        // 1〜3 位は同じ順位なら同じ大きさ (3 位が 3 人なら 3 人とも)。
        val big = rows.filter { it.rank <= 3u }
        val rest = rows.filter { it.rank > 3u }
        val paired = rows.any { items[it.entityId]?.partners.orEmpty().isNotEmpty() }
        val head = header(if (image.brandId == null) null else image.label)

        // 4 位から: 名前が 2 行に入れば 2 列、1 つでも入らなければ 1 列。ペアは絵が 2 枚並ぶので 1 列。
        val gutter = 44f
        val column = (INNER - gutter) / 2
        val votesWidth = rest.maxOfOrNull { width(votes(it.voteCount), false, 36f) } ?: 0f
        val grouped = rows.any { items[it.entityId]?.members.orEmpty().isNotEmpty() }
        val two = if (paired || grouped) null else fitAll(rest, room = column - RANK_COLUMN - 100 - 22, size = 40f, rows = 2, min = 26f)
        val isTwo = two != null && rest.isNotEmpty()
        val side = if (isTwo || grouped) 100f else if (paired) 96f else 88f
        // ユニットは人数で絵の幅が変わるので、いちばん広い組に名前の頭をそろえる。
        val facesColumn = rest.maxOfOrNull { facesWidth(faces(it.entityId, wide = LINE_WIDE), side) } ?: 0f
        val names = two ?: rest.map { row ->
            val room = INNER - RANK_COLUMN - facesColumn - 22 - votesWidth - 24
            restName(row, size = if (paired) 40f else 38f, room = room, rows = 2, min = 24f) ?: squeeze(name(row), true, 24f, room)
        }
        val half = if (isTwo) (rest.size + 1) / 2 else rest.size
        val count = half.toFloat()
        val restGap = if (isTwo) 34f else if (paired || grouped) 22f else 14f

        val base = if (paired || grouped) mapOf(1u to 236f, 2u to 196f, 3u to 172f) else mapOf(1u to 312f, 2u to 236f, 3u to 206f)
        var sides = big.map { base[it.rank] ?: 206f }
        var gap = 30f
        var middle = if (rest.isEmpty()) 0f else 64f
        val gaps = max(big.size - 1, 0).toFloat()
        fun total() = head.bottom + sides.sum() + gap * gaps + middle + count * side + max(0f, count - 1) * restGap + BOTTOM
        if (total() > MAX_HEIGHT) {
            // 先に間を詰め、足りなければ上の絵を小さくする。
            val slack = (gap - 14) * gaps + max(0f, middle - 36)
            val used = if (slack > 0) min(1f, (total() - MAX_HEIGHT) / slack) else 0f
            gap -= (gap - 14) * used
            if (middle > 36) middle -= (middle - 36) * used
            val over = total() - MAX_HEIGHT
            val sum = sides.sum()
            if (over > 0) sides = sides.map { floor(it * (sum - over) / sum) }
        }
        val first = sides.firstOrNull()
        if (total() < MIN_HEIGHT && first != null) {
            val sum = sides.sum()
            val grow = min((if (paired || grouped) 256f else 440f) / first, (sum + MIN_HEIGHT - total()) / sum)
            sides = sides.map { round(it * grow) }
            if (total() < MIN_HEIGHT) gap += min(50f, (MIN_HEIGHT - total()) / max(1f, gaps + if (rest.isEmpty()) 0f else 1f))
        }

        val (finalSides, finalGap, finalMiddle) = Triple(sides, gap, middle)
        return Plan(max(MIN_HEIGHT, total())) { canvas ->
            head.draw(canvas)
            var y = head.bottom
            big.zip(finalSides).forEach { (row, size) ->
                bigRow(row, y, size, canvas)
                y += size + finalGap
            }
            y += finalMiddle - finalGap
            rest.forEachIndexed { index, row ->
                // 左の列を上から下、次に右の列。
                val x = MARGIN + if (index >= half) column + gutter else 0f
                restRow(row, names[index], x, y + (index % max(half, 1)) * (side + restGap), side, facesColumn.takeUnless { isTwo }, canvas)
            }
        }
    }

    /** 1〜3 位のユニット。名前と票を上に、全員の顔をその下に幅いっぱいの 1 行で。 */
    private fun bigUnitRow(row: PollCardRow, members: List<PollResultShareItem>, y: Float, side: Float, canvas: Canvas) {
        val x = MARGIN + RANK_COLUMN
        val room = WIDTH - MARGIN - x
        val head = round(side * 0.36f)
        val baseline = y + head * 0.72f
        val votesSize = max(38f, round(side * 0.17f))
        val count = votes(row.voteCount)
        text("${row.rank}", true, 50f, WHITE, MARGIN, baseline, canvas)
        val name = name(row)
        val left = room - width(count, true, votesSize) - 28
        text(name, true, shrink(name, true, round(side * 0.27f), left, min = 12f), WHITE, x - 2, baseline, canvas)
        textRight(count, true, votesSize, sub, WIDTH - MARGIN, baseline, canvas)
        drawMembers(members, x, y + head, room, side - head, canvas)
    }

    private fun bigRow(row: PollCardRow, y: Float, side: Float, canvas: Canvas) {
        val members = items[row.entityId]?.members.orEmpty()
        if (members.isNotEmpty()) return bigUnitRow(row, members, y, side, canvas)
        val middle = y + side / 2
        val faces = faces(row.entityId)
        text("${row.rank}", true, 50f, WHITE, MARGIN, middle + 18, canvas)
        drawFaces(faces, MARGIN + RANK_COLUMN, y, side, canvas)
        val x = MARGIN + RANK_COLUMN + facesWidth(faces, side) + 34
        val name = bigName(row, side, room = WIDTH - MARGIN - x)
        val nameHeight = name.height(1.16f, trailing = true)
        val votesSize = max(38f, round(side * 0.16f))
        val start = middle - (nameHeight + votesSize * 1.3f) / 2
        lines(name, true, WHITE, x - 2, start + name.size * 0.93f, 1.16f, canvas)
        text(votes(row.voteCount), true, votesSize, sub, x, start + nameHeight + votesSize * 1.02f, canvas)
    }

    /** 1〜3 位の名前。1 行に入れば大きく、入らなければ 2〜3 行に折る。ペアは「×」のあとで必ず折る。 */
    private fun bigName(row: PollCardRow, side: Float, room: Float): Fitted {
        pairNames(row.entityId)?.let { (a, b) ->
            val two = largest(listOf("$a ×", b), from = round(side * 0.29f), to = 28f, room = room)
            if (two.fits && two.size >= 44) return two
            val split = splitAtSpaces(two.lines)
            return if (split.size > 2) largest(split, from = round(side * 0.24f), to = 24f, room = room) else two
        }
        val name = name(row)
        var fitted = wrap(name, size = max(56f, min(124f, side * 0.4f)), room = room, min = 0.5f, oneLine = 0.72f)
        if (fitted.size < 44 || !fitted.fits) fitted = fold(name, size = 64f, room = room, rows = 3, min = 24f) ?: fitted
        if (fitted.lines.size > 1) fitted = fitted.copy(size = min(fitted.size, side * if (fitted.lines.size > 2) 0.2f else 0.24f))
        return fitted
    }

    /** 「エミリー スチュアート ×」を空白で 2 行にする (「×」だけの行は作らない)。 */
    private fun splitAtSpaces(lines: List<String>): List<String> = lines.flatMap { line ->
        val space = line.indexOf(' ')
        if (space < 0 || space == line.lastIndex || line[space + 1] == '×') listOf(line)
        else listOf(line.substring(0, space), line.substring(space + 1))
    }

    private fun restRow(row: PollCardRow, name: Fitted, x: Float, y: Float, side: Float, facesColumn: Float?, canvas: Canvas) {
        val middle = y + side / 2
        val faces = faces(row.entityId, wide = LINE_WIDE)
        text("${row.rank}", false, 36f, sub, x, middle + 13, canvas)
        drawFaces(faces, x + RANK_COLUMN, y, side, canvas)
        val left = x + RANK_COLUMN + (facesColumn ?: facesWidth(faces, side)) + 22
        val height = name.height(1.2f, trailing = true)
        // 2 列のときは票を名前の下に置く。
        if (facesColumn == null) {
            val votesSize = if (name.lines.size > 1) 30f else 34f
            val start = middle - (height + votesSize * 1.25f) / 2
            lines(name, true, WHITE, left, start + name.size * 0.95f, 1.2f, canvas)
            text(votes(row.voteCount), false, votesSize, sub, left, start + height + votesSize, canvas)
        } else {
            lines(name, true, WHITE, left, middleBaseline(name, middle), 1.2f, canvas)
            textRight(votes(row.voteCount), false, 36f, sub, WIDTH - MARGIN, middle + 13, canvas)
        }
    }

    /** 行の間 1.2 倍の字を [middle] の高さの真ん中に置くときの、1 行目の位置。 */
    private fun middleBaseline(name: Fitted, middle: Float): Float =
        middle + name.size * 0.36f - (name.lines.size - 1) / 2f * name.size * 1.2f

    private fun fitAll(entries: List<PollCardRow>, room: Float, size: Float, rows: Int, min: Float): List<Fitted>? =
        entries.map { restName(it, size, room, rows, min) ?: return null }

    /** 4 位からの名前。入らなければ null。 */
    private fun restName(row: PollCardRow, size: Float, room: Float, rows: Int, min: Float, brandId: String? = null): Fitted? {
        val name = name(row, brandId)
        val single = shrink(name, true, size, room, min = size * 0.84f)
        if (width(name, true, single) <= room) return Fitted(single, listOf(name))
        pairNames(row.entityId, brandId)?.let { (a, b) ->
            val two = largest(listOf("$a ×", b), from = size * 0.9f, to = min, room = room)
            if (two.fits && two.size >= 24) return two
            val split = splitAtSpaces(two.lines)
            if (split.size > 2) {
                val three = largest(split, from = size * 0.72f, to = min, room = room)
                if (three.fits && three.size > two.size || !two.fits) return three
            }
            if (two.fits) return two
        }
        val wrapped = wrap(name, size = size * 0.84f, room = room, min = min / (size * 0.84f), oneLine = 1f)
        if (wrapped.fits && wrapped.size >= min && wrapped.lines.size <= rows) return wrapped
        return fold(name, size = size * 0.84f, room = room, rows = rows, min = min)
    }

    // MARK: - ブランド別 1 位

    private fun topsPlan(tops: List<PollBrandTop>): Plan {
        val head = header(image.label)
        return if (tops.size <= 3) topsList(tops, head) else topsGrid(tops, head)
    }

    /** 1 位の絵。同票の 2 つも重ねずに並べる (ユニットは組ごとに分ける)。 */
    private fun topFaces(top: PollBrandTop): Faces {
        val all = top.entityIds.map { faces(it, top.brandId) }
        return Faces(all.flatMap { it.groups }, if (all.any { it.wide != null }) BIG_WIDE else null)
    }

    private fun topNames(top: PollBrandTop): List<String> {
        val names = top.entityIds.map { items[it]?.ledBy(top.brandId)?.name.orEmpty() }
        return if (names.size > 1) listOf(names[0], top.moreLabel ?: names[1]) else names
    }

    /** 3 ブランドまでは縦に並べる。 */
    private fun topsList(tops: List<PollBrandTop>, head: Header): Plan {
        // ユニットは枠の中に並べるので、1 つの絵と数える。
        val side = when (tops.maxOfOrNull { top -> topFaces(top).let { if (it.wide == null) it.items.size else 1 } } ?: 1) {
            0, 1 -> 260f
            2 -> 200f
            else -> 120f
        }
        val top = head.bottom + 8
        val free = MIN_HEIGHT - BOTTOM - top - side * tops.size
        val gap = min(96f, max(44f, free / max(tops.size, 1)))
        val height = top + side * tops.size + gap * max(tops.size - 1, 0) + BOTTOM
        return Plan(max(MIN_HEIGHT, height)) { canvas ->
            head.draw(canvas)
            tops.forEachIndexed { index, entry ->
                val y = top + index * (side + gap)
                val faces = topFaces(entry)
                drawFaces(faces, MARGIN, y, side, canvas)
                val x = MARGIN + facesWidth(faces, side) + 34
                val room = WIDTH - MARGIN - x
                val names = topNames(entry)
                val name = if (names.size == 1) wrapOrFold(names[0], size = 64f, room = room, min = 28f)
                else largest(names, from = 46f, to = 20f, room = room)
                val nameHeight = name.height(1.18f, trailing = true)
                val start = y + (side - (45 + nameHeight + 52)) / 2
                text(entry.label, true, shrink(entry.label, true, 30f, room, min = 18f), sub, x, start + 28, canvas)
                lines(name, true, WHITE, x - 2, start + 45 + name.size * 0.95f, 1.18f, canvas)
                text(votes(entry.voteCount), false, 38f, sub, x, start + 45 + nameHeight + 40, canvas)
            }
        }
    }

    private class Slot(val top: PollBrandTop, val faces: Faces, val name: Fitted)

    private fun topsGrid(tops: List<PollBrandTop>, head: Header): Plan {
        val paired = tops.any { top -> top.entityIds.any { items[it]?.partners.orEmpty().isNotEmpty() } }
        val columns = if (paired || tops.size == 4) 2 else if (tops.size <= 9) 3 else 4
        val gutter = if (columns == 2) 48f else 34f
        val column = floor((INNER - gutter * (columns - 1)) / columns)
        val nameSize = if (columns == 4) 32f else 42f
        val rows = tops.chunked(columns).map { row ->
            row.map { top ->
                val names = topNames(top)
                val fitted = if (names.size > 1) largest(names, from = nameSize * 0.86f, to = 18f, room = column)
                else gridName(names.firstOrNull().orEmpty(), nameSize, column)
                Slot(top, topFaces(top), fitted)
            }
        }

        /** 絵を除いた 1 段の高さ (ブランド名・名前・票)。 */
        fun textHeight(row: List<Slot>) = 44 + 14 + (row.maxOfOrNull { it.name.height(1.16f, trailing = true) } ?: 0f) + 46

        // ユニットは列の幅いっぱいの 1 行に並べる。
        fun natural(faces: Faces): Float {
            if (faces.wide == null) return facesSide(faces.items.size, column)
            val room = groupRoom(faces, column)
            return faces.groups.maxOfOrNull { faceRow(it, room, column).side.toFloat() } ?: 0f
        }
        val photos = rows.map { row -> row.maxOfOrNull { natural(it.faces) } ?: 0f }
        val gap = 52f
        val fixed = head.bottom + rows.sumOf { textHeight(it).toDouble() }.toFloat() + gap * (rows.size - 1) + BOTTOM
        // 高さに入らないときは絵を小さくする。
        val limit = (MAX_HEIGHT - fixed) / rows.size
        val capped = if (photos.sum() + fixed > MAX_HEIGHT) photos.map { min(it, max(90f, limit)) } else photos
        val height = fixed + capped.sum()
        val spare = max(0f, MIN_HEIGHT - height) / rows.size

        return Plan(max(MIN_HEIGHT, height)) { canvas ->
            head.draw(canvas)
            var y = head.bottom
            rows.forEachIndexed { index, row ->
                row.forEachIndexed { slotIndex, slot ->
                    val x = MARGIN + slotIndex * (column + gutter)
                    text(slot.top.label, true, shrink(slot.top.label, true, 28f, column, min = 16f), sub, x, y + 26, canvas)
                    val side = min(natural(slot.faces), capped[index])
                    drawFaces(Faces(slot.faces.groups, slot.faces.wide?.let { column / max(side, 1f) }), x, y + 44, side, canvas)
                    val start = y + 44 + side + 14
                    lines(slot.name, true, WHITE, x, start + slot.name.size * 0.86f, 1.16f, canvas)
                    text(votes(slot.top.voteCount), false, 32f, sub, x, start + slot.name.height(1.16f, trailing = true) + 32, canvas)
                }
                y += textHeight(row) + capped[index] + gap + min(spare, 60f)
            }
        }
    }

    private fun gridName(name: String, size: Float, room: Float): Fitted {
        val single = shrink(name, true, size, room, min = size * 0.72f)
        if (width(name, true, single) <= room) return Fitted(single, listOf(name))
        return fold(name, size = size * 0.76f, room = room, rows = 2, min = 20f) ?: squeeze(name, true, 20f, room)
    }

    // MARK: - ブランド別まとめ

    private fun digestPlan(brands: List<PollDigestBrand>): Plan {
        val head = header(image.label)
        val paired = brands.any { brand -> brand.rows.any { items[it.entityId]?.partners.orEmpty().isNotEmpty() } }
        val gutter = 52f
        val column = (INNER - gutter) / 2
        val blocks = brands.chunked(2)
        val firstRow = if (paired) 112f else 108f
        val otherRow = if (paired) 96f else 84f
        fun blockHeight(brand: PollDigestBrand) =
            56 + if (brand.rows.isEmpty()) 0f else firstRow + otherRow * (brand.rows.size - 1)

        val tall = blocks.map { pair -> pair.maxOf { blockHeight(it) } }
        val gap = 40f
        val natural = tall.sum() + gap * max(blocks.size - 1, 0)
        val k = min(1f, (MAX_HEIGHT - head.bottom - BOTTOM) / max(natural, 1f))
        val height = head.bottom + natural * k + BOTTOM
        val spare = min(60f, max(0f, MIN_HEIGHT - height) / max(blocks.size, 1))

        return Plan(max(MIN_HEIGHT, height)) { canvas ->
            head.draw(canvas)
            var y = head.bottom
            blocks.forEachIndexed { index, pair ->
                pair.forEachIndexed { side, brand ->
                    val x = MARGIN + side * (column + gutter)
                    text(brand.label, true, shrink(brand.label, true, 30 * k, column, min = 16f), sub, x, y + 26 * k, canvas)
                    fill(x, y + 42 * k, column, 2f, white(0.2f), canvas)
                    var rowTop = y + 56 * k
                    // 名前の頭を、そのブランドでいちばん幅の広い絵にそろえる (人数の違うユニット)。
                    val large = round((if (paired) 84f else 92f) * k)
                    val facesColumn = brand.rows.maxOfOrNull { facesWidth(faces(it.entityId, brand.brandId, SMALL_WIDE), large) } ?: 0f
                    brand.rows.forEachIndexed { rank, row ->
                        val rowHeight = (if (rank == 0) firstRow else otherRow) * k
                        digestRow(row, brand.brandId, rank == 0, paired, facesColumn, x, rowTop, column, rowHeight, k, canvas)
                        rowTop += rowHeight
                    }
                }
                y += tall[index] * k + gap * k + spare
            }
        }
    }

    private fun digestRow(
        row: PollCardRow, brandId: String, isFirst: Boolean, paired: Boolean, column: Float,
        x: Float, y: Float, columnWidth: Float, height: Float, k: Float, canvas: Canvas
    ) {
        // 2 位・3 位の絵は 1 位の絵の幅の真ん中に置き、名前の頭をそろえる。
        val large = if (paired) 84f else 92f
        val small = if (paired) 66f else 70f
        val side = round((if (isFirst) large else small) * k)
        val faces = faces(row.entityId, brandId, SMALL_WIDE)
        val middle = y + height / 2
        drawFaces(faces, x + (column - facesWidth(faces, side)) / 2, middle - side / 2, side, canvas)
        val count = "${row.voteCount}"
        val countSize = (if (isFirst) 36f else 32f) * k
        textRight(count, isFirst, countSize, sub, x + columnWidth, middle + countSize * 0.36f, canvas)
        val left = x + column + 16
        val room = x + columnWidth - width(count, true, countSize) - 14 - left
        val size = (if (isFirst) (if (paired) 33f else 40f) else (if (paired) 30f else 35f)) * k
        val fitted = restName(row, size, room, rows = 2, min = 18f, brandId) ?: squeeze(name(row, brandId), true, 18f, room)
        lines(fitted, true, white(if (isFirst) 1f else 0.92f), left, middleBaseline(fitted, middle), 1.2f, canvas)
    }

    // MARK: - コメント

    private class CommentBlock(
        val body: Fitted, val faces: Faces, val by: List<String>, val side: Float, val x: Float, val height: Float
    )

    /** 文は途中で切らない。入る中でいちばん大きい字にする。 */
    private fun commentsPlan(comments: List<PollCardComment>): Plan {
        val head = header(image.card.kicker)
        val only = comments.size == 1
        val largest = when (comments.size) {
            0, 1 -> 60f
            2 -> 52f
            3 -> 42f
            else -> 38f
        }
        val side = if (only) 240f else if (comments.size == 2) 160f else 124f
        val least = 56f
        var blocks = emptyList<CommentBlock>()
        for (size in listOf(60f, 56f, 52f, 48f, 42f, 38f, 35f, 32f, 29f, 26f, 23f, 20f).filter { it <= largest }) {
            blocks = comments.map { commentBlock(it, size, side, only) }
            if (head.bottom + blocks.heights() + least * (comments.size - 1) + BOTTOM <= MAX_HEIGHT) break
        }
        val used = blocks.heights()
        val gaps = max(comments.size - 1, 0).toFloat()
        val free = MIN_HEIGHT - head.bottom - BOTTOM - used
        val gap = if (gaps > 0) min(160f, max(least, free / (gaps + 0.5f))) else 0f
        // 1 件だけのときは、余った高さの上寄りに置く。
        val start = head.bottom + if (only) max(0f, free) * 0.3f else 8f
        return Plan(max(MIN_HEIGHT, head.bottom + used + gap * gaps + BOTTOM)) { canvas ->
            head.draw(canvas)
            var y = start
            blocks.forEachIndexed { index, block ->
                if (index > 0) fill(MARGIN, y - gap / 2, INNER, 2f, white(0.16f), canvas)
                draw(block, y, only, canvas)
                y += block.height + gap
            }
        }
    }

    private fun List<CommentBlock>.heights(): Float = map { it.height }.sum()

    private fun commentBlock(comment: PollCardComment, size: Float, full: Float, isOnly: Boolean): CommentBlock {
        // 投票先を伏せるお題と、引けなかった投票先では絵を置かない。
        val voted = comment.entityId?.let { items[it] }
        val faces = if (voted == null) Faces(emptyList(), null) else faces(comment.entityId.orEmpty(), wide = if (isOnly) LINE_WIDE else SMALL_WIDE)
        val side = if (faces.items.isEmpty()) 0f else full
        val x = MARGIN + if (isOnly || faces.items.isEmpty()) 0f else facesWidth(faces, side) + 34
        val room = WIDTH - MARGIN - x
        val body = Fitted(size, comment.body.lines().flatMap { paragraph(it, size, room) })
        var by = listOf(comment.authorName)
        if (voted != null) {
            val label = L10n.Polls.resultShareVotedFor(name = voted.name).text()
            val joined = "${comment.authorName} $label"
            by = if (width(joined, false, 28f) <= room) listOf(joined) else listOf(comment.authorName, label.trim(' ', '・', '·'))
        }
        val height = body.height(1.42f, trailing = true) + 8 + by.size * 38
        return CommentBlock(body, faces, by, side, x, if (isOnly) side + (if (side > 0) 44 else 0) + height else max(side, height))
    }

    private fun draw(block: CommentBlock, y: Float, isOnly: Boolean, canvas: Canvas) {
        drawFaces(block.faces, MARGIN, y, block.side, canvas)
        val top = y + if (isOnly && block.side > 0) block.side + 44 else 0f
        lines(block.body, true, WHITE, block.x, top + block.body.size * 0.98f, 1.42f, canvas)
        var baseline = top + block.body.height(1.42f, trailing = true) + 8 + 26
        for (line in block.by) {
            text(line, false, shrink(line, false, 28f, WIDTH - MARGIN - block.x, min = 16f), sub, block.x, baseline, canvas)
            baseline += 38
        }
    }

    // MARK: - 候補の絵と名前

    /** [brandId] はブランド別 1 位・まとめのブランド (ペアのそのブランドの子を先に出す)。 */
    private fun name(row: PollCardRow, brandId: String? = null): String = items[row.entityId]?.ledBy(brandId)?.name.orEmpty()
    private fun votes(count: UInt): String = "$count$unit"

    /** 候補 1 つぶんの絵。[wide] が無ければ同じ大きさで横 1 列、あれば高さの [wide] 倍の幅の 1 行に、入らない分は重ねて並べる (ユニット)。 */
    private class Faces(
        /** 候補ごとの絵。同票の 2 ユニットは 2 つになり、枠を分けて間を空ける (1 つの大きなユニットに見せない)。 */
        val groups: List<List<PollResultShareItem>>,
        val wide: Float?
    ) {
        val items: List<PollResultShareItem> get() = groups.flatten()
    }

    /** 枠の幅 [width] のうち、1 組が使える幅。 */
    private fun groupRoom(faces: Faces, width: Float): Float {
        val count = max(faces.groups.size, 1)
        return (width - GROUP_GAP * (count - 1)) / count
    }

    /** 1 組を並べたときに実際に使う幅。 */
    private fun groupWidth(group: List<PollResultShareItem>, width: Float, height: Float): Float =
        faceRow(group, width, height).width.toFloat()

    private fun faceRow(group: List<PollResultShareItem>, width: Float, height: Float): UnitFaceRow =
        unitFaceRow(group.size.toUInt(), width.toDouble(), height.toDouble())

    /** 並べる絵。ペアは 2 人 (左が先の名前)、ユニットは全員。 */
    private fun faces(id: String, brandId: String? = null, wide: Float = BIG_WIDE): Faces {
        val item = items[id]?.ledBy(brandId) ?: return Faces(listOf(listOf(PollResultShareItem("", null))), null)
        if (item.members.isNotEmpty()) return Faces(listOf(item.members), wide)
        return Faces(listOf(item.partners.ifEmpty { listOf(item) }), null)
    }

    private fun pairNames(id: String, brandId: String? = null): Pair<String, String>? =
        items[id]?.ledBy(brandId)?.partners?.takeIf { it.size == 2 }?.let { it[0].name to it[1].name }

    private fun faceGap(side: Float): Float = max(6f, round(side * 0.045f))

    private fun facesWidth(faces: Faces, side: Float): Float {
        if (faces.wide != null) {
            val room = groupRoom(faces, side * faces.wide)
            return faces.groups.map { groupWidth(it, room, side) }.sum() + GROUP_GAP * max(faces.groups.size - 1, 0)
        }
        return faces.items.size * side + max(faces.items.size - 1, 0) * faceGap(side)
    }

    /** 幅いっぱいに並べたときの 1 枚の大きさ。 */
    private fun facesSide(count: Int, room: Float): Float {
        val n = max(count, 1)
        return min(440f, floor((room - (n - 1) * 10) / n))
    }

    private fun drawFaces(faces: Faces, x: Float, y: Float, side: Float, canvas: Canvas) {
        if (faces.wide != null) {
            val room = groupRoom(faces, side * faces.wide)
            var left = x
            for (group in faces.groups) {
                drawMembers(group, left, y, room, side, canvas)
                left += groupWidth(group, room, side) + GROUP_GAP
            }
            return
        }
        faces.items.forEachIndexed { index, face ->
            visual(face, x + index * (side + faceGap(side)), y, side, min(14f, side * 0.1f), canvas)
        }
    }

    /** ユニットの全員を 1 行に。入らない分だけ重ね、左の人ほど手前に置く。余った高さは上下に分ける。 */
    private fun drawMembers(members: List<PollResultShareItem>, x: Float, y: Float, width: Float, height: Float, canvas: Canvas) {
        val row = faceRow(members, width, height)
        val side = row.side.toFloat()
        val edge = row.edge.toFloat()
        val top = y + (height - side) / 2
        val radius = min(14f, side * 0.1f)
        for (index in members.indices.reversed()) {
            val member = members[index]
            val left = x + index * row.step.toFloat()
            if (edge > 0) {
                fillPaint.color = ground
                canvas.drawRoundRect(RectF(left - edge, top - edge, left + side + edge, top + side + edge), radius + edge, radius + edge, fillPaint)
            }
            // 写真の無い人は、その人の色の地に頭の字。
            val fill = if (member.image == null && member.seed != null) color(sharePosterColors(member.seed).tile) else tile
            visual(member, left, top, side, radius, canvas, fill)
        }
    }

    /** 絵は上寄せで切る (縦長の写真で顔が切れにくい)。絵が無ければ、ライブは日付、ほかは名前の頭の字。 */
    private fun visual(item: PollResultShareItem, x: Float, y: Float, side: Float, radius: Float, canvas: Canvas, ground: Int = tile) {
        if (item.members.isNotEmpty()) return drawMembers(item.members, x, y, side, side, canvas)
        if (item.partners.size == 2) {
            val half = (side - faceGap(side / 2)) / 2
            drawFaces(Faces(listOf(item.partners), null), x, y + (side - half) / 2, half, canvas)
            return
        }
        val frame = RectF(x, y, x + side, y + side)
        val picture = item.image?.asAndroidBitmap()
        if (picture != null && picture.width > 0 && picture.height > 0) {
            // 切り抜きの縁をなめらかにするため、角の丸い地を塗ってから、その上にだけ絵を重ねる。
            canvas.save()
            canvas.clipPath(Path().apply { addRoundRect(frame, radius, radius, Path.Direction.CW) })
            val fitted = nearest(picture, side)
            val scale = max(side / fitted.width, side / fitted.height)
            val seenWidth = side / scale
            val left = (fitted.width - seenWidth) / 2
            val source = Rect(floor(left).toInt(), 0, ceil(left + seenWidth).toInt().coerceAtMost(fitted.width), ceil(side / scale).toInt().coerceAtMost(fitted.height))
            canvas.drawBitmap(fitted, source, frame, imagePaint)
            canvas.restore()
            return
        }
        fillPaint.color = ground
        canvas.drawRoundRect(frame, radius, radius, fillPaint)
        val ink = white(0.9f)
        val date = item.stubDate
        if (date != null) {
            textCenter(date.first, true, side * 0.2f, ink, x + side / 2, y + side * 0.34f, canvas)
            textCenter(date.second, true, side * 0.42f, ink, x + side / 2, y + side * 0.76f, canvas)
        } else if (item.name.isNotEmpty()) {
            val first = item.name.substring(0, item.name.offsetByCodePoints(0, 1))
            textCenter(first, true, side * 0.42f, ink, x + side / 2, y + side * 0.65f, canvas)
        }
    }

    /** 何分の 1 にも縮める絵は、半分ずつ小さくしてから描く (1 度に縮めるとギザギザになる)。 */
    private fun nearest(picture: Bitmap, side: Float): Bitmap {
        var out = if (picture.config == Bitmap.Config.HARDWARE) picture.copy(Bitmap.Config.ARGB_8888, false) else picture
        while (min(out.width, out.height) >= side * 2) out = Bitmap.createScaledBitmap(out, out.width / 2, out.height / 2, true)
        return out
    }

    // MARK: - 字を組む

    /** 大きさの決まった字。 */
    private data class Fitted(val size: Float, val lines: List<String>, val fits: Boolean = true) {
        /** 行の高さの合計。[trailing] は最後の行の下の間も含める。 */
        fun height(step: Float, trailing: Boolean = false): Float =
            size * step * lines.size - if (trailing) 0f else size * (step - 1)
    }

    /** [room] に入るところまで小さくした大きさ ([min] より下げない)。 */
    private fun shrink(text: String, isBold: Boolean, size: Float, room: Float, min: Float): Float {
        val width = width(text, isBold, size)
        return if (width <= room) size else max(min, floor(size * room / width * 2) / 2)
    }

    /** 1 行に、入るまで小さくする。最後の手段。 */
    private fun squeeze(text: String, isBold: Boolean, size: Float, room: Float): Fitted =
        Fitted(shrink(text, isBold, size, room, min = 8f), listOf(text))

    /** 決まった行を、全部が入るいちばん大きい字で。 */
    private fun largest(lines: List<String>, from: Float, to: Float, room: Float): Fitted {
        val size = lines.minOfOrNull { shrink(it, true, from, room, min = to) } ?: from
        return Fitted(size, lines, fits = lines.all { width(it, true, size) <= room + 1 })
    }

    /** 題と主役の名前。2 行まで、長いときだけ 3 行、とても長いときは 5 行まで。 */
    private fun wrapOrFold(text: String, size: Float, room: Float, min: Float): Fitted {
        // 「Kアリー / ナ」のように語の途中で折るのは、3 行でも入らないときだけ。
        val natural = wrap(text, size, room, min / size, oneLine = 0.8f, naturalOnly = true)
        if (natural.fits && natural.size > min + 1) return natural
        fold(text, size * 0.8f, room, rows = 3, min = min * 0.7f)?.let { return it }
        val broken = wrap(text, size, room, min / size, oneLine = 0.8f)
        if (broken.fits && broken.size > min + 1) return broken
        return fold(text, min * 0.7f, room, rows = 5, min = min * 0.45f) ?: squeeze(text, true, min, room)
    }

    private class Candidate(val lines: List<String>, val penalty: Double, val width: Float)

    /** 1 行 ([oneLine] 倍まで小さくしてよい) か、ことばの切れ目で 2 行。どちらも入らなければ `fits` が false。 */
    private fun wrap(
        text: String, size: Float, room: Float, min: Float, oneLine: Float, naturalOnly: Boolean = false
    ): Fitted {
        val single = width(text, true, 100f) / 100
        if (single * size * oneLine <= room) return Fitted(shrink(text, true, size, room, min = size * oneLine), listOf(text))
        // 幅は大きさに比例するので、1 度だけ測る。
        val breaks = sharePosterText(text).breaks.map {
            Candidate(listOf(it.head, it.tail), it.penalty, max(width(it.head, true, 100f), width(it.tail, true, 100f)) / 100)
        }
        // ことばの切れ目で折れるなら、少し小さくなってもそちらを選ぶ。
        for (limit in if (naturalOnly) listOf(0.1, 0.3) else listOf(0.1, 0.3, Double.POSITIVE_INFINITY)) {
            val least = size * if (limit.isInfinite()) min else max(min, 0.6f)
            var current = size
            while (current >= least) {
                breaks.filter { it.width * current <= room && it.penalty <= limit }
                    .minByOrNull { it.width * current / room + it.penalty }
                    ?.let { return Fitted(current, it.lines) }
                current -= 2
            }
        }
        return Fitted(size * min, listOf(text), fits = single * size * min <= room)
    }

    /** 語の途中で切らずに、[rows] 行までに折る。入らなければ null。 */
    private fun fold(text: String, size: Float, room: Float, rows: Int, min: Float): Fitted? {
        val pieces = sharePosterText(text).pieces
        var current = size
        while (current >= min) {
            val lines = pack(pieces, current, room)
            if (lines.size <= rows && lines.all { width(it, true, current) <= room }) return Fitted(current, lines)
            current -= 2
        }
        return null
    }

    /** コメントの 1 段落。文節のような切れ目で折り、それで幅を超える所は語で、1 語で幅を超える所 (長い英数字など) は字で折る。 */
    private fun paragraph(text: String, size: Float, room: Float): List<String> {
        val phrases = mutableListOf<String>()
        for (phrase in splitAfterKana(text)) {
            val last = phrases.lastOrNull()
            // 「盛り / 上がり」は 1 語なので離さない。
            if (last != null && last.length == 2 && last.last() in "りきちみびぎけげせべめれえっ") phrases[phrases.lastIndex] = last + phrase
            else phrases.add(phrase)
        }
        val pieces = phrases.flatMap { phrase ->
            if (width(phrase, true, size) <= room) listOf(phrase)
            else sharePosterText(phrase).pieces.flatMap { piece ->
                if (width(piece, true, size) <= room) listOf(piece) else piece.characters()
            }
        }
        return pack(pieces, size, room).ifEmpty { listOf("") }
    }

    private fun String.characters(): List<String> = buildList {
        var at = 0
        while (at < length) {
            val next = offsetByCodePoints(at, 1)
            add(substring(at, next))
            at = next
        }
    }

    private fun pack(pieces: List<String>, size: Float, room: Float): List<String> {
        val lines = mutableListOf<String>()
        var line = ""
        for (piece in pieces) {
            if (line.isNotEmpty() && width((line + piece).trim(), true, size) > room) {
                lines.add(line.trim())
                line = piece
            } else {
                line += piece
            }
        }
        if (line.isNotEmpty()) lines.add(line.trim())
        return lines
    }

    // MARK: - 描く

    private fun width(text: String, isBold: Boolean, size: Float): Float {
        textPaint.typeface = type.of(isBold)
        textPaint.textSize = size
        return textPaint.measureText(text)
    }

    private fun lines(fitted: Fitted, isBold: Boolean, color: Int, x: Float, baseline: Float, step: Float, canvas: Canvas) {
        fitted.lines.forEachIndexed { index, line ->
            text(line, isBold, fitted.size, color, x, baseline + index * fitted.size * step, canvas)
        }
    }

    private fun text(string: String, isBold: Boolean, size: Float, color: Int, x: Float, baseline: Float, canvas: Canvas) {
        textPaint.typeface = type.of(isBold)
        textPaint.textSize = size
        textPaint.color = color
        canvas.drawText(string, x, baseline, textPaint)
    }

    private fun textRight(string: String, isBold: Boolean, size: Float, color: Int, right: Float, baseline: Float, canvas: Canvas) =
        text(string, isBold, size, color, right - width(string, isBold, size), baseline, canvas)

    private fun textCenter(string: String, isBold: Boolean, size: Float, color: Int, center: Float, baseline: Float, canvas: Canvas) =
        text(string, isBold, size, color, center - width(string, isBold, size) / 2, baseline, canvas)

    private fun fill(x: Float, y: Float, width: Float, height: Float, color: Int, canvas: Canvas) {
        fillPaint.color = color
        canvas.drawRect(x, y, x + width, y + height, fillPaint)
    }
}
