import XCTest

/// 集めた称号の画面を実際に触って、並び・検索・重なりを確かめる (見本の称号を数百個入れる)。
@MainActor
final class GachaTitlesUITests: XCTestCase {
    private var app: XCUIApplication!
    override func setUp() async throws { continueAfterFailure = true }

    private func shot(_ name: String, wait: Double = 1.5) {
        Thread.sleep(forTimeInterval: wait)
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name; a.lifetime = .keepAlways
        add(a)
        dump(name)
    }

    /// 画面にあるものの名前と位置を文字で残す (画像を開けない場所からでも並びが分かるように)。
    private func dump(_ name: String) {
        guard let root = try? app.snapshot() else { return }
        let w = root.frame
        var out: [String] = []
        func walk(_ e: any XCUIElementSnapshot) {
            let f = e.frame
            if !e.label.isEmpty, f.width > 0, f.intersects(w), [.button, .staticText, .textField, .image, .navigationBar, .tabBar].contains(e.elementType) {
                out.append("\(e.label.prefix(16).replacingOccurrences(of: "\n", with: " "))@\(Int(f.minX)),\(Int(f.minY)),\(Int(f.width))x\(Int(f.height))")
            }
            e.children.forEach(walk)
        }
        walk(root)
        // 手前の画面 (あとに積んだもの) を残す。
        out = Array(out.suffix(75))
        print("GEOM[\(name)] \(Int(w.width))x\(Int(w.height)) " + out.joined(separator: " | "))
    }

    private func hit(_ label: String, prefix: Bool = true) -> XCUIElement? {
        app.descendants(matching: .any).matching(NSPredicate(format: prefix ? "label BEGINSWITH %@" : "label == %@", label))
            .allElementsBoundByIndex.first { $0.isHittable }
    }

    private func tap(_ label: String, prefix: Bool = true) {
        guard let e = hit(label, prefix: prefix) else { XCTFail("\(label) が無い"); return }
        e.tap()
    }

    private func launch(demo: String? = nil) {
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launchEnvironment = ["SCREENSHOT_MODE": "1", "ME_PREVIEW": "photo", "GACHA_FILL": "used"]
        if let demo { app.launchEnvironment["GACHA_DEMO"] = demo; app.launchEnvironment["GACHA_DEMO_STEP"] = "result" }
        app.launch()
        // 見本の指定があると、起動してすぐ結果の画面が開く (下のタブを押すと、結果の画面のボタンに当たる)。
        if demo != nil { return }
        _ = app.tabBars.firstMatch.waitForExistence(timeout: 60)
        Thread.sleep(forTimeInterval: 8)
        app.tabBars.firstMatch.buttons.element(boundBy: 4).tap()
        Thread.sleep(forTimeInterval: 3)
    }

    private func rows(_ label: String) -> [XCUIElement] {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", label)).allElementsBoundByIndex
    }

    /// 横メニューの行からガチャが開く。
    func testFromMenu() {
        launch()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "メニュー (")).firstMatch.tap()
        Thread.sleep(forTimeInterval: 3)
        let all = rows("称号ガチャ")
        print("GEOM[row menu] \(all.map { "\($0.label.prefix(20)) \($0.frame) \($0.isHittable)" })")
        // Pデスクの札 (高さ 100 以上) ではなく、メニューの行。
        guard let row = all.first(where: { $0.frame.height < 80 }) else { XCTFail("メニューに称号ガチャの行が無い"); return }
        XCTAssertTrue(row.isHittable, "メニューの行が押せない")
        row.tap()
        XCTAssertTrue(app.buttons["出る称号を見る"].firstMatch.waitForExistence(timeout: 15), "メニューからガチャが開かない")
        shot("20 gacha menu")
    }

    /// Pデスクの札からガチャが開き、中のボタンが全部押せる。
    func testFromCard() {
        launch()
        guard let card = rows("称号ガチャ").first(where: \.isHittable) else { XCTFail("Pデスクの札が無い"); return }
        card.tap()
        shot("20 gacha", wait: 6)
        for l in ["出る称号を見る", "好きなSSRを選ぶ", "値段と出る割合", "集めた称号", "1回", "10連"] {
            print("GEOM[row \(l)] \(rows(l).prefix(4).map { "\($0.frame) \($0.isHittable)" })")
        }
        // 1 回と 10 連が 1 : 1.4 の幅で並ぶ。
        if let one = rows("1回").first, let ten = rows("10連").first {
            XCTAssertTrue(one.isHittable && ten.isHittable, "引くボタンが押せない")
            XCTAssertEqual(ten.frame.width / max(1, one.frame.width), 1.4, accuracy: 0.05, "\(one.frame) \(ten.frame)")
            XCTAssertEqual(one.frame.height, ten.frame.height, accuracy: 0.5)
            XCTAssertLessThanOrEqual(ten.frame.maxX, app.windows.firstMatch.frame.width)
        } else { XCTFail("引くボタンが 2 つ無い") }
        for (l, inside) in [("好きなSSRを選ぶ", "好きなSSRを選ぶ"), ("値段と出る割合", "ブランド"), ("出る称号を見る", "まだ"), ("集めた称号", "称号")] {
            if !rows(l).contains(where: \.isHittable) { app.swipeUp(); Thread.sleep(forTimeInterval: 1); print("GEOM[row \(l) 送った] \(rows(l).prefix(4).map { "\($0.frame) \($0.isHittable)" })") }
            guard let b = rows(l).first(where: \.isHittable) else { XCTFail("\(l) が押せない"); continue }
            b.tap()
            shot("21 gacha \(l)", wait: 4)
            XCTAssertNotNil(hit(inside), "\(l) を押しても開かない")
            // 閉じるか戻る。
            if let c = rows("閉じる").first(where: \.isHittable) { c.tap() } else { app.navigationBars.buttons.firstMatch.tap() }
            Thread.sleep(forTimeInterval: 2)
            XCTAssertFalse(rows("値段と出る割合").isEmpty, "\(l) から戻れない")
        }
    }

    /// 結果の画面の「もう1回」「もう10連」も、幅が残っていて押せる。
    func testResultButtons() {
        for (demo, label) in [("song", "もう1回"), ("unit", "もう1回"), ("ten", "もう10連")] {
            launch(demo: demo)
            for n in 1...3 {
                shot("res \(demo) \(n)", wait: 12)
                let all = rows(label)
                print("RES[\(demo) \(n)] \(all.map { "\($0.label) \($0.frame) \($0.isHittable)" }) 画面の状態 \(app.state.rawValue)")
                if let b = all.first(where: { $0.isHittable && $0.frame.width > 100 }) {
                    // 押すと、もう一度引いて結果の画面に戻る。
                    b.tap(); Thread.sleep(forTimeInterval: 8)
                    print("RES[\(demo) 押したあと] \(rows(label).map { "\($0.frame) \($0.isHittable)" })")
                    XCTAssertTrue(rows(label).contains { $0.isHittable && $0.frame.width > 100 }, "\(demo): 押したあとに \(label) が無い")
                    break
                }
                if n == 3 { XCTFail("\(demo): \(label) が押せない") }
            }
            app.terminate()
        }
    }
}
