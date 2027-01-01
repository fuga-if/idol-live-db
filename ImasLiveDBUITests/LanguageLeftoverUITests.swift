import XCTest

/// 新しいライブの画面を撮るだけの確認用 (develop へ入れない)。
@MainActor
final class LanguageLeftoverUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws { continueAfterFailure = true }

    private func launch(_ lang: String, _ env: [String: String] = [:], _ args: [String] = []) -> Bool {
        app = XCUIApplication()
        let region = ["ja": "ja_JP", "en": "en_US", "ko": "ko_KR"][lang]!
        app.launchArguments = ["-AppleLanguages", "(\(lang))", "-AppleLocale", region] + args
        app.launchEnvironment = ["SCREENSHOT_MODE": "1", "FAKE_FEEDBACK": "1"].merging(env) { _, new in new }
        app.launch()
        guard app.tabBars.firstMatch.waitForExistence(timeout: 60) else { return false }
        Thread.sleep(forTimeInterval: 5)
        return true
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

    private func liveTabs(_ lang: String, _ args: [String] = []) {
        guard launch(lang, [:], args) else { return XCTFail("起動しない") }
        let big = args.isEmpty ? "" : " 大きい文字"
        if tap(["今後の予定", "Upcoming", "예정"]) { sweep("\(lang) 今後の予定\(big)", 2) }
        app.swipeDown(); app.swipeDown(); app.swipeDown()
        if tap(["開催済み", "Past", "지난 라이브"]) { sweep("\(lang) 開催済み\(big)", 2) }
    }

    func testTabsJa() { liveTabs("ja") }
    func testTabsEn() { liveTabs("en") }
    func testTabsKo() { liveTabs("ko") }
    func testTabsJaLarge() { liveTabs("ja", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]) }

    func testToday() {
        for (i, now) in ["2026-11-07 14:00", "2026-11-07 18:30", "2026-11-07 22:00", "2026-11-08 22:00"].enumerated() {
            guard launch("ja", ["LIVE_NOW": now]) else { continue }
            sweep("ja 本日開催 \(i + 1)", i == 2 ? 3 : 1)
        }
        for lang in ["en", "ko"] where launch(lang, ["LIVE_NOW": "2026-11-07 22:00"]) { sweep("\(lang) 本日開催 3", 2) }
    }
}
