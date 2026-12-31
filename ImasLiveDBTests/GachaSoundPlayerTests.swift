import XCTest
@testable import ImasLiveDB

/// 称号ガチャの音。場面を変えたら前の音が残らないこと (スキップしても音が残っていた不具合の回帰)。
@MainActor
final class GachaSoundPlayerTests: XCTestCase {
    private let player = GachaSoundPlayer.shared

    override func tearDown() async throws { player.stopAll() }

    func testEverySoundIsBundled() {
        for name in gachaSoundNames() {
            XCTAssertNotNil(Bundle.main.url(forResource: name, withExtension: "m4a"), name)
        }
    }

    func testFadeOutLeavesOnlyTheExceptions() async throws {
        player.play("gacha_venue_puchun")
        player.play("gacha_crowd_loop", loops: true)
        try XCTSkipIf(player.playing.isEmpty, "音の出口が無い環境")
        player.fadeOut(0.05, except: ["gacha_crowd_loop"])
        XCTAssertEqual(player.playing, ["gacha_crowd_loop"])
        // 下げている間に同じ音を鳴らし直しても、鳴らし直したほうは止まらない。
        player.play("gacha_venue_puchun")
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(player.playing, ["gacha_crowd_loop", "gacha_venue_puchun"])
        player.fadeOut(0.05)
        XCTAssertTrue(player.playing.isEmpty)
    }

    func testMissingFileStaysSilent() {
        player.play("gacha_no_such_sound")
        XCTAssertTrue(player.playing.isEmpty)
    }
}

/// 続けて引いたとき、演出の画面は開いたまま、中身だけが新しい回のものに替わること
/// (前の回のリザルトとジャケットが残った不具合の回帰)。
@MainActor
final class GachaShowRequestTests: XCTestCase {
    func testDrawingAgainKeepsTheScreenAndRenewsTheContent() {
        let first = GachaShowRequest(response: GachaDemo.response("ten"))
        let again = GachaShowRequest(response: GachaDemo.response("ten"), id: first.id)
        XCTAssertEqual(first.id, again.id)
        XCTAssertNotEqual(first.draw, again.draw)
    }
}
