package com.fugaif.imaslivedb.ui.games

import com.fugaif.imaslivedb.data.gacha.GachaDrawResult
import com.fugaif.imaslivedb.data.gacha.GachaDrawnItem
import com.fugaif.imaslivedb.data.gacha.GachaEffect

/**
 * 見た目の確認 (サーバーに繋がずに演出を流す。デバッグ版だけ)。iOS `GachaDemo` の移植。
 * `am start … --es gacha_demo ten` で起動し、称号ガチャの画面を開くと始まる。
 *
 * ten (10 回・昇格あり・いちばん上が SSR)、ten_gold (10 回・金で終わる)、ten_ur (10 回・UR でプチュン)、ur、ssr_idol、song、unit、event、noart (白の単発)
 */
object GachaDemo {
    var mode: String? = null
    private var draws = 0

    /** 見本の抽選 1 回分。続けて引くと札の並びをずらす (同じ番号の札が、毎回ちがう種類になる)。 */
    fun draw(): GachaDrawResult? = result()?.let { r ->
        val k = draws++ * 4 % r.items.size
        r.copy(items = r.items.drop(k) + r.items.take(k))
    }

    fun result(): GachaDrawResult? {
        fun item(
            kind: String, id: String, title: String, brand: String, brandId: String, color: String, rarity: String,
            from: String? = null, isNew: Boolean = true, count: Int = 1, preview: String? = null
        ) = GachaDrawnItem(kind, id, title, brand, brandId, color, rarity, from, isNew, count, preview)

        fun one(i: GachaDrawnItem, vararg closeups: String, puchun: Boolean = false) =
            GachaDrawResult(30, 296, GachaEffect(closeups[0], closeups.toList(), puchun, null), listOf(i))

        val shizuka = item("idol", "ml_最上静香", "最上静香", "ミリオン", "ml", "#6495CF", "SSR", from = "SR", preview = "ml_precious_grain")
        val contrast = item("song", "gakuen_コントラスト", "コントラスト", "学マス", "gakuen", "#f39800", "SR", isNew = false, count = 2)
        val event = "ev_the_idolmster_msters_of_idol_world2015_day1main_world_765pro"
        val eventTitle = "THE IDOLM@STER M@STERS OF IDOL WORLD!!2015"
        return when (val m = mode) {
            null -> null
            "ssr_idol" -> one(shizuka, "gold", "gold", "rainbow", puchun = true)
            "ur" -> one(item("song", "ml_thank_you", "Thank You!", "ミリオン", "ml", "#ffc30b", "UR"), "gold", "gold", "rainbow", puchun = true)
            "song" -> one(contrast, "white", "white", "gold")
            "unit" -> one(item("unit", "unit_ストレイライト", "ストレイライト", "シャイニーカラーズ", "sc", "#8dbbff", "R"), "white", "white", "white")
            "event" -> one(item("event", event, eventTitle, "765AS", "765as", "#f34f6d", "R"), "white", "white", "white")
            "noart" -> one(item("song", "demo", "SHINING STAR★彡", "765AS", "765as", "#f34f6d", "R"), "white", "white", "white")
            else -> {
                val gold = m == "ten_gold"
                val items = listOf(
                    item("song", "sc_ハナマルバッジ", "ハナマルバッジ", "シャイニーカラーズ", "sc", "#8dbbff", "N"),
                    item("song", "cg_nebula_sky", "Nebula Sky", "シンデレラ", "cg", "#2681c8", "R", isNew = false, count = 2),
                    item("unit", "unit_ストレイライト", "ストレイライト", "シャイニーカラーズ", "sc", "#8dbbff", "R"),
                    item("song", "cg_リトルリドル", "リトルリドル", "シンデレラ", "cg", "#2681c8", "N"),
                    item("event", event, eventTitle, "765AS", "765as", "#f34f6d", "SR", from = "R"),
                    item("idol", "sidem_天道輝", "天道輝", "SideM", "sidem", "#E31C1A", "R"),
                    item("song", "sidem_radiance_of_heart", "Radiance of Heart", "SideM", "sidem", "#0fbe94", "N"),
                    if (gold) contrast else shizuka,
                    item("song", "sc_naraku", "Naraku", "シャイニーカラーズ", "sc", "#8dbbff", "N"),
                    if (m == "ten_ur") item("song", "ml_thank_you", "Thank You!", "ミリオン", "ml", "#ffc30b", "UR") else contrast
                )
                val closeups = if (gold) listOf("white", "white", "gold") else listOf("white", "gold", "rainbow")
                GachaDrawResult(200, 126, GachaEffect(if (gold) "white" else "gold", closeups, !gold, null), items)
            }
        }
    }
}
