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
    }

    func testReadsPointsWithDailyFreeAndPicks() throws {
        let p = try decode(GachaPointsResponse.self, """
        {"balance":0,"today":0,"dailyCap":100,"dailyFree":{"count":10,"available":true},"cost":{"all":20,"brand":30},"rules":[],
         "picks":[{"id":"p1","brand":null,"kind":"song","itemId":"ml_thank_you","title":"Thank You!"}]}
        """)
        XCTAssertEqual(p.dailyFree?.count, 10)
        XCTAssertEqual(p.dailyFree?.available, true)
        XCTAssertEqual(p.picks?.map(\.id), ["p1"])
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
}
