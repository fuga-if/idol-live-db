import XCTest

/// 韓国語で全画面を開き、画面に残っている日本語を画面の名前と一緒に並べる。
///
/// 残りがあっても落とさない (訳し終えるまでは必ず残るため)。1 件ずつ `LANG-LEFT<TAB>画面<TAB>文字` と
/// ログに出し、`tools/i18n/leftover_screens.py` が画面の文言とデータの名前に分けて表にする。
/// 画面ごとに画像も残す。行き先は `LayoutAuditUITests` と同じ。
@MainActor
final class LanguageLeftoverUITests: XCTestCase {
    private var app: XCUIApplication!
    private var seen: Set<String> = []

    /// 行き先の名前。訳すと見出しが変わるので、日本語と韓国語のどちらでも見つける。
    private static let records: [[String]] = [
        ["参加ライブ", "Concerts attended"], ["予想", "Predictions"], ["お気に入り", "Favorites"], ["投稿", "Posts"], ["投票", "Votes"],
        ["回収", "Heard live"], ["習熟度", "Familiarity"], ["収支", "Expenses"], ["名刺入れ", "Card holder"], ["プレイリスト", "Playlists"],
    ]
    private static let research: [[String]] = [
        ["用語辞典", "Glossary"], ["統計", "Stats"], ["年表", "Timeline"], ["タグ", "Tags"], ["コールガイド", "Call guide"],
        ["歌詞の投稿状況", "Lyrics coverage"],
    ]

    override func setUp() async throws { continueAfterFailure = true }

    private func launch(_ env: [String: String] = [:]) {
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchEnvironment = ["SCREENSHOT_MODE": "1", "FAKE_FEEDBACK": "1"].merging(env) { _, new in new }
        app.launch()
    }

    private func launchToTabs() -> Bool {
        launch()
        return app.tabBars.firstMatch.waitForExistence(timeout: 40)
    }

    func testTabs() {
        for index in 0..<5 where launchToTabs() {
            guard let name = openTab(index) else { continue }
            sweep("タブ \(name)", swipes: 4)
        }
    }

    func testUnitList() {
        guard launchToTabs(), openTab(3) != nil else { return }
        let unit = app.buttons.matching(NSPredicate(format: "label IN %@", ["ユニット", "Units"])).firstMatch
        if unit.waitForExistence(timeout: 5) { unit.tap() }
        sweep("ユニットの一覧", swipes: 2)
    }

    func testFirstRowDetails() {
        for index in 0..<4 where launchToTabs() {
            guard let name = openTab(index) else { continue }
            let cell = app.cells.firstMatch
            guard cell.waitForExistence(timeout: 5), cell.isHittable else { continue }
            cell.tap()
            sweep("\(name) の先頭の行", swipes: 6)
        }
    }

    func testUnitDetail() {
        launch(["PROFILE_PARTS_PREVIEW": "unit", "PREVIEW_UNIT": "アンティーカ"])
        guard app.buttons["Names"].waitForExistence(timeout: 90) else { return XCTFail("ユニットの詳細が出ない") }
        Thread.sleep(forTimeInterval: 8)
        for tab in ["Names", "Members", "Songs", "Community"] {
            let button = app.buttons[tab].firstMatch
            guard button.exists else { XCTFail("\(tab) が無い"); continue }
            // 前のタブを下まで見たあとは見出しの下に隠れて押せないことがある
            for _ in 0..<4 where !button.isHittable { app.swipeDown() }
            guard button.isHittable else { continue }
            button.tap()
            sweep("ユニットの詳細 \(tab)", swipes: tab == "Songs" ? 1 : 3)
        }
    }

    func testRecords1() { tourHub(["記録", "Records"], Array(Self.records[0..<4])) }
    func testRecords2() { tourHub(["記録", "Records"], Array(Self.records[4..<7])) }
    func testRecords3() { tourHub(["記録", "Records"], Array(Self.records[7..<10])) }
    func testResearch1() { tourHub(["しらべる", "Explore"], Array(Self.research[0..<3])) }
    func testResearch2() { tourHub(["しらべる", "Explore"], Array(Self.research[3..<6])) }

    // MARK: - 道具

    private func openTab(_ index: Int) -> String? {
        let tab = app.tabBars.firstMatch.buttons.element(boundBy: index)
        guard tab.waitForExistence(timeout: 5), tab.isHittable else {
            XCTFail("\(index + 1) 番目のタブを押せない")
            return nil
        }
        let name = tab.label
        tab.tap()
        Thread.sleep(forTimeInterval: 2)
        return name
    }

    /// 数を続けて読むボタン (「記録、参加 3」) も見つける。
    private func button(_ names: [String]) -> XCUIElement {
        let parts = names.flatMap { name in
            [NSPredicate(format: "label == %@", name), NSPredicate(format: "label ENDSWITH %@", "、\(name)"),
             NSPredicate(format: "label ENDSWITH %@", ", \(name)"),
             NSPredicate(format: "label BEGINSWITH %@", "\(name),"), NSPredicate(format: "label BEGINSWITH %@", "\(name)、")]
        }
        return app.buttons.matching(NSCompoundPredicate(orPredicateWithSubpredicates: parts)).firstMatch
    }

    private func tourHub(_ hub: [String], _ names: [[String]]) {
        for (index, name) in names.enumerated() where launchToTabs() {
            guard openTab(4) != nil else { continue }
            let menu = app.buttons.matching(NSPredicate(
                format: "label IN %@ OR label BEGINSWITH %@ OR label BEGINSWITH %@", ["メニュー", "Menu"], "メニュー (", "Menu (")).firstMatch
            guard menu.waitForExistence(timeout: 5), menu.isHittable else { XCTFail("横メニューを開けない"); continue }
            menu.tap()
            Thread.sleep(forTimeInterval: 1)
            if index == 0 { collect("横メニュー") }
            let hubButton = button(hub)
            guard hubButton.waitForExistence(timeout: 5), hubButton.isHittable else { XCTFail("\(hub[0]) が無い"); continue }
            hubButton.tap()
            Thread.sleep(forTimeInterval: 2)
            if index == 0 { sweep(hub[0], swipes: 2) }
            let target = button(name)
            var tries = 0
            while !(target.exists && target.isHittable) && tries < 5 {
                if tries < 2 { app.swipeDown() } else { app.swipeUp() }
                tries += 1
            }
            guard target.exists, target.isHittable else { XCTFail("\(hub[0]) › \(name[0]) が無い"); continue }
            target.tap()
            Thread.sleep(forTimeInterval: 2)
            sweep("\(hub[0]) › \(name[0])", swipes: 3)
        }
    }

    private func sweep(_ screen: String, swipes: Int) {
        collect(screen)
        for _ in 0..<swipes {
            app.swipeUp()
            collect(screen)
        }
    }

    /// 見えている範囲の日本語を集める。1 つずつ問い合わせると長い一覧で接続が切れるので、木を 1 回で取る。
    private func collect(_ screen: String) {
        Thread.sleep(forTimeInterval: 1)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "en \(screen)"
        shot.lifetime = .keepAlways
        add(shot)
        guard let root = try? app.snapshot() else {
            print("LANG-LEFT-SKIP\t\(screen)")
            return
        }
        print("LANG-SEEN\t\(screen)")
        visit(root, bounds: root.frame, screen: screen)
    }

    private func visit(_ node: XCUIElementSnapshot, bounds: CGRect, screen: String) {
        let children = node.children
        let hasTextBelow = children.contains { !$0.label.isEmpty }
        if !hasTextBelow, node.frame.intersects(bounds) {
            for text in [node.label, node.placeholderValue ?? ""] where text.range(of: "[ぁ-ゖァ-ヺ一-鿿]", options: .regularExpression) != nil {
                let line = text.split(whereSeparator: \.isNewline).joined(separator: " ")
                if seen.insert("\(screen)\t\(line)").inserted { print("LANG-LEFT\t\(screen)\t\(line)") }
            }
        }
        for child in children { visit(child, bounds: bounds, screen: screen) }
    }
}
