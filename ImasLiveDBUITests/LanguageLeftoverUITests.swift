import XCTest

/// 曲・歌詞・再生の画面を撮るだけの確認用 (develop へ入れない)。
@MainActor
final class LanguageLeftoverUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws { continueAfterFailure = true }

    private func launch(_ lang: String, _ env: [String: String], _ args: [String] = []) {
        app = XCUIApplication()
        let region = ["ja": "ja_JP", "en": "en_US", "ko": "ko_KR"][lang]!
        app.launchArguments = ["-AppleLanguages", "(\(lang))", "-AppleLocale", region] + args
        app.launchEnvironment = ["SCREENSHOT_MODE": "1", "FAKE_FEEDBACK": "1", "FAKE_LYRICS": "1"].merging(env) { _, new in new }
        app.launch()
        Thread.sleep(forTimeInterval: 14)
    }

    private func shot(_ name: String) {
        Thread.sleep(forTimeInterval: 1)
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func tap(_ labels: [String]) -> Bool {
        let b = app.buttons.matching(NSPredicate(format: "label IN %@", labels)).firstMatch
        guard b.waitForExistence(timeout: 6), b.isHittable else { XCTFail("\(labels[0]) が無い"); return false }
        b.tap()
        Thread.sleep(forTimeInterval: 2)
        return true
    }

    private func sweep(_ name: String, _ swipes: Int) {
        shot("\(name) 0")
        for i in 0..<swipes { app.swipeUp(); shot("\(name) \(i + 1)") }
    }

    private func song(_ lang: String, _ args: [String] = []) {
        let big = args.isEmpty ? "" : " 大きい文字"
        launch(lang, ["SONG_DETAIL_PREVIEW": "765as_蒼い鳥"], args)
        sweep("\(lang) 曲\(big)", 1)
        if tap(["歌詞", "Lyrics", "가사"]) { sweep("\(lang) 歌詞タブ\(big)", 2) }
        if tap(["披露履歴", "Performances", "공연 기록"]) { sweep("\(lang) 披露履歴\(big)", 2) }
    }

    private func player(_ lang: String, _ args: [String] = []) {
        let big = args.isEmpty ? "" : " 大きい文字"
        launch(lang, ["PLAYER_SHOT": "lyrics"], args)
        shot("\(lang) 再生 歌詞\(big)")
        if tap(["くり返す", "Repeat", "반복"]) { shot("\(lang) 再生 くり返し中\(big)") }
        if tap(["次に流れる曲", "Up next", "다음에 재생할 곡"]) { shot("\(lang) 再生 次の曲\(big)") }
        if tap(["歌詞", "Lyrics", "가사"]), tap(["歌詞", "Lyrics", "가사"]) { shot("\(lang) 再生 ジャケット\(big)") }
        if tap(["その他", "More", "더보기"]) { shot("\(lang) 再生 その他\(big)") }
    }

    private static let large = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]

    func testSongJa() { song("ja") }
    func testSongEn() { song("en") }
    func testSongKo() { song("ko") }
    func testSongJaLarge() { song("ja", Self.large) }
    func testPlayerJa() { player("ja") }
    func testPlayerEn() { player("en") }
    func testPlayerJaLarge() { player("ja", Self.large) }
    func testPlayerOther() {
        for mode in ["none", "preview", "bar"] {
            launch("ja", ["PLAYER_SHOT": mode])
            shot("ja 再生 \(mode)")
        }
    }
}
