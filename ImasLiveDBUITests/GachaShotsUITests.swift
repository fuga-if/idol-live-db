import XCTest

@MainActor
final class GachaShotsUITests: XCTestCase {
    private var app: XCUIApplication!
    override func setUp() async throws { continueAfterFailure = true }

    private func launch(_ env: [String: String], dark: Bool = false) {
        XCUIDevice.shared.appearance = dark ? .dark : .light
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launchEnvironment = ["SCREENSHOT_MODE": "1"].merging(env) { _, new in new }
        app.launch()
    }
    private func shot(_ name: String, wait: Double = 2) {
        Thread.sleep(forTimeInterval: wait)
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name; a.lifetime = .keepAlways
        add(a)
    }
    private func tap(_ label: String) {
        let b = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@ OR label BEGINSWITH %@", label, label)).allElementsBoundByIndex.first { $0.isHittable }
        guard let b else { XCTFail("\(label) が無い"); return }
        b.tap()
    }

    func testEntrances() {
        launch(["ME_PREVIEW": "photo", "GACHA_FILL": "free"])
        _ = app.tabBars.firstMatch.waitForExistence(timeout: 60)
        shot("01 band", wait: 12)
        app.tabBars.firstMatch.buttons.element(boundBy: 4).tap()
        shot("02 pdesk", wait: 5)
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "メニュー")).firstMatch.tap()
        shot("03 menu")
        tap("称号ガチャ")
        shot("04 gacha ALL", wait: 6)
        app.swipeLeft(); shot("05 gacha 2")
        app.swipeLeft(); shot("06 gacha 3")
        tap("出る称号を見る"); shot("07 contents song", wait: 5)
        tap("アイドル"); shot("08 contents idol", wait: 4)
        tap("まだ"); shot("09 contents missing", wait: 3)
        tap("出る割合"); shot("10 rates")
        app.swipeUp(); shot("11 rates bottom")
    }

    func testCompleteAndPick() {
        launch(["ME_PREVIEW": "photo", "GACHA_FILL": "used"], dark: false)
        _ = app.tabBars.firstMatch.waitForExistence(timeout: 60)
        Thread.sleep(forTimeInterval: 8)
        app.tabBars.firstMatch.buttons.element(boundBy: 4).tap()
        shot("12 pdesk used", wait: 5)
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "メニュー")).firstMatch.tap()
        shot("13 menu used")
        tap("称号ガチャ")
        Thread.sleep(forTimeInterval: 6)
        for _ in 0..<9 { app.swipeLeft() }
        shot("14 last gacha", wait: 3)
        tap("好きなSSRを選ぶ"); shot("15 pick", wait: 5)
        let cell = app.scrollViews.buttons.element(boundBy: 1)
        if cell.isHittable { cell.tap() }
        shot("16 pick chosen")
    }

    func testDark() {
        launch(["ME_PREVIEW": "photo", "GACHA_FILL": "free"], dark: true)
        _ = app.tabBars.firstMatch.waitForExistence(timeout: 60)
        shot("17 dark band", wait: 12)
        app.buttons["引く"].firstMatch.tap()
        shot("18 dark gacha", wait: 6)
        tap("出る称号を見る"); shot("19 dark contents", wait: 5)
        XCUIDevice.shared.appearance = .light
    }

    func testShow() {
        launch(["ME_PREVIEW": "photo", "GACHA_FILL": "free", "GACHA_DEMO": "song", "GACHA_DEMO_STEP": "auto"])
        for i in 0..<16 { shot("20 rank-up \(i)", wait: i == 0 ? 8 : 0.4) }
        launch(["ME_PREVIEW": "photo", "GACHA_FILL": "free", "GACHA_DEMO": "ten", "GACHA_DEMO_STEP": "result"])
        shot("21 result", wait: 10)
    }
}
