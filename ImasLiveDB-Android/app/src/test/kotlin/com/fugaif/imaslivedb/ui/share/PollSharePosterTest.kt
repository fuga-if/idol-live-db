package com.fugaif.imaslivedb.ui.share

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import androidx.compose.ui.graphics.asImageBitmap
import androidx.test.core.app.ApplicationProvider
import com.fugaif.imaslivedb.ui.polls.PollResultShareItem
import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.GraphicsMode
import uniffi.imas_core.BrandShortName
import uniffi.imas_core.PollCardComment
import uniffi.imas_core.PollCardEntryInput
import uniffi.imas_core.PollCardTarget
import uniffi.imas_core.PollEntryBrand
import uniffi.imas_core.PollResultCardInput
import uniffi.imas_core.PollShareComments
import uniffi.imas_core.PollShareSet
import uniffi.imas_core.PollShareSetInput
import uniffi.imas_core.pollShareSet

/**
 * お題の結果のシェア画像を実際に描く。画像は `app/build/poll-share/` に書き出す (目で見比べるため)。
 * 絵は色の四角で代える (アイドルの画像・ジャケットはリポジトリに置かない)。iOS `PollSharePosterTests` と同じお題。
 */
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
class PollSharePosterTest {
    private data class Entry(
        val id: String,
        val votes: Int,
        val brand: String = "ml",
        val color: String = "#274079",
        val hasImage: Boolean = true,
        val pair: List<String> = emptyList()
    )

    private val type by lazy {
        val found = PollShareType.bundled(ApplicationProvider.getApplicationContext<Context>().assets)
        assertNotNull("書体 (LINE Seed JP) がアプリに入っていない", found)
        found!!
    }

    private val brands = listOf(
        "765as" to "765AS", "876" to "876", "cg" to "シンデレラ", "ml" to "ミリオン", "sidem" to "SideM",
        "sc" to "シャイニーカラーズ", "gakuen" to "学マス"
    ).map { (id, name) -> BrandShortName(id, name) }

    private val people = listOf(
        Entry("桜守歌織", 11), Entry("高垣楓", 9, "cg", "#47D7AC"), Entry("水嶋咲", 8, "sidem", "#FA7EB4"),
        Entry("音無小鳥", 7, "765as", "#FFF98E", hasImage = false), Entry("秋月涼", 6, "sidem", "#B2D468"),
        Entry("倉本千奈", 6, "gakuen", "#F8AC5E"), Entry("馬場このみ", 4, color = "#F1BECB"), Entry("桑山千雪", 4, "sc", "#FBFAFA"),
        Entry("北村想楽", 4, "sidem", "#3F7735"), Entry("安部菜々", 3, "cg", "#EF4A81"), Entry("灯里愛夏", 3, "876", "#E85786")
    )

    private fun picture(hex: String): Bitmap {
        val bitmap = Bitmap.createBitmap(200, 260, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        canvas.drawColor(Color.parseColor(hex))
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = 0x8CFFFFFF.toInt() }
        canvas.drawOval(50f, 30f, 150f, 130f, paint)
        canvas.drawOval(25f, 140f, 175f, 320f, paint)
        return bitmap
    }

    private fun items(entries: List<Entry>): Map<String, PollResultShareItem> = entries.associate { entry ->
        val image = if (entry.hasImage) picture(entry.color).asImageBitmap() else null
        entry.id to PollResultShareItem(
            entry.id, entry.color, image = image.takeIf { entry.pair.isEmpty() },
            partners = entry.pair.mapIndexed { index, name ->
                PollResultShareItem(name, entry.color, image, brandId = entry.brand.split("|").let { it.getOrNull(index) ?: it.first() })
            }
        )
    }

    private fun set(entries: List<Entry>, title: String, target: PollCardTarget, comments: PollShareComments? = null): PollShareSet =
        pollShareSet(
            PollShareSetInput(
                card = PollResultCardInput(
                    title = title, target = target, isActive = false, endsAtEpochMs = 1_798_729_200_000, nowEpochMs = 1_798_729_200_000,
                    tzOffsetSeconds = 32_400, totalVotes = null, entries = entries.map { PollCardEntryInput(it.id, it.votes.toUInt()) }
                ),
                entryBrands = entries.map { PollEntryBrand(it.id, it.brand.split("|")) },
                brandOrder = brands.map { it.brandId }, brandNames = brands, scopeBrandIds = emptyList(), comments = comments
            )
        )

    private fun subject(name: String) = PollResultShareItem(name, null, picture("#3A806E").asImageBitmap())

    private fun comments(vararg bodies: Pair<String, String>, total: UInt = 12u) = PollShareComments(
        bodies.mapIndexed { index, (body, id) -> PollCardComment(body, "見本の名前${index + 1}", id) }, total
    )

    /** 組の画像を全部描いて、幅と高さ・地が塗れていることを見る。 */
    private fun draw(
        name: String, set: PollShareSet, entries: List<Entry>, subject: PollResultShareItem? = null, keys: Set<String>? = null,
        items: Map<String, PollResultShareItem> = items(entries)
    ) {
        val folder = File("build/poll-share").apply { mkdirs() }
        for (image in set.images.filter { keys == null || it.key in keys }) {
            val winner = set.images.first().card.podium.first().entityId
            val drawn = PollSharePoster(image, items, subject, winner, type).render()
            assertEquals(name, PollSharePoster.WIDTH.toInt(), drawn.width)
            assertTrue("$name ${image.key}: ${drawn.height}", drawn.height.toFloat() in PollSharePoster.MIN_HEIGHT..PollSharePoster.MAX_HEIGHT)
            assertEquals("$name ${image.key} の地", 255, Color.alpha(drawn.getPixel(2, drawn.height - 2)))
            File(folder, "${name}_${image.key}.png").outputStream().use { drawn.compress(Bitmap.CompressFormat.PNG, 100, it) }
        }
    }

    @Test
    fun drawsEveryImageOfAnIdolPoll() {
        val set = set(
            people, "カバーして欲しいアイドル", PollCardTarget.IDOL,
            comments(
                "落ちサビの息づかいで泣きました。次のツアーでも聴きたいです" to "桜守歌織", "大人っぽい声で聴いてみたい" to "高垣楓",
                "この曲の振り付けが似合うのは咲ちゃんだと思うので、いつか一緒のステージで見られたらうれしいです" to "水嶋咲"
            )
        )
        assertEquals(listOf("all", "brand_tops", "brands", "comments"), set.images.take(4).map { it.key })
        draw("idol", set, people, subject("メタモルフォーゼ"))
        // 主役の無いお題・コメント 1 件・票の同じ 1 位。
        val tied = people.map { if (it.id == "安部菜々") it.copy(votes = 9) else it }.sortedByDescending { it.votes }
        draw(
            "nosubject",
            set(tied, "見た目がカッコいいと思うアイドル", PollCardTarget.IDOL, comments("いちばん好きな曲を歌ってほしい" to "桜守歌織", total = 1u)),
            tied, keys = setOf("all", "brand_tops", "comments")
        )
    }

    @Test
    fun drawsPairsSideBySide() {
        val pairs = listOf(
            Triple("桜守歌織", "馬場このみ", "ml"), Triple("高垣楓", "安部菜々", "cg"), Triple("水嶋咲", "秋月涼", "sidem"),
            Triple("花海咲季", "倉本千奈", "gakuen"), Triple("桑山千雪", "大崎甘奈", "sc"), Triple("天海春香", "如月千早", "765as"),
            Triple("エミリー スチュアート", "ロコ", "ml"), Triple("アナスタシア", "新田美波", "cg"), Triple("葛城リーリヤ", "紫雲清夏", "gakuen"),
            Triple("天道輝", "桜庭薫", "sidem")
        ).mapIndexed { index, (a, b, brand) ->
            Entry("$a × $b", 12 - index, brand, people[index].color, hasImage = index != 3, pair = listOf(a, b))
        }
        val set = set(
            pairs, "見てみたい2人", PollCardTarget.PAIR,
            comments("並んだ時の声の重なりを一度聴いてみたいです" to pairs[0].id, "衣装の話で盛り上がりそう" to pairs[1].id)
        )
        draw("pair", set, pairs, keys = setOf("all", "brand_tops", "brands", "comments", "ml"))
        draw("pair3", set(pairs.take(3), "見てみたい2人", PollCardTarget.PAIR), pairs, keys = setOf("all", "brand_tops"))
    }

    /** ユニットは全員の顔を並べる。2 人から 52 人まで混ざっても、決まった高さに収まる。 */
    @Test
    fun drawsEveryMemberOfAUnit() {
        val units = listOf(
            Triple("アンティーカ", 5, "sc"), Triple("放課後クライマックスガールズ", 5, "sc"), Triple("竜宮小町", 3, "765as"),
            Triple("765MillionStars", 52, "ml"), Triple("LiPPS", 5, "cg"), Triple("シーズ", 2, "sc"),
            Triple("THE IDOLM@STER BRILLIANT STARS", 18, "sc"), Triple("Starlight Melody", 13, "ml"), Triple("DRAMATIC STARS", 3, "sidem"),
            Triple("Re;IRIS", 3, "gakuen")
        )
        val entries = units.mapIndexed { index, (name, _, brand) -> Entry(name, 24 - index * 2, brand, people[index].color) }
        val faces = people.map { it.color to picture(it.color).asImageBitmap() }
        val items = units.associate { (name, count, _) ->
            name to PollResultShareItem(name, entries.first { it.id == name }.color, members = List(count) { i ->
                val (color, image) = faces[i % faces.size]
                // 写真のある人と無い人が混ざる。
                PollResultShareItem(people[i % people.size].id, color, image.takeIf { i % 4 != 3 })
            })
        }
        val comments = comments("全員の声が重なる所が好きです" to units[0].first, "この人数でそろうのがすごい" to units[3].first)
        draw("unit", set(entries, "ライブで見たいユニット", PollCardTarget.UNIT, comments), entries, items.getValue("アンティーカ"), items = items)
        draw("unit3", set(entries.take(3), "ライブで見たいユニット", PollCardTarget.UNIT), entries, items = items)
        // 同じブランドの 1 位が 2 組。
        val tied = entries.map { if (it.id == units[1].first) it.copy(votes = entries[0].votes) else it }
        draw("unit_tied", set(tied, "ライブで見たいユニット", PollCardTarget.UNIT), tied, items = items, keys = setOf("brand_tops"))
        draw("unit3_tied", set(tied.take(3), "ライブで見たいユニット", PollCardTarget.UNIT), tied, items = items, keys = setOf("brand_tops"))
    }

    /** ブランドをまたぐペアが両方のブランドに出ても、決まった高さに収まる (「なんか似てる2人」の上位と同じ並び)。 */
    @Test
    fun drawsCrossBrandPairs() {
        val pairs = listOf(
            listOf("氷渡香名江", "樋口円香", "gakuen|sc", "#00E0B8"), listOf("幽谷霧子", "浅倉透", "sc|sc", "#5AB9F5"),
            listOf("芹沢あさひ", "牙崎漣", "sc|sidem", "#F30100"), listOf("如月千早", "月村手毬", "765as|gakuen", "#2743D2"),
            listOf("木村夏樹", "ジュリア", "cg|ml", "#767676"), listOf("倉本千奈", "ピエール", "gakuen|sidem", "#F68B1F"),
            listOf("久川凪", "真壁瑞希", "cg|ml", "#F06292"), listOf("レトラ", "ジュリア", "876|ml", "#D5F02A"),
            listOf("梅木音葉", "都築圭", "cg|sidem", "#62C6B0"), listOf("灯里愛夏", "松田亜利沙", "876|ml", "#E85786")
        ).mapIndexed { index, (a, b, brand, color) -> Entry("$a × $b", 12 - index, brand, color, pair = listOf(a, b)) }
        val set = set(pairs, "なんか似てる2人", PollCardTarget.PAIR)
        assertEquals(listOf("all", "brand_tops", "brands", "765as", "876", "cg", "ml", "sidem", "sc", "gakuen"), set.images.map { it.key })
        draw("cross", set, pairs)
    }

    /** 長い名前・書体に無い字・少ない件数・全員同票でも、決まった高さに収まる。 */
    @Test
    fun fitsLongNamesAndExtremeCounts() {
        val songs = listOf(
            "ハッピーミルフィーユ", "お願い！シンデレラ", "仮装狂騒曲 (原口沙輔 Remix)", "Spread the Wings!!", "M@STERPIECE", "虹になれ", "初",
            "Brand New Theater!", "いつだって僕らは", "グッドサイン (馬場このみ Ver.)"
        ).mapIndexed { index, name -> Entry(name, 31 - index, color = people[index].color) }
        draw("song", set(songs, "ライブの最後に聴きたい曲", PollCardTarget.SONG), songs, keys = setOf("all"))

        val lives = listOf(
            "学園アイドルマスター LIVE TOUR -標- Kアリーナ横浜公演 FINAL",
            "THE IDOLM@STER CINDERELLA GIRLS 10th ANNIVERSARY M@GICAL WONDERLAND TOUR!!!", "ミリシタ 10th ANNIVERSARY LIVE DAY2",
            "아이돌마스터 밀리언 라이브! in 韓国 ★♥︎😀", "MOTTO ANISONG FESTIVAL 2018 世纪剧场"
        ).mapIndexed { index, name -> Entry(name, 1_200 - index, hasImage = false) }
        draw("live", set(lives, "今年いちばんのライブ", PollCardTarget.EVENT), lives, keys = setOf("all"))

        val long = comments(*Array(5) { "長いコメントです。".repeat(11) to "桜守歌織" })
        draw(
            "long", set(people, "とても長いお題の題名".repeat(8), PollCardTarget.IDOL, long), people,
            subject("THE IDOLM@STER CINDERELLA GIRLS 10th ANNIVERSARY M@GICAL WONDERLAND TOUR!!!"),
            keys = setOf("all", "brand_tops", "brands", "comments")
        )
        val same = people.map { it.copy(votes = 1) }
        draw("same", set(same, "カバーして欲しいアイドル", PollCardTarget.IDOL), same, subject("メタモルフォーゼ"), keys = setOf("all", "brands"))
        draw("one", set(people.take(1), "カバーして欲しいアイドル", PollCardTarget.IDOL), people, keys = setOf("all"))
    }
}
