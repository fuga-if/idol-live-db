import XCTest

/// ユニットの画面を日本語と韓国語で撮る (確認用の枝だけに置く)。
@MainActor
final class LanguageShotsUITests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = true }

    private func launch(_ lang: String, _ env: [String: String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = lang == "ko"
            ? ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
            : ["-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launchEnvironment = ["SCREENSHOT_MODE": "1", "FAKE_FEEDBACK": "1"].merging(env) { _, b in b }
        app.launch()
        return app
    }

    private func snap(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func detail(_ lang: String, _ tabs: [String]) {
        let app = launch(lang, ["PROFILE_PARTS_PREVIEW": "unit", "PREVIEW_UNIT": "アンティーカ"])
        _ = app.buttons[tabs[0]].waitForExistence(timeout: 40)
        Thread.sleep(forTimeInterval: 5)
        for (i, t) in tabs.enumerated() {
            let b = app.buttons[t].firstMatch
            XCTAssertTrue(b.exists, "\(t) が無い")
            if b.exists { b.tap() }
            Thread.sleep(forTimeInterval: 3)
            snap("\(lang)-detail-\(i + 1)")
        }
        app.swipeUp()
        Thread.sleep(forTimeInterval: 2)
        snap("\(lang)-detail-5")
    }

    private func list(_ lang: String) {
        let app = launch(lang, [:])
        _ = app.tabBars.firstMatch.waitForExistence(timeout: 40)
        app.tabBars.buttons["アイドル"].firstMatch.tap()
        Thread.sleep(forTimeInterval: 3)
        app.buttons["ユニット"].firstMatch.tap()
        Thread.sleep(forTimeInterval: 4)
        snap("\(lang)-list-1")
        let field = app.textFields.firstMatch
        if field.waitForExistence(timeout: 5) {
            field.tap()
            field.typeText("zzzz")
            Thread.sleep(forTimeInterval: 2)
            snap("\(lang)-list-2")
        }
    }

    func testKoDetail() { detail("ko", ["곡", "멤버", "호칭표", "커뮤니티"]) }
    func testKoList() { list("ko") }
    func testJaDetail() { detail("ja", ["楽曲", "メンバー", "呼称表", "コミュニティ"]) }
    func testJaList() { list("ja") }
}
