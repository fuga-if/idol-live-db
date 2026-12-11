import XCTest
@testable import ImasLiveDB

/// ウィジェットのタップ先の URL が、アプリの deeplink としてそのまま読めること。
/// 前は「今日の1曲」「チケット締切」がアプリを開くだけで、曲・ライブに飛ばなかった。
final class WidgetDeeplinkTests: XCTestCase {

    func testSongLinkOpensSongDetail() throws {
        let url = try XCTUnwrap(widgetDeeplink("songs", "cg_お願い！シンデレラ"))
        XCTAssertEqual(DeeplinkRouter.parse(url), .song(id: "cg_お願い！シンデレラ"))
    }

    func testEventLinkKeepsIdWithSymbols() throws {
        let id = "ev_the_idolm@ster_×_ふたご"
        let url = try XCTUnwrap(widgetDeeplink("events", id))
        XCTAssertEqual(DeeplinkRouter.parse(url), .event(id: id))
    }

    func testMissingIdGivesNoLink() {
        XCTAssertNil(widgetDeeplink("events", nil))
        XCTAssertNil(widgetDeeplink("songs", ""))
    }
}
