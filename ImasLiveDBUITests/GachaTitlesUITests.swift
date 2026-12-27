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

    private func launch(dark: Bool) {
        XCUIDevice.shared.appearance = dark ? .dark : .light
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launchEnvironment = ["SCREENSHOT_MODE": "1", "ME_PREVIEW": "photo", "GACHA_FILL": "used"]
        app.launch()
        _ = app.tabBars.firstMatch.waitForExistence(timeout: 60)
        Thread.sleep(forTimeInterval: 8)
        app.tabBars.firstMatch.buttons.element(boundBy: 4).tap()
        Thread.sleep(forTimeInterval: 3)
        tap("称号ガチャ")
    }

    private func open(dark: Bool = false) {
        launch(dark: dark)
        shot("00 gacha", wait: 6)
        if hit("集めた称号") == nil { app.swipeUp() }
        tap("集めた称号")
        XCTAssertTrue(app.textFields["曲名・アイドル名"].waitForExistence(timeout: 20), "検索欄が出ない")
    }

    /// 見えている格子のセル (称号の名前のあとにレア度か「まだ」が付く)。
    private func cells() -> [(String, CGRect)] {
        app.scrollViews.buttons.matching(NSPredicate(format: "label MATCHES %@", "(?s).+ (N|R|SR|SSR|UR|まだ)$")).allElementsBoundByIndex
            .filter(\.isHittable).map { ($0.label, $0.frame) }
    }

    private func check(_ name: String, columns: ClosedRange<Int>) {
        let c = cells(), w = app.windows.firstMatch.frame
        XCTAssertFalse(c.isEmpty, "\(name): セルが 1 つも無い")
        for (i, a) in c.enumerated() {
            XCTAssertTrue(a.1.minX >= 0 && a.1.maxX <= w.maxX, "\(name): 横にはみ出す \(a)")
            for b in c[(i + 1)...] where a.1.insetBy(dx: 1, dy: 1).intersects(b.1.insetBy(dx: 1, dy: 1)) { XCTFail("\(name): 重なる \(a) \(b)") }
        }
        let rows = Dictionary(grouping: c, by: { Int($0.1.minY / 4) }).values.map(\.count).max() ?? 0
        XCTAssertTrue(columns.contains(rows), "\(name): 1 行に \(rows) 個。\(c.prefix(6).map(\.1))")
        if let jump = hit("SR へ") {
            for a in c where a.1.maxX > jump.frame.minX + 1 { XCTFail("\(name): レア度の印に重なる \(a) \(jump.frame)") }
        }
    }

    func testBrowse() {
        open()
        shot("01 rarity", wait: 4)
        check("レア度順", columns: 3...3)
        XCTAssertNotNil(hit("全ブランド"), "ブランドの札が無い")
        XCTAssertNotNil(hit("UR へ"), "レア度へ飛ぶ印が無い")

        app.swipeUp(); app.swipeUp()
        shot("02 scrolled")
        check("送ったあと", columns: 3...3)
        XCTAssertNil(hit("全ブランド"), "下へ送ってもブランドの札が残る")
        app.swipeDown()
        shot("03 filters back")
        XCTAssertNotNil(hit("全ブランド"), "上へ戻してもブランドの札が出ない")

        for r in ["N", "SSR", "R", "UR", "SR", "N", "UR"] {
            tap("\(r) へ", prefix: false)
            shot("04 jump \(r)")
            let first = cells().sorted { ($0.1.minY, $0.1.minX) < ($1.1.minY, $1.1.minX) }
            XCTAssertTrue(first.first?.0.hasSuffix(" \(r)") ?? false, "\(r) へ飛ばない: \(first.prefix(3).map(\.0))")
        }

        tap("アイドル")
        shot("06 idols", wait: 3)
        check("アイドル", columns: 3...4)
        tap("すべて")
        app.swipeDown()
        tap("ミリオン"); shot("07 million", wait: 3)
        check("ミリオン", columns: 3...3)
        tap("全ブランド")
        tap("新しい順"); shot("08 newest", wait: 3)
        XCTAssertNotNil(hit("今日"), "「今日」の見出しが無い")
        XCTAssertNil(hit("SR へ"), "新しい順でもレア度へ飛ぶ印が出る")
        check("新しい順", columns: 3...3)
    }

    func testSearchAndSheet() {
        open()
        let field = app.textFields["曲名・アイドル名"]
        field.tap()
        field.typeText("Thank You")
        shot("09 search song", wait: 3)
        XCTAssertTrue(hit("持っている") != nil || hit("持っていない") != nil, "見出しが無い")
        XCTAssertTrue(cells().contains { $0.0.hasPrefix("Thank You!") }, "Thank You! が出ない: \(cells().map(\.0))")
        check("検索", columns: 1...3)
        tap("Thank You!"); shot("10 sheet", wait: 3)
        XCTAssertTrue(hit("名刺に付ける") != nil || hit("Thank You!") != nil, "中身が出ない")
        app.swipeDown(velocity: .fast)
        Thread.sleep(forTimeInterval: 1)
        if field.isHittable { field.tap() }
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 12) + "zzzzqqq")
        shot("11 nothing", wait: 3)
        XCTAssertNotNil(hit("見つかりません"), "見つからないときの一言が無い")
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 12))
        shot("12 cleared", wait: 3)
        XCTAssertNotNil(hit("全ブランド"), "消しても元の一覧に戻らない")
        if let cell = cells().first { tap(cell.0, prefix: false); shot("13 owned sheet", wait: 3) }
        XCTAssertNotNil(hit("名刺に付ける"), "付けるボタンが無い")
    }

    /// ガチャ画面の券と、その下の行が押せるか。
    func testGachaScreen() {
        launch(dark: false)
        shot("20 gacha", wait: 6)
        for l in ["出る称号を見る", "好きなSSRを選ぶ", "値段と出る割合", "集めた称号", "1回引く", "10連引く"] {
            let all = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", l)).allElementsBoundByIndex
            print("GEOM[row \(l)] \(all.prefix(4).map { "\($0.elementType.rawValue) \($0.frame) \($0.isHittable)" })")
        }
        if let one = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "1回引く")).allElementsBoundByIndex.first {
            XCTAssertTrue(one.isHittable && one.frame.width > 100, "1回引くが見えない: \(one.frame)")
        } else { XCTFail("1回引くが無い") }
        app.swipeUp(); shot("21 gacha scrolled")
        XCTAssertNotNil(hit("出る称号を見る"), "送っても「出る称号を見る」が押せない")
        XCTAssertNotNil(hit("好きなSSRを選ぶ"), "送っても「好きなSSRを選ぶ」が押せない")
        XCTAssertNotNil(hit("集めた称号"), "送っても「集めた称号」が押せない")
        tap("出る称号を見る"); shot("22 contents", wait: 5)
        XCTAssertNotNil(hit("まだ"), "出る称号が開かない")
    }

    func testDark() {
        open(dark: true)
        shot("14 dark", wait: 4)
        check("ダーク", columns: 3...3)
        XCUIDevice.shared.appearance = .light
    }
}
