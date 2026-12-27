import Foundation
import Observation

/// 称号ガチャの状態 (ポイント・称号・付けている称号)。ガチャ画面と P名刺で共有する。
@MainActor
@Observable
final class GachaStore {
    static let shared = GachaStore()

    private(set) var points: GachaPointsResponse?
    private(set) var titles: [GachaOwnedTitle] = []
    private(set) var worn: GachaOwnedTitle?
    private(set) var titlesLoaded = false
    var errorMessage: String?

    private init() {}

    var cost: GachaCost {
        points.map { GachaCost(all: UInt32(clamping: $0.cost.all), brand: UInt32(clamping: $0.cost.brand)) }
            ?? gachaDefaultCost()
    }

    var dailyCap: Int { points?.dailyCap ?? 100 }

    func drawButtons(brandSelected: Bool) -> [GachaDrawButton] {
        #if DEBUG
        if GachaDemo.mode != nil { return gachaDrawButtons(cost: cost, brandSelected: brandSelected, firstDrawFree: false, balance: 9999) }
        #endif
        return gachaDrawButtons(cost: cost, brandSelected: brandSelected,
                         firstDrawFree: points?.firstDrawFree ?? false,
                         balance: UInt32(clamping: points?.balance ?? 0))
    }

    var pointsSheet: GachaPointsSheet {
        gachaPointsSheet(rules: (points?.rules ?? []).map { GachaPointRuleInput(kind: $0.kind, points: UInt32(clamping: $0.points)) },
                         dailyCap: UInt32(clamping: points?.dailyCap ?? 0))
    }

    var titleGroups: [GachaTitleGroup] {
        gachaTitleGroups(titles: titles.map(\.coreInput),
                         worn: worn.map { GachaWornInput(kind: $0.kind, id: $0.id, rarity: $0.rarity) })
    }

    func refresh() async {
        guard AuthService.shared.isSignedIn else { return }
        async let p = try? GachaAPI.points()
        async let t = try? GachaAPI.titles()
        if let p = await p { points = p }
        if let t = await t {
            titles = t.titles
            worn = t.worn
            titlesLoaded = true
        }
    }

    /// 引く。足りなければ nil を返して `errorMessage` に一言。
    func draw(count: Int, brand: String?) async -> GachaDrawResponse? {
        #if DEBUG
        if let r = GachaDemo.draw() { return r }
        #endif
        do {
            let r = try await GachaAPI.draw(count: count, brand: brand)
            if let p = points {
                points = GachaPointsResponse(balance: r.draw.balance, today: p.today, dailyCap: p.dailyCap,
                                             firstDrawFree: false, cost: p.cost, rules: p.rules)
            }
            merge(r.items)
            return r
        } catch GachaAPIError.notEnoughPoints(let balance, let cost) {
            errorMessage = gachaNotEnoughText(balance: UInt32(clamping: balance), price: UInt32(clamping: cost))
            await refresh()
            return nil
        } catch {
            errorMessage = String(localized: L10n.Gacha.errorDraw)
            return nil
        }
    }

    /// 名刺に付ける (nil で外す)。
    func wear(_ title: GachaOwnedTitle?) async {
        do {
            worn = try await GachaAPI.wear(title)
        } catch {
            errorMessage = String(localized: L10n.Gacha.errorWear)
        }
    }

    func isWorn(_ t: GachaOwnedTitle) -> Bool {
        worn.map { $0.kind == t.kind && $0.id == t.id && $0.rarity == t.rarity } ?? false
    }

    /// 引いた分を手元の称号に足す (一覧を開き直さなくても数が合うように)。
    private func merge(_ items: [GachaDrawnItem]) {
        for item in items {
            if let i = titles.firstIndex(where: { $0.kind == item.kind && $0.id == item.id && $0.rarity == item.rarity }) {
                let o = titles[i]
                titles[i] = GachaOwnedTitle(kind: o.kind, id: o.id, rarity: o.rarity, title: o.title,
                                            brandId: o.brandId, color: o.color, count: item.count)
            } else {
                titles.insert(item.ownedTitle, at: 0)
            }
        }
    }

    func signedOut() {
        points = nil
        titles = []
        worn = nil
        titlesLoaded = false
    }
}
