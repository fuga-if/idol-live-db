import XCTest
@testable import ImasLiveDB

/// 称号ガチャの応答の読み取り。毎日の無料・選べる SSR・昇格を知らない前のサーバーの応答でも読めること。
final class GachaAPITests: XCTestCase {
    private func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
        try JSONDecoder().decode(type, from: Data(json.utf8))
    }

    func testReadsPointsWithoutDailyFreeAndPicks() throws {
        let p = try decode(GachaPointsResponse.self, """
        {"balance":326,"today":12,"dailyCap":100,"firstDrawFree":false,"cost":{"all":20,"brand":30},
         "rules":[{"kind":"open","points":5,"dailyCap":5},{"kind":"like","points":1,"dailyCap":null}]}
        """)
        XCTAssertEqual(p.balance, 326)
        XCTAssertNil(p.dailyFree)
        XCTAssertNil(p.picks)
        // 楽曲のガチャを知らないサーバー。
        XCTAssertNil(p.cost.song)
    }

    func testReadsPointsWithDailyFreeAndPicks() throws {
        let p = try decode(GachaPointsResponse.self, """
        {"balance":0,"today":0,"dailyCap":100,"dailyFree":{"count":10,"available":true},"cost":{"all":20,"brand":30,"song":30},"rules":[],
         "picks":[{"id":"p1","brand":null,"kind":"song","itemId":"ml_thank_you","title":"Thank You!"}]}
        """)
        XCTAssertEqual(p.dailyFree?.count, 10)
        XCTAssertEqual(p.dailyFree?.available, true)
        XCTAssertEqual(p.picks?.map(\.id), ["p1"])
        XCTAssertEqual(p.cost.song, 30)
    }

    /// 毎日 0pt の 10 連は ALL だけ。楽曲とブランドは、残っていても値段のまま。
    func testOnlyAllHasTheDailyFreeTen() {
        func prices(_ brand: String?) -> [UInt32] {
            gachaDrawButtons(cost: gachaDefaultCost(), brand: brand, dailyFree: true, balance: 0).map(\.price)
        }
        XCTAssertEqual(prices(nil), [20, 0])
        XCTAssertEqual(prices(gachaSongsId()), [30, 300])
        XCTAssertEqual(prices("ml"), [30, 300])
    }

    func testReadsDrawWithoutPromotedFromAndPickId() throws {
        let r = try decode(GachaDrawResponse.self, """
        {"draw":{"id":"d","cost":20,"balance":306},"effect":{"cue":"white","closeups":["white","white","gold"],"puchun":false,"urBrand":null},
         "items":[{"kind":"song","id":"ml_thank_you","title":"Thank You!","brand":"ミリオン","brandId":"ml","color":null,"rarity":"SR",
                   "from":null,"isNew":false,"count":2,"previewSongId":"ml_thank_you"}]}
        """)
        XCTAssertNil(r.items[0].promotedFrom)
        XCTAssertNil(r.items[0].pickId)
    }

    /// 「1回引く」と「10連引く」は 1 : 1.4 で並ぶ (前は 1 回のほうの幅が 0 だった)。
    func testDrawButtonsShareTheWidth() {
        let two = ImasGachaDrawRow.widths(count: 2, total: 346, spacing: 10)
        XCTAssertEqual(two[0], 140, accuracy: 0.01)
        XCTAssertEqual(two[1], 196, accuracy: 0.01)
        XCTAssertEqual(ImasGachaDrawRow.widths(count: 1, total: 160, spacing: 10)[0], 160, accuracy: 0.01)
        XCTAssertTrue(ImasGachaDrawRow.widths(count: 0, total: 160, spacing: 10).isEmpty)
    }

    func testReadsTitlesWithAndWithoutFirstDrawnAt() throws {
        let r = try decode(GachaTitlesResponse.self, """
        {"titles":[{"kind":"song","id":"ml_thank_you","rarity":"SR","title":"Thank You!","brandId":"ml","color":null,"count":2,
                    "firstDrawnAt":"2026-12-27T15:00:00.000Z"},
                   {"kind":"idol","id":"ml_mogami","rarity":"N","title":"最上静香","brandId":"ml","color":"#6495CF","count":1}],
         "worn":null}
        """)
        XCTAssertEqual(r.titles[0].coreInput.firstDrawnAt, "2026-12-27T15:00:00.000Z")
        XCTAssertNil(r.titles[1].coreInput.firstDrawnAt)
        XCTAssertEqual(r.titles[1].coreInput.brandId, "ml")
    }

    /// 「1回引く」と「10連引く」は 1 : 1.4 で並ぶ (前は 1 回のほうの幅が 0 だった)。
    func testDrawButtonsShareTheWidth() {
        let two = ImasGachaDrawRow.widths(count: 2, total: 346, spacing: 10)
        XCTAssertEqual(two[0], 140, accuracy: 0.01)
        XCTAssertEqual(two[1], 196, accuracy: 0.01)
        XCTAssertEqual(ImasGachaDrawRow.widths(count: 1, total: 160, spacing: 10)[0], 160, accuracy: 0.01)
        XCTAssertTrue(ImasGachaDrawRow.widths(count: 0, total: 160, spacing: 10).isEmpty)
    }
}
