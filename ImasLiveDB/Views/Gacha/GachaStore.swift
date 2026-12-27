import Foundation
import Observation

/// 称号ガチャの状態 (ポイント・称号・付けている称号・選べる SSR)。ガチャ画面・入口・P名刺で共有する。
@MainActor
@Observable
final class GachaStore {
    static let shared = GachaStore()

    private(set) var points: GachaPointsResponse?
    private(set) var titles: [GachaOwnedTitle] = []
    private(set) var worn: GachaOwnedTitle?
    private(set) var titlesLoaded = false
    /// まだ選んでいない SSR (古い順)。
    private(set) var picks: [GachaPick] = []
    /// ポイントを読んだ日 (日本時間)。日付が変わったら無料の 10 連が戻るので読み直す。
    private var pointsDay: String?
    /// 開いたときの帯を閉じた日。
    private(set) var bandClosedDay = UserDefaults.standard.string(forKey: GachaStore.bandKey)
    var errorMessage: String?

    private static let bandKey = "gacha_band_closed_day"

    private init() {}

    /// 日本時間の今日 (`2026-12-27`)。
    static func today(_ now: Date = Date()) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Tokyo") ?? .current
        let c = calendar.dateComponents([.year, .month, .day], from: now)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// ALL の 10 連の無料が、今日まだ残っているか。
    var dailyFree: Bool { points?.dailyFree?.available ?? false }

    /// アプリを開いたときに、下に出す帯を見せるか。
    var showsBand: Bool {
        gachaShowsEntryBand(dailyFree: dailyFree, today: Self.today(), closedDay: bandClosedDay)
    }

    func closeBand() {
        bandClosedDay = Self.today()
        UserDefaults.standard.set(bandClosedDay, forKey: Self.bandKey)
    }

    /// 入口 (Pデスク・横メニュー・帯) に出す分だけ読む。今日もう読んでいれば何もしない。
    func refreshEntry() async {
        #if DEBUG
        if GachaDemo.fill != nil { await demoFill(); return }
        #endif
        guard AuthService.shared.isSignedIn, pointsDay != Self.today() else { return }
        await loadPoints()
    }

    private func loadPoints() async {
        let day = Self.today()
        guard let p = try? await GachaAPI.points() else { return }
        points = p
        picks = p.picks ?? []
        pointsDay = day
    }

    var titleInputs: [GachaTitleInput] { titles.map(\.coreInput) }

    var cost: GachaCost {
        points.map { GachaCost(all: UInt32(clamping: $0.cost.all), brand: UInt32(clamping: $0.cost.brand)) }
            ?? gachaDefaultCost()
    }

    var dailyCap: Int { points?.dailyCap ?? 100 }

    func drawButtons(brandSelected: Bool) -> [GachaDrawButton] {
        #if DEBUG
        if GachaDemo.mode != nil { return gachaDrawButtons(cost: cost, brandSelected: brandSelected, dailyFree: false, balance: 9999) }
        #endif
        return gachaDrawButtons(cost: cost, brandSelected: brandSelected,
                         dailyFree: dailyFree,
                         balance: UInt32(clamping: points?.balance ?? 0))
    }

    var pointsSheet: GachaPointsSheet {
        gachaPointsSheet(rules: (points?.rules ?? []).map { GachaPointRuleInput(kind: $0.kind, points: UInt32(clamping: $0.points)) },
                         dailyCap: UInt32(clamping: points?.dailyCap ?? 0))
    }

    func refresh() async {
        #if DEBUG
        if GachaDemo.fill != nil { await demoFill(); return }
        #endif
        guard AuthService.shared.isSignedIn else { return }
        async let p: Void = loadPoints()
        async let t = try? GachaAPI.titles()
        await p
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
            points?.balance = r.draw.balance
            if brand == nil, count == points?.dailyFree?.count { points?.dailyFree?.available = false }
            merge(r.items)
            picks += r.items.compactMap { i in
                i.pickId.map { GachaPick(id: $0, brand: brand, kind: i.kind, itemId: i.id, title: i.title) }
            }
            return r
        } catch GachaAPIError.notEnoughPoints(let balance, let cost) {
            errorMessage = gachaNotEnoughText(balance: UInt32(clamping: balance), price: UInt32(clamping: cost))
            await refresh()
            return nil
        } catch GachaAPIError.allUR {
            errorMessage = String(localized: L10n.Gacha.errorAllUr)
            await refresh()
            return nil
        } catch {
            errorMessage = String(localized: L10n.Gacha.errorDraw)
            return nil
        }
    }

    /// 好きな SSR をもらう。もらえたら true。
    func pick(_ pick: GachaPick, entry: GachaEntry) async -> Bool {
        do {
            let r = try await GachaAPI.pick(pick, kind: gachaKindId(kind: entry.kind), id: entry.id)
            picks = r.picks
            merge([r.item])
            return true
        } catch {
            errorMessage = String(localized: L10n.Gacha.errorPick)
            await refresh()
            return false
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

    /// 持っている称号 (無ければ nil)。
    func owned(kind: GachaItemKind, id: String) -> GachaOwnedTitle? {
        let k = gachaKindId(kind: kind)
        return titles.first { $0.kind == k && $0.id == id }
    }

    func isWorn(kind: GachaItemKind, id: String) -> Bool {
        worn.map { $0.kind == gachaKindId(kind: kind) && $0.id == id } ?? false
    }

    func isWorn(_ t: GachaOwnedTitle) -> Bool {
        worn.map { $0.kind == t.kind && $0.id == t.id && $0.rarity == t.rarity } ?? false
    }

    /// 引いた分を手元の称号に足す (一覧を開き直さなくても数が合うように)。
    private func merge(_ items: [GachaDrawnItem]) {
        let now = Date().ISO8601Format()
        for item in items {
            // 同じものは 1 つだけ持つ。上がったら、前のレア度の分と入れ替える。はじめて出た日は変えない。
            let first = titles.first { $0.kind == item.kind && $0.id == item.id }?.firstDrawnAt
            titles.removeAll { $0.kind == item.kind && $0.id == item.id }
            var owned = item.ownedTitle
            owned.firstDrawnAt = first ?? now
            titles.insert(owned, at: 0)
            // 付けている称号は、上がったレア度に付いてくる。
            if let w = worn, w.kind == item.kind, w.id == item.id { worn = item.ownedTitle }
        }
    }

    #if DEBUG
    private func demoFill() async {
        guard points == nil else { return }
        let gacha = AppContainer.shared.gachaReading
        var owned: [GachaOwnedTitle] = []
        var seen: Set<String> = []
        let rarities = ["N", "R", "N", "SR", "R", "N", "SSR", "R", "N", "UR"]
        for brand in ["961", nil] as [String?] {
            for kind in [GachaItemKind.song, .idol, .unit, .event] {
                let all = (try? await gacha.contents(brand: brand, kind: kind, filter: .all, titles: [])) ?? []
                for (i, e) in all.enumerated() where brand != nil || i % 4 == 1 {
                    guard seen.insert("\(gachaKindId(kind: kind)):\(e.id)").inserted else { continue }
                    owned.append(GachaOwnedTitle(kind: gachaKindId(kind: kind), id: e.id, rarity: rarities[owned.count % 10], title: e.title,
                                                 brandId: e.brandId, color: e.color, count: 1 + owned.count % 3,
                                                 firstDrawnAt: Date(timeIntervalSinceNow: Double(-7200 * owned.count)).ISO8601Format()))
                }
            }
        }
        titles = owned
        titlesLoaded = true
        picks = [GachaPick(id: "p1", brand: "ml", kind: "song", itemId: "ml_thank_you", title: "Thank You!")]
        pointsDay = Self.today()
        points = GachaPointsResponse(balance: 340, today: 20, dailyCap: 100, cost: .init(all: 20, brand: 30), rules: [],
                                     dailyFree: .init(count: 10, available: GachaDemo.fill != "used"), picks: picks)
    }
    #endif

    func signedOut() {
        points = nil
        titles = []
        worn = nil
        titlesLoaded = false
        picks = []
        pointsDay = nil
    }
}
