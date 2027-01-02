import XCTest
@testable import ImasLiveDB

/// 共有の文面と URL はコア (imas-core `share_text.rs`) が作り、そちらのテストが規則を持つ。
/// ここで見るのは、Swift の包み (`DeeplinkBuilder` / `SharePayload`) がコアを通っていることと、
/// コアが作ったリンクを Swift の `DeeplinkRouter` が読み戻せること。
final class SocialShareTests: XCTestCase {

    // MARK: - 包みのスモークテスト

    /// URL・投票の共有・シェアシートの本文が、どれもコアの答えそのものであること。
    func testShareWrappersReturnWhatTheCoreBuilds() throws {
        let showId = "sh_the_idolm@ster_20th_anniversary_2026_1"
        XCTAssertEqual(DeeplinkBuilder.showURL(id: showId).absoluteString, shareShowUrl(id: showId))
        XCTAssertEqual(DeeplinkBuilder.eventURL(id: "ev_1").absoluteString, shareEventUrl(id: "ev_1"))
        XCTAssertEqual(DeeplinkBuilder.pollURL(id: "p_1").absoluteString, sharePollUrl(id: "p_1"))

        let payload = sharePollVotesPayload(pollId: "p_1", pollTitle: "推しの1曲", entityNames: ["黛冬優子"])
        XCTAssertEqual(payload.url, sharePollUrl(id: "p_1"))
        XCTAssertTrue(sharePayloadPlainText(payload: payload).hasPrefix(payload.message))
        XCTAssertNotNil(URL(string: sharePayloadXPostUrl(payload: payload)))
    }

    // MARK: - 共有先が X か (「Xに投稿済み」を自動で付ける)

    func testRecognizesXAsShareTarget() {
        XCTAssertTrue(XPost.isX(.postToTwitter))
        XCTAssertTrue(XPost.isX(.init("com.atebits.Tweetie2.ShareExtension")))
        XCTAssertFalse(XPost.isX(nil))
        XCTAssertFalse(XPost.isX(.saveToCameraRoll))
        XCTAssertFalse(XPost.isX(.copyToPasteboard))
        XCTAssertFalse(XPost.isX(.init("com.hammerandchisel.discord.Share")))
        XCTAssertFalse(XPost.isX(.init("com.atebits.Tweetie2Other.Share")))
    }

    // MARK: - リンクの読み戻し (DeeplinkRouter)

    func testParsePollCustomScheme() {
        let url = URL(string: "imaslivedb://polls/46987cdb-0bca")!
        XCTAssertEqual(DeeplinkRouter.parse(url), .poll(id: "46987cdb-0bca"))
    }

    /// お題の共有 URL (公開サイトのお題一覧の節) と、配布済みの旧い API ドメインの形を読み戻せること。
    func testParsePollShareURLs() {
        let id = "27384517-a77f-4d30-b654-84d08b79e105"
        XCTAssertEqual(DeeplinkRouter.parse(DeeplinkBuilder.pollURL(id: id)), .poll(id: id))
        let legacy = URL(string: "https://imas-live-api.tokata3011.workers.dev/app/polls/\(id)")!
        XCTAssertEqual(DeeplinkRouter.parse(legacy), .poll(id: id))
    }

    func testUnknownKindIsIgnored() {
        XCTAssertNil(DeeplinkRouter.parse(URL(string: "imaslivedb://unknown/1")!))
    }

    /// ID に `@` を含む公演のリンクは、コアが `%40` にして作る。受け側 (pathComponents が
    /// percent-decode する) で元の ID に戻ること。
    func testEncodedShareURLRoundTripsToOriginalId() {
        let id = "sh_the_idolm@ster_20th_anniversary_2026_1"
        guard case .show(let parsed)? = DeeplinkRouter.parse(DeeplinkBuilder.showURL(id: id)) else {
            return XCTFail("show として解析できること")
        }
        XCTAssertEqual(parsed, id)
        // 配布済みの旧い API ドメインの形も読める。
        let legacy = URL(string: "https://imas-live-api.tokata3011.workers.dev/app/shows/sh_the_idolm%40ster_20th_anniversary_2026_1")!
        XCTAssertEqual(DeeplinkRouter.parse(legacy), .show(id: id))
    }

    /// 公演・ライブの共有 URL は公開サイトのページ。
    func testShowAndEventShareURLsAreWebPages() {
        XCTAssertEqual(
            DeeplinkBuilder.showURL(id: "sh_shiny_the_first_refrac7ions_still_blue_1").absoluteString,
            "https://idollivedb.fugaapp.site/shows/sh_shiny_the_first_refrac7ions_still_blue_1/")
        XCTAssertEqual(DeeplinkRouter.parse(DeeplinkBuilder.eventURL(id: "ev_x")), .event(id: "ev_x"))
    }
}
