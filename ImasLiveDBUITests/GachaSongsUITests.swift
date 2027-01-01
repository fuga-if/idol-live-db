import XCTest

/// 楽曲の券・毎日の無料・集めた称号を実際に触って、写真を残す。
@MainActor
final class GachaSongsUITests: XCTestCase {
    private var app: XCUIApplication!
    override func setUp() async throws { continueAfterFailure = true }

    private func shot(_ name: String, wait: Double = 2) {
        Thread.sleep(forTimeInterval: wait)
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name; a.lifetime = .keepAlways
        add(a)
    }

    private func all(_ label: String, prefix: Bool) -> [XCUIElement] {
        app.descendants(matching: .any).matching(NSPredicate(format: prefix ? "label BEGINSWITH %@" : "label == %@", label)).allElementsBoundByIndex
    }
    private func hit(_ label: String, prefix: Bool = true) -> XCUIElement? { all(label, prefix: prefix).first { $0.isHittable } }
    private func tap(_ label: String, prefix: Bool = true) {
        guard let e = hit(label, prefix: prefix) else { XCTFail("\(label) が無い"); return }
        e.tap()
    }

    /// 券の上の切り替え (下のタブバーにも「楽曲」がある)。
    private func ticket(_ name: String) {
        guard let e = all(name, prefix: false).first(where: { $0.isHittable && $0.frame.minY < 260 }) else { XCTFail("券の \(name) が無い"); return }
        e.tap()
    }

    private func launch(dark: Bool = false) {
        XCUIDevice.shared.appearance = dark ? .dark : .light
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launchEnvironment = ["SCREENSHOT_MODE": "1", "ME_PREVIEW": "photo", "GACHA_FILL": "free"]
        app.launch()
        _ = app.tabBars.firstMatch.waitForExistence(timeout: 60)
        Thread.sleep(forTimeInterval: 8)
        app.tabBars.firstMatch.buttons.element(boundBy: 4).tap()
        Thread.sleep(forTimeInterval: 3)
        for i in 0..<6 {
            switch i % 3 {
            case 0: app.buttons.matching(NSPredicate(format: "label == %@", "引く")).allElementsBoundByIndex.first { $0.isHittable }?.tap()
            case 1: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.32)).tap()
            default: hit("称号ガチャ")?.tap()
            }
            Thread.sleep(forTimeInterval: 6)
            if app.navigationBars["称号ガチャ"].exists, hit("値段と出る割合") != nil || hit("10連引く") != nil { return }
        }
        XCTFail("ガチャ画面が開かない")
    }

    private func label(of prefix: String) -> String {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).allElementsBoundByIndex.first { $0.isHittable }?.label ?? "無し"
    }

    func testSongs() {
        launch()
        shot("1 all", wait: 4)
        XCTAssertTrue(label(of: "10連引く").contains("今日は無料"), "ALL の10連: \(label(of: "10連引く"))")
        XCTAssertTrue(label(of: "1回引く").contains("20pt"), "ALL の1回: \(label(of: "1回引く"))")
        ticket("楽曲")
        shot("2 songs", wait: 4)
        XCTAssertTrue(label(of: "10連引く").contains("300pt"), "楽曲の10連: \(label(of: "10連引く"))")
        XCTAssertTrue(label(of: "1回引く").contains("30pt"), "楽曲の1回: \(label(of: "1回引く"))")
        XCTAssertNotNil(hit("10連で SR以上が1つ、持っていない曲が3つ入る"), "楽曲の一言が無い")
        tap("値段と出る割合")
        shot("3 rates", wait: 3)
        XCTAssertTrue(all("1回 30pt", prefix: true).count >= 1 || hit("楽曲", prefix: false) != nil, "値段の表に楽曲が無い")
        app.swipeUp()
        shot("3b rates")
        if let close = all("閉じる", prefix: false).last(where: { $0.isHittable }) { close.tap() } else { app.swipeDown(velocity: .fast); app.swipeDown(velocity: .fast) }
        Thread.sleep(forTimeInterval: 2)
        if hit("出る称号を見る") == nil { app.swipeUp() }
        // 隣の券の「出る称号を見る」も端に見えているので、真ん中の券のものを押す
        let mid = app.frame.midX
        let links = all("出る称号を見る", prefix: true).filter { abs($0.frame.midX - mid) < 40 }
        XCTAssertFalse(links.isEmpty, "真ん中の券に出る称号が無い")
        links.first { $0.isHittable }?.tap()
        Thread.sleep(forTimeInterval: 3)
        if !app.navigationBars["楽曲で出る称号"].exists { links.last?.tap() }
        shot("4 contents", wait: 5)
        XCTAssertNotNil(hit("全ブランド"), "ブランドの札が無い")
        tap("ミリオン")
        shot("5 contents ml", wait: 4)
        let bar = app.navigationBars["楽曲で出る称号"]
        if bar.exists { bar.buttons.firstMatch.tap() } else { XCTFail("出る称号の題が違う") }
        Thread.sleep(forTimeInterval: 2)
        ticket("ミリオン")
        Thread.sleep(forTimeInterval: 2)
        XCTAssertTrue(label(of: "10連引く").contains("300pt"), "ミリオンの10連: \(label(of: "10連引く"))")
    }
}
