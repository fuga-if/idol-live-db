import XCTest
@testable import ImasLiveDB

/// 公開サイトの詳細ページのリンク (Universal Links) をアプリの行き先に読む。
final class WebDetailLinkTests: XCTestCase {
    func testDetailPagesOpenInApp() throws {
        let event = try XCTUnwrap(URL(string: "https://idollivedb.fugaapp.site/events/ev_1/"))
        XCTAssertEqual(DeeplinkRouter.parse(event), .event(id: "ev_1"))
        let show = try XCTUnwrap(URL(string: "https://idollivedb.fugaapp.site/shows/sh_1/"))
        XCTAssertEqual(DeeplinkRouter.parse(show), .show(id: "sh_1"))
        // 出面の書き出しと同じく percent-encode された id は戻して読む。
        let song = try XCTUnwrap(URL(string: "https://idollivedb.fugaapp.site/songs/song_the_idolm%40ster/"))
        XCTAssertEqual(DeeplinkRouter.parse(song), .song(id: "song_the_idolm@ster"))
    }

    func testListsAndLyricRangesStayOnTheWeb() throws {
        for text in [
            "https://idollivedb.fugaapp.site/events/upcoming/",
            "https://idollivedb.fugaapp.site/songs/all/",
            "https://idollivedb.fugaapp.site/idols/ml_kasuga_mirai/",
            "https://idollivedb.fugaapp.site/songs/song_abc/#lyric-12.3-14.8",
        ] {
            let url = try XCTUnwrap(URL(string: text))
            XCTAssertNil(DeeplinkRouter.parse(url), text)
        }
    }

    func testWebPagesHaveABrowserFallback() throws {
        XCTAssertTrue(DeeplinkRouter.isWebPage(try XCTUnwrap(URL(string: "https://idollivedb.fugaapp.site/events/ev_1/"))))
        XCTAssertFalse(DeeplinkRouter.isWebPage(try XCTUnwrap(URL(string: "imaslivedb://events/ev_1"))))
        XCTAssertFalse(DeeplinkRouter.isWebPage(try XCTUnwrap(URL(string: "https://imas-live-api.tokata3011.workers.dev/app/events/ev_1"))))
    }
}
