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

    private func schedule(_ lang: String, _ args: [String] = []) {
        let big = args.isEmpty ? "" : " 大きい文字"
        // 年末は誕生日と公演、締切の時期は受付が並ぶ。
        launch(lang, ["INITIAL_TAB": "0", "LIVE_NOW": "2026-12-24 12:00"], args + ["-calendar_show_birthdays", "1"])
        shot("\(lang) スケジュール\(big)")
        let list = app.collectionViews.firstMatch
        if list.exists { list.swipeUp(); shot("\(lang) スケジュール 送る\(big)"); list.swipeUp(); list.swipeUp(); shot("\(lang) スケジュール 翌月\(big)") }
        guard args.isEmpty else { return }
        if tap(["前の月", "Previous month", "이전 달"]) { Thread.sleep(forTimeInterval: 2); shot("\(lang) スケジュール 前の月") }
        let filter = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ OR label BEGINSWITH %@ OR label BEGINSWITH %@", "フィルタ", "Filter", "필터")).firstMatch
        if filter.exists, filter.isHittable { filter.tap(); Thread.sleep(forTimeInterval: 2); shot("\(lang) スケジュール 絞り込み") }
    }

    private func idol(_ lang: String, _ name: String, _ args: [String] = []) {
        let big = args.isEmpty ? "" : " 大きい文字"
        for segment in [0, 1] {
            launch(lang, ["PROFILE_PARTS_PREVIEW": "profile", "PREVIEW_IDOL": name, "IDOL_SEGMENT": "\(segment)",
                          "LIVE_NOW": "2026-12-24 12:00"], args)
            sweep("\(lang) \(name) \(segment)\(big)", 2)
        }
    }

    private static let large = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]

    func testScheduleJa() { schedule("ja") }
    func testScheduleEn() { schedule("en") }
    func testScheduleKo() { schedule("ko") }
    func testScheduleLarge() { schedule("ja", Self.large) }
    func testScheduleWeek() {
        launch("ja", ["INITIAL_TAB": "0", "LIVE_NOW": "2026-12-24 12:00"], ["-calendar_display_mode", "1"])
        shot("ja スケジュール 週")
    }
    func testIdolJa() { idol("ja", "浅倉透") }
    func testIdolJa2() { idol("ja", "天海春香") }
    func testIdolEn() { idol("en", "浅倉透") }
    func testIdolLarge() { idol("ja", "浅倉透", Self.large) }
}
