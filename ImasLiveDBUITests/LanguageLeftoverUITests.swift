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

    private func schedule(_ lang: String, _ args: [String] = []) {
        let big = args.isEmpty ? "" : " 大きい文字"
        // 年末は誕生日と公演、締切の時期は受付が並ぶ。
        launch(lang, ["INITIAL_TAB": "0", "LIVE_NOW": "2026-12-24 12:00"], args + ["-calendar_show_birthdays", "1"])
        shot("\(lang) スケジュール\(big)")
        if args.isEmpty, tap(["次の月", "Next month", "다음 달"]) { shot("\(lang) スケジュール 次の月") }
        if args.isEmpty, tap(["前の月", "Previous month", "이전 달"]) { shot("\(lang) スケジュール 戻す") }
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

    func testSchedule1() { schedule("ja") }
    func testSchedule2() { schedule("en") }
    func testScheduleLarge() { schedule("ja", Self.large) }
    func testScheduleWeek() {
        launch("ja", ["INITIAL_TAB": "0", "LIVE_NOW": "2026-12-24 12:00"], ["-calendar_display_mode", "1"])
        shot("ja スケジュール 週")
    }
    func testIdol() { idol("ja", "浅倉透") }
    func testSong() { song("ja") }
    func testPlayer() { player("ja") }
    func testLive() {
        launch("ja", ["INITIAL_TAB": "1", "LIVE_NOW": "2026-11-07 22:00"])
        sweep("ja 本日開催", 2)
        launch("ja", ["INITIAL_TAB": "1"])
        if tap(["今後の予定"]) { sweep("ja 今後の予定", 1) }
        if tap(["開催済み"]) { sweep("ja 開催済み", 1) }
    }
}
