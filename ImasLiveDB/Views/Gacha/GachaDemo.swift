#if DEBUG
import Foundation

/// シミュレータでの見た目確認 (サーバーに繋がずに演出を流す)。DEBUG だけ。
/// 本物と同じ `GachaView` から開くので、「もう10回」の続けて引く流れも同じ道を通る。
///
///     SIMCTL_CHILD_GACHA_DEMO=ten       … 10 回・昇格あり・いちばん上が SSR (マスタに居るもの)
///     ten_gold (10 回・金で終わる)、ten_ur (10 回・UR でプチュン)、ur (UR の単発)、ssr_idol (アイドルの色に染まる)、song / unit / event / noart (白の単発)
///     SIMCTL_CHILD_GACHA_DEMO_STEP=auto|result … タップを待たずに開演 / リザルトから
enum GachaDemo {
    static var mode: String? { ProcessInfo.processInfo.environment["GACHA_DEMO"] }
    static var fill: String? { ProcessInfo.processInfo.environment["GACHA_FILL"] }
    static var step: String? { ProcessInfo.processInfo.environment["GACHA_DEMO_STEP"] }

    @MainActor private static var draws = 0

    /// 見本の抽選 1 回分。続けて引くと札の並びをずらす (同じ番号の札が、毎回ちがう種類になる)。
    @MainActor static func draw() -> GachaDrawResponse? {
        guard let mode else { return nil }
        defer { draws += 1 }
        return response(mode).rotated(by: draws * 4)
    }

    static func response(_ mode: String) -> GachaDrawResponse {
        func item(_ kind: String, _ id: String, _ title: String, _ brand: String, _ brandId: String, _ color: String,
                  _ rarity: String, from: String? = nil, isNew: Bool = true, count: Int = 1, preview: String? = nil, promoted: String? = nil) -> GachaDrawnItem {
            GachaDrawnItem(kind: kind, id: id, title: title, brand: brand, brandId: brandId, color: color, rarity: rarity,
                           from: from ?? promoted, isNew: isNew, count: count, previewSongId: preview, promotedFrom: promoted)
        }
        let shizuka = item("idol", "ml_最上静香", "最上静香", "ミリオン", "ml", "#6495CF", "SSR", from: "SR", preview: "ml_precious_grain")
        let contrast = item("song", "gakuen_コントラスト", "コントラスト", "学マス", "gakuen", "#f39800", "SR", isNew: false, count: 2, promoted: "R")
        func one(_ i: GachaDrawnItem, _ closeups: [String], puchun: Bool = false) -> GachaDrawResponse {
            GachaDrawResponse(draw: .init(id: "demo", cost: 30, balance: 296),
                              effect: .init(cue: closeups[0], closeups: closeups, puchun: puchun, urBrand: nil), items: [i])
        }
        switch mode {
        case "ssr_idol": return one(shizuka, ["gold", "gold", "rainbow"], puchun: true)
        case "ur": return one(item("song", "ml_thank_you", "Thank You!", "ミリオン", "ml", "#ffc30b", "UR"), ["gold", "gold", "rainbow"], puchun: true)
        case "song": return one(contrast, ["white", "white", "gold"])
        case "unit": return one(item("unit", "unit_ストレイライト", "ストレイライト", "シャイニーカラーズ", "sc", "#8dbbff", "R"), ["white", "white", "white"])
        case "event": return one(item("event", "ev_the_idolmster_msters_of_idol_world2015_day1main_world_765pro", "THE IDOLM@STER M@STERS OF IDOL WORLD!!2015", "765AS", "765as", "#f34f6d", "R"), ["white", "white", "white"])
        case "noart": return one(item("song", "demo", "SHINING STAR★彡", "765AS", "765as", "#f34f6d", "R"), ["white", "white", "white"])
        default: break
        }
        let rest = [
            item("song", "sc_ハナマルバッジ", "ハナマルバッジ", "シャイニーカラーズ", "sc", "#8dbbff", "N"),
            item("song", "cg_nebula_sky", "Nebula Sky", "シンデレラ", "cg", "#2681c8", "R", isNew: false, count: 2),
            item("unit", "unit_ストレイライト", "ストレイライト", "シャイニーカラーズ", "sc", "#8dbbff", "R"),
            item("song", "cg_リトルリドル", "リトルリドル", "シンデレラ", "cg", "#2681c8", "N"),
            item("event", "ev_the_idolmster_msters_of_idol_world2015_day1main_world_765pro", "THE IDOLM@STER M@STERS OF IDOL WORLD!!2015", "765AS", "765as", "#f34f6d", "SR", from: "R"),
            item("idol", "sidem_天道輝", "天道輝", "SideM", "sidem", "#E31C1A", "R"),
            item("song", "sidem_radiance_of_heart", "Radiance of Heart", "SideM", "sidem", "#0fbe94", "N"),
        ]
        let gold = mode == "ten_gold"
        let last = mode == "ten_ur" ? item("song", "ml_thank_you", "Thank You!", "ミリオン", "ml", "#ffc30b", "UR") : contrast
        let ten = rest + [gold ? contrast : shizuka, item("song", "sc_naraku", "Naraku", "シャイニーカラーズ", "sc", "#8dbbff", "N"), last]
        return GachaDrawResponse(draw: .init(id: "demo", cost: 200, balance: 126),
                                 effect: .init(cue: gold ? "white" : "gold", closeups: gold ? ["white", "white", "gold"] : ["white", "gold", "rainbow"],
                                               puchun: !gold, urBrand: nil),
                                 items: ten)
    }
}

extension GachaDrawResponse {
    /// 札の並びを `n` 枚ずらした結果。
    func rotated(by n: Int) -> GachaDrawResponse {
        guard items.count > 1 else { return self }
        let k = n % items.count
        return GachaDrawResponse(draw: draw, effect: effect, items: Array(items[k...] + items[..<k]))
    }
}
#endif
