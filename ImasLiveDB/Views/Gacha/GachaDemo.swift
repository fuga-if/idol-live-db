#if DEBUG
import Foundation

/// シミュレータでの見た目確認 (サーバーに繋がずに演出を流す)。DEBUG だけ。
///
///     SIMCTL_CHILD_GACHA_DEMO=ur_ml   … UR (ミリオンの小ネタ) の単発
///     ur_cg / ur_gakuen / ur_765as / ur_sc / ur_sidem、ssr_idol (アイドルのシルエット)、ten (10 回・昇格あり)
///     SIMCTL_CHILD_GACHA_DEMO_STEP=result|pillars … 演出を飛ばしてそこから
enum GachaDemo {
    static var mode: String? { ProcessInfo.processInfo.environment["GACHA_DEMO"] }
    static var step: String? { ProcessInfo.processInfo.environment["GACHA_DEMO_STEP"] }

    static func response(_ mode: String) -> GachaDrawResponse {
        func item(_ kind: String, _ id: String, _ title: String, _ brand: String, _ brandId: String, _ color: String,
                  _ rarity: String, from: String? = nil, isNew: Bool = true, count: Int = 1, preview: String? = nil) -> GachaDrawnItem {
            GachaDrawnItem(kind: kind, id: id, title: title, brand: brand, brandId: brandId, color: color, rarity: rarity,
                           from: from, isNew: isNew, count: count, previewSongId: preview)
        }
        let shizuka = item("idol", "ml_shizuka", "最上静香", "ミリオン", "ml", "#6495CF", "SSR", from: "SR")
        if mode == "ten" {
            let items = [
                shizuka,
                item("song", "x1", "ハナマルバッジ", "シャイニーカラーズ", "sc", "#8dbbff", "N"),
                item("song", "x2", "Nebula Sky", "シンデレラ", "cg", "#2681c8", "R", isNew: false, count: 2),
                item("unit", "x3", "ストレイライト", "シャイニーカラーズ", "sc", "#8dbbff", "R"),
                item("song", "x4", "リトルリドル", "シンデレラ", "cg", "#2681c8", "N"),
                item("event", "x5", "M@STERS OF IDOL WORLD!!2015", "765AS", "765as", "#f34f6d", "SR", from: "R"),
                item("idol", "sidem_hikaru", "天道輝", "SideM", "sidem", "#E31C1A", "R"),
                item("song", "x6", "Radiance of Heart", "SideM", "sidem", "#0fbe94", "N"),
                item("song", "x7", "Naraku", "シャイニーカラーズ", "sc", "#8dbbff", "N"),
                item("song", "x8", "コントラスト", "学マス", "gakuen", "#f39800", "SR", isNew: false, count: 2),
            ]
            return GachaDrawResponse(draw: .init(id: "demo", cost: 200, balance: 126),
                                     effect: .init(cue: "white", closeups: ["white", "gold", "rainbow"], puchun: false, urBrand: nil),
                                     items: items)
        }
        if mode == "ssr_idol" {
            return GachaDrawResponse(draw: .init(id: "demo", cost: 30, balance: 296),
                                     effect: .init(cue: "gold", closeups: ["gold", "gold", "rainbow"], puchun: true, urBrand: nil),
                                     items: [shizuka])
        }
        let brand = mode.replacingOccurrences(of: "ur_", with: "")
        let ur = item("song", "ur", "Thank You!", "ミリオン", brand, "#ffc30b", "UR")
        return GachaDrawResponse(draw: .init(id: "demo", cost: 20, balance: 306),
                                 effect: .init(cue: "gold", closeups: ["gold", "gold", "rainbow"], puchun: true,
                                               urBrand: brand == "sidem" ? nil : brand),
                                 items: [ur])
    }
}
#endif
