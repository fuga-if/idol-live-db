import XCTest

/// 韓国語のストア画像に使う 9 画面を開いて、画面そのものを PNG で残す。
///
/// 見本の記録は先に `tools/store_shots/seed_ko.py` がシミュレータの DB に入れる。
/// 通しで動かすのは `tools/store_shots/run_ko.sh`。`STORE_SHOTS_DIR` が無ければ飛ばすので、普段のテストでは動かない。
/// 1 画面につき送った位置を変えて何枚か残し、使う 1 枚は後で選ぶ。
/// `STORE_SHOTS_LANG=ja` で日本語にできるのは、画面の文字で探さない 2 (セトリ) と 3 (歌唱表) だけ。ほかは韓国語の文字でボタンを探す。
@MainActor
final class StoreShotsUITests: XCTestCase {
    private var app: XCUIApplication!
    private var env: [String: String] { ProcessInfo.processInfo.environment }

    override func setUp() async throws {
        continueAfterFailure = true
        try XCTSkipIf(env["STORE_SHOTS_DIR"] == nil, "STORE_SHOTS_DIR が無い")
    }

    // MARK: - 9 画面

    func test1Live() {
        launch()
        guard openTab(1) else { return }
        settle(8)
        snap("1-live-a")
        drag(0.35)
        snap("1-live-b")
    }

    func test2Setlist() {
        launch(["SHOW_PAGE_PREVIEW": show, "SHOW_PAGE_DISPLAY": "detailed"])
        guard waitForTabs() else { return }
        settle(12)
        snap("2-setlist-a")
        for name in ["b", "c", "d"] {
            drag(0.3)
            snap("2-setlist-\(name)")
        }
    }

    func test3SingingTable() {
        launch(["SHOW_PAGE_PREVIEW": show, "SHOW_PAGE_SETLIST_VIEW": "matrix"])
        guard waitForTabs() else { return }
        settle(12)
        snap("3-singing-a")
        for name in ["b", "c"] {
            drag(0.3)
            snap("3-singing-\(name)")
        }
    }

    func test4Calls() {
        launch(["PROFILE_PARTS_PREVIEW": "unit", "PREVIEW_UNIT": "アンティーカ"])
        guard app.buttons["호칭표"].firstMatch.waitForExistence(timeout: 90) else { return fail("4-calls", "호칭표 が無い") }
        settle(6)
        snap("4-calls-a")
        drag(0.18)
        snap("4-calls-b")
    }

    /// 今日から 1 日ずつ戻して 10 月 5 日にする (日本語の画像と同じ日)。
    func test5OnThisDay() {
        launch()
        guard openTab(0) else { return }
        settle(5)
        let open = button("무슨 날?")
        guard reveal(open) else { return fail("5-day", "무슨 날? が無い") }
        open.tap()
        settle(3)
        let target = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "10월 5일")).firstMatch
        let back = button("이전 날")
        guard back.waitForExistence(timeout: 10) else { return fail("5-day", "이전 날 が無い") }
        var taps = 0
        while !target.exists, taps < 370 {
            back.tap()
            taps += 1
            Thread.sleep(forTimeInterval: 0.25)
        }
        guard target.exists else { return fail("5-day", "10월 5일 に届かない") }
        settle(4)
        snap("5-day-a")
    }

    func test6Mastery() {
        guard openHub("기록"), openRow("숙련도") else { return fail("6-mastery", "숙련도 が開けない") }
        settle(5)
        // 日本語の画像と同じく、ミリオンだけに絞る。
        let chip = button("밀리언")
        for _ in 0..<4 where !(chip.exists && chip.isHittable) {
            let row = button("전체")
            guard row.exists else { break }
            let from = row.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).withOffset(CGVector(dx: 260, dy: 0))
            from.press(forDuration: 0.05, thenDragTo: from.withOffset(CGVector(dx: -200, dy: 0)))
            settle(1)
        }
        if chip.exists { chip.tap() } else { fail("6-mastery", "밀리언 の絞り込みが無い") }
        settle(4)
        snap("6-mastery-a")
    }

    func test7Tier() {
        guard openHub("놀기") else { return fail("7-tier", "놀기 が開けない") }
        guard openRow("아이돌 티어표") else { return fail("7-tier", "아이돌 티어표 が無い") }
        settle(3)
        guard openRow("좋아하는 아이돌 티어표") else { return fail("7-tier", "見本の表が無い") }
        settle(5)
        snap("7-tier-a")
    }

    func test8Playlist() {
        guard openHub("기록"), openRow("플레이리스트") else { return fail("8-playlist", "플레이리스트 が開けない") }
        settle(3)
        guard openRow("라이브 예습") else { return fail("8-playlist", "見本のプレイリストが無い") }
        settle(8)
        snap("8-playlist-a")
    }

    func test9Ledger() {
        guard openHub("기록"), openRow("가계부") else { return fail("9-ledger", "가계부 が開けない") }
        settle(5)
        snap("9-ledger-a")
        drag(0.3)
        snap("9-ledger-b")
    }

    // MARK: - 道具

    private var show: String { env["STORE_SHOTS_SHOW"] ?? "show:sh_L1100" }

    private func launch(_ extra: [String: String] = [:]) {
        app = XCUIApplication()
        let japanese = env["STORE_SHOTS_LANG"] == "ja"
        app.launchArguments = ["-AppleLanguages", japanese ? "(ja)" : "(ko)", "-AppleLocale", japanese ? "ja_JP" : "ko_KR"]
        // ティアー表は UserDefaults にあるので、見本の表を起動の引数で渡す (<16 進> は Data として読まれる)。
        if let board = env["STORE_SHOTS_TIER_HEX"], !board.isEmpty {
            app.launchArguments += ["-tier_list_boards_v2", "<\(board)>"]
        }
        app.launchEnvironment = ["SCREENSHOT_MODE": "1", "FAKE_FEEDBACK": "1"].merging(extra) { _, new in new }
        app.launch()
    }

    private func waitForTabs() -> Bool {
        let ok = app.tabBars.firstMatch.waitForExistence(timeout: 90)
        if !ok { XCTFail("タブが出ない") }
        return ok
    }

    private func openTab(_ index: Int) -> Bool {
        guard waitForTabs() else { return false }
        let tab = app.tabBars.firstMatch.buttons.element(boundBy: index)
        guard tab.waitForExistence(timeout: 5) else { XCTFail("\(index + 1) 番目のタブが無い"); return false }
        tab.tap()
        settle(2)
        return true
    }

    /// 横メニューを開いて区分 (기록 / 놀기) へ。
    private func openHub(_ name: String) -> Bool {
        launch()
        guard openTab(4) else { return false }
        let menu = app.buttons.matching(NSPredicate(format: "label == %@ OR label BEGINSWITH %@", "메뉴", "메뉴 (")).firstMatch
        guard menu.waitForExistence(timeout: 8) else { return false }
        menu.tap()
        settle(1.5)
        return openRow(name)
    }

    /// 行のボタン。数や副題を続けて読むもの (「기록, 참가 6」) も見つける。
    private func button(_ name: String) -> XCUIElement {
        let exact = app.buttons[name].firstMatch
        if exact.exists { return exact }
        let forms = ["label BEGINSWITH %@", "label ENDSWITH %@"]
        let ends = [["\(name),", "\(name)、", "\(name) "], [", \(name)", "、\(name)"]]
        let parts = zip(forms, ends).flatMap { form, words in words.map { NSPredicate(format: form, $0) } }
        return app.buttons.matching(NSCompoundPredicate(
            orPredicateWithSubpredicates: [NSPredicate(format: "label == %@", name)] + parts)).firstMatch
    }

    private func reveal(_ element: XCUIElement) -> Bool {
        _ = element.waitForExistence(timeout: 8)
        for step in 0..<8 where !(element.exists && element.isHittable) {
            if step < 5 { app.swipeUp() } else { app.swipeDown() }
            settle(0.5)
        }
        return element.exists && element.isHittable
    }

    private func openRow(_ name: String) -> Bool {
        let row = button(name)
        guard reveal(row) else { return false }
        row.tap()
        settle(2)
        return true
    }

    /// 画面の高さの `fraction` だけ、勢いを付けずに送る。
    private func drag(_ fraction: CGFloat) {
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
        let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7 - fraction))
        from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.4)
        settle(1.5)
    }

    private func settle(_ seconds: TimeInterval) { Thread.sleep(forTimeInterval: seconds) }

    private func snap(_ name: String) {
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        guard let dir = env["STORE_SHOTS_DIR"] else { return }
        do {
            try shot.pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
        } catch {
            XCTFail("\(name) を書けない: \(error)")
        }
    }

    /// 開けなかったときは、その場の画面を `FAILED-…` で残して原因を見えるようにする。
    private func fail(_ name: String, _ reason: String) {
        snap("FAILED-\(name)")
        XCTFail("\(name): \(reason)")
    }
}
