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
        // 部品の種類・文字・枠をログに書き出す (重なり・はみ出しを文字で確かめる)。
        if let root = try? app.snapshot() {
            print("DUMP-BEGIN\t\(name)\t\(root.frame)")
            dump(root, depth: 0, bounds: root.frame)
            print("DUMP-END\t\(name)")
        }
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func dump(_ node: XCUIElementSnapshot, depth: Int, bounds: CGRect) {
        let f = node.frame
        if f.intersects(bounds), !node.label.isEmpty || [.cell, .collectionView, .navigationBar, .tabBar, .sheet].contains(node.elementType) {
            let text = node.label.split(whereSeparator: \.isNewline).joined(separator: " / ").prefix(90)
            print("DUMP\t\(depth)\t\(node.elementType.rawValue)\t\(Int(f.minX)),\(Int(f.minY)),\(Int(f.width)),\(Int(f.height))\t\(node.isSelected ? "*" : "")\(text)")
        }
        for child in node.children { dump(child, depth: depth + 1, bounds: bounds) }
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

    private func month(_ year: Int, _ m: Int, _ step: String) {
        let text = "\(year)年 \(m)月"
        let found = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", text)).firstMatch.waitForExistence(timeout: 4)
        print("MONTH\t\(step)\t\(text)\t\(found)")
        XCTAssertTrue(found, "\(step): 月の頭が \(text) でない")
    }

    private func schedule(_ lang: String, _ args: [String] = []) {
        let big = args.isEmpty ? "" : " 大きい文字"
        launch(lang, ["INITIAL_TAB": "0", "LIVE_NOW": "2026-12-24 12:00"], args + ["-calendar_show_birthdays", "1"])
        shot("\(lang) スケジュール\(big)")
        guard args.isEmpty, lang == "ja" else { return }
        month(2026, 12, "最初")
        _ = tap(["次の月"]); Thread.sleep(forTimeInterval: 2); month(2027, 1, "次の月"); shot("ja スケジュール 1月")
        _ = tap(["次の月"]); _ = tap(["次の月"]); Thread.sleep(forTimeInterval: 2); month(2027, 3, "2 回送る"); shot("ja スケジュール 3月")
        for _ in 0..<4 { _ = tap(["前の月"]) }
        Thread.sleep(forTimeInterval: 2); month(2026, 11, "4 回戻す"); shot("ja スケジュール 11月")
        // 下のタブに触れないよう、一覧の中だけで送る。
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.84))
        let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.66))
        let december = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "2026年 12月")).firstMatch
        var drags = 0
        while drags < 40, !(december.exists && december.frame.minY < 120) {
            from.press(forDuration: 0.02, thenDragTo: to, withVelocity: .fast, thenHoldForDuration: 0)
            drags += 1
        }
        print("DRAGS\t\(drags)")
        Thread.sleep(forTimeInterval: 2); month(2026, 12, "指で送る"); shot("ja スケジュール 指で送る")
        let day = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "12月27日")).firstMatch
        if day.exists { day.tap(); Thread.sleep(forTimeInterval: 2); shot("ja スケジュール 27日を押す") }
        let filter = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "絞り込み")).firstMatch
        if filter.exists, filter.isHittable { filter.tap(); Thread.sleep(forTimeInterval: 2); shot("ja スケジュール 絞り込み") }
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

    func testSchedule1() { schedule("ja") }
    func testSchedule2() { schedule("en") }
    func testScheduleLarge() { schedule("ja", Self.large) }
}
