import Foundation
import Observation

/// ガチャの画面と入口に並べる絵 (ジャケット・アイコン・初日の日付)。名簿は 1 回だけ読んで使い回す。
@MainActor
@Observable
final class GachaArtStore {
    static let shared = GachaArtStore()

    private var idols: [String: Idol] = [:]
    private var units: [String: Unit] = [:]
    /// 入口 (Pデスク・帯) に並べる絵。日ごとに変わる。
    private(set) var entry: [GachaEntry] = []
    private var entrySeed: UInt32?

    private init() {}

    /// 日付から作る、絵を選ぶ種 (`20261227`)。
    static var seed: UInt32 { UInt32(GachaStore.today().filter(\.isNumber)) ?? 0 }

    func load() async {
        guard idols.isEmpty else { return }
        let app = AppContainer.shared
        let all = (try? await app.idolReading.idols(brandId: nil)) ?? []
        idols = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let list = (try? await app.unitReading.allUnits()) ?? []
        units = Dictionary(list.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    }

    func loadEntry() async {
        let seed = Self.seed
        guard entrySeed != seed || entry.isEmpty else { return }
        await load()
        guard let all = try? await AppContainer.shared.gachaReading.tickets(titles: [], seed: seed).first else { return }
        entry = all.art
        entrySeed = seed
    }

    /// 開いたときの帯の絵 (アイドルとジャケットを 1 つずつ)。
    var bandArt: [ImasGachaArt] {
        [entry.first { $0.kind == .idol }, entry.first { $0.kind == .song }].compactMap { $0.map(art) }
    }

    func art(_ e: GachaEntry) -> ImasGachaArt {
        switch e.kind {
        case .song: .song(title: e.title, brand: BrandColors.hex(for: e.brandId), url: e.artworkUrl.flatMap(URL.init(string:)))
        case .idol: .idol(idols[e.id], label: String(e.title.prefix(2)), color: e.color)
        case .unit: .unit(units[e.id])
        case .event: .event(e.date.map { ImasGachaDate($0) })
        }
    }
}
