import XCTest

/// 設定の「言語」で切り替えると、起動し直さずに全部の画面が変わり、次の起動にも残り、元に戻せる。
@MainActor
final class LanguageSwitchUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws { continueAfterFailure = false }

    func testSwitchWithoutRelaunch() {
        launch(choice: "device")
        openLanguage()
        app.buttons["language.ko"].tap()

        // 同じ画面のまま変わり、戻すボタンは前の言語で出る。
        XCTAssertTrue(app.navigationBars["언어"].waitForExistence(timeout: 15), "言語の画面が韓国語にならない")
        XCTAssertTrue(app.buttons["日本語に戻す"].waitForExistence(timeout: 5), "戻すボタンが前の言語で出ない")
        shoot("言語 (韓国語に切り替えた直後)")
        back()
        XCTAssertTrue(app.navigationBars["설정"].waitForExistence(timeout: 10), "設定が韓国語にならない")
        shoot("設定 (韓国語)")
        app.buttons["닫기"].firstMatch.tap()
        XCTAssertTrue(app.tabBars.buttons["라이브"].waitForExistence(timeout: 20), "タブが韓国語にならない")
        app.tabBars.buttons["라이브"].tap()
        Thread.sleep(forTimeInterval: 3)
        shoot("ライブ (韓国語)")
        print("LANG-SWITCH ライブ: \(visible())")
        app.tabBars.buttons["아이돌"].tap()
        Thread.sleep(forTimeInterval: 3)
        shoot("アイドル (韓国語)")
        print("LANG-SWITCH アイドル: \(visible())")

        // 起動し直しても残る。
        launch(choice: nil)
        XCTAssertTrue(app.tabBars.buttons["라이브"].waitForExistence(timeout: 60), "起動し直すと戻ってしまう")

        // 英語へ。続けて日本語へ。
        openLanguage()
        app.buttons["language.en"].tap()
        XCTAssertTrue(app.navigationBars["Language"].waitForExistence(timeout: 15), "英語にならない")
        XCTAssertTrue(app.buttons["한국어로 되돌리기"].waitForExistence(timeout: 5), "戻すボタンが前の言語で出ない")
        shoot("言語 (英語に切り替えた直後)")
        app.buttons["language.ja"].tap()
        XCTAssertTrue(app.navigationBars["言語"].waitForExistence(timeout: 15), "日本語に戻らない")
        app.buttons["language.device"].tap()
        back()
        app.buttons["閉じる"].firstMatch.tap()
        XCTAssertTrue(app.tabBars.buttons["ライブ"].waitForExistence(timeout: 20), "タブが日本語に戻らない")
    }

    // MARK: -

    private func launch(choice: String?) {
        app.terminate()
        app.launchArguments = ["-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launchEnvironment = ["SCREENSHOT_MODE": "1", "FAKE_FEEDBACK": "1"]
        if let choice { app.launchEnvironment["APP_LANGUAGE"] = choice }
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 90), "起動しない")
    }

    private func openLanguage() {
        // 「メニューを閉じる」(伏せの面) を拾わないよう、前方一致は使わない。
        let menus = app.buttons.matching(NSPredicate(
            format: "label IN %@ OR label BEGINSWITH %@ OR label BEGINSWITH %@", ["メニュー", "메뉴"], "メニュー (", "메뉴 ("))
        XCTAssertTrue(menus.firstMatch.waitForExistence(timeout: 30), "横メニューの入口が無い")
        // 横メニューの中身は、閉じている間も画面の左の外に居る。出てくるまで、押せる入口のあるタブを探して押す。
        let settings = app.buttons.matching(NSPredicate(format: "label IN %@", ["設定", "설정"])).firstMatch
        for tab in 0..<8 where !isOnScreen(settings) {
            if let menu = menus.allElementsBoundByIndex.first(where: \.isHittable) {
                menu.tap()
            } else {
                app.tabBars.firstMatch.buttons.element(boundBy: tab % 5).tap()
            }
            Thread.sleep(forTimeInterval: 2)
        }
        XCTAssertTrue(isOnScreen(settings), "横メニューが開かない: \(visible()) / \(menus.allElementsBoundByIndex.map { "\($0.label) \($0.frame) \($0.isHittable)" })")
        settings.tap()
        let row = app.buttons["language.row"]
        let bar = app.navigationBars.matching(NSPredicate(format: "identifier IN %@", ["設定", "설정"])).firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 15), "設定が開かない")
        for _ in 0..<6 where !(row.exists && row.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(row.exists, "言語の行が無い: \(visible())")
        shoot("設定")
        row.tap()
        XCTAssertTrue(app.buttons["language.ko"].waitForExistence(timeout: 10), "言語の画面が開かない: \(visible())")
    }

    private func isOnScreen(_ element: XCUIElement) -> Bool {
        element.exists && element.frame.minX >= 0 && element.isHittable
    }

    private func back() { app.navigationBars.buttons.firstMatch.tap() }

    private func visible() -> String {
        app.staticTexts.allElementsBoundByIndex.prefix(40).map(\.label).joined(separator: " | ")
    }

    private func shoot(_ name: String) {
        guard let root = try? app.snapshot() else { return }
        func walk(_ n: XCUIElementSnapshot) {
            if !n.label.isEmpty, n.frame.intersects(root.frame) {
                let f = n.frame
                print("LANG-SWITCH\t\(name)\t\(n.elementType.rawValue)\t\(Int(f.minX)),\(Int(f.minY)),\(Int(f.width)),\(Int(f.height))\t\(n.label.replacingOccurrences(of: "\n", with: " ").prefix(60))")
            }
            n.children.forEach(walk)
        }
        walk(root)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
