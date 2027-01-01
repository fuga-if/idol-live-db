import XCTest

/// 画面を巡回して、崩れの検知 (`ImasLayoutAudit`、規則は imas-core `layout_audit.rs`) の報告が
/// 0 件であることを確かめる。
///
/// アプリを `LAYOUT_AUDIT=1` で起動すると、`ImasPage` の画面は崩れ (面のくっつき・重なり・はみ出し・
/// 数の格子の取り残しと段の背丈ずれ) を伏せた文字 `imas.layoutAudit` の値に並べる。ここでは
/// タブ・一覧の先頭の行の詳細・横メニューの「記録」「しらべる」から行ける画面を開き、下まで送りながらその値を集める。
/// 行き先ごとにアプリを起動し直す (前の画面の状態やシートの閉じ損ねを持ち越さない)。
///
/// 落ちたら失敗文に「どの画面の・どの面が・どう崩れたか」が並ぶ。シミュレータで同じ環境変数を付けて
/// 起動すると、崩れた面が赤枠で囲まれる。
///
/// 検知を持つのは `ImasPage` で組んだ画面だけ (OS の List の画面は対象外)。検知の無い画面は
/// ログに「検知なしの画面」と出して飛ばす。そこで確かめているのは、落ちずに開けることだけ。
/// `audited` の画面から検知が消えたときは落とす (何も見ないまま緑にしない)。
@MainActor
final class LayoutAuditUITests: XCTestCase {
    private var app: XCUIApplication!

    /// タブの順。並べ替えた利用者でも、名前で押すので順は問わない。
    private static let tabs = ["スケジュール", "ライブ", "楽曲", "アイドル", "Pデスク"]

    /// 横メニューの区分 (左上の自分のアイコンから開く) と、そこから行ける画面。押しても外へ飛んだり
    /// 何かを送ったりしないものだけ。P デスクのタブはお知らせの流れになり、記録・しらべるの入口は横メニューへ移った。
    /// 1 つのテストは 10 分まで。行き先ごとに起動し直すので 1 か所に手元で約 30 秒、CI の遅い回は
    /// 2 分かかる (2026-12-15、記録の 10 か所を 1 テストで回して 6 か所目で 10 分を超えた)。
    /// 1 テスト 3〜4 か所に分ける。行き先を足すときも 4 か所を超えたら組を増やす。
    private static let recordsDestinations = [
        ["参加ライブ", "予想", "お気に入り", "投稿"],
        ["投票", "回収", "習熟度"],
        ["収支", "名刺入れ", "プレイリスト"],
    ]
    private static let researchDestinations = [
        ["用語辞典", "統計", "年表"],
        ["タグ", "コールガイド", "歌詞の投稿状況"],
    ]

    /// 検知を持っているはずの画面。`ImasPage` で組んだ画面を巡回に足したら、ここにも足す。
    private static let audited: Set<String> = [
        "Pデスク", "記録 › 投稿", "しらべる › 統計", "しらべる › コールガイド", "しらべる › 歌詞の投稿状況",
    ]

    override func setUp() async throws {
        continueAfterFailure = true
    }

    private func launch() {
        app = XCUIApplication()
        app.launchEnvironment["SCREENSHOT_MODE"] = "1"
        app.launchEnvironment["LAYOUT_AUDIT"] = "1"
        app.launchEnvironment["FAKE_FEEDBACK"] = "1"
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20), "タブバーが出ない")
    }

    func testTabs() {
        var found: [String] = []
        for name in Self.tabs {
            launch()
            guard selectTab(name) else { continue }
            found += sweep(screen: name)
        }
        XCTAssertTrue(found.isEmpty, "崩れが \(found.count) 件:\n\(found.joined(separator: "\n"))")
    }

    func testFirstRowDetails() {
        var found: [String] = []
        for name in ["スケジュール", "ライブ", "楽曲", "アイドル"] {
            launch()
            guard selectTab(name) else { continue }
            let cell = app.cells.firstMatch
            guard cell.waitForExistence(timeout: 3), cell.isHittable else { continue }
            cell.tap()
            found += sweep(screen: "\(name) › 先頭の行", maxSwipes: 8)
        }
        XCTAssertTrue(found.isEmpty, "崩れが \(found.count) 件:\n\(found.joined(separator: "\n"))")
    }

    func testRecordsDestinations1() {
        auditMenuDestinations(hub: "記録", names: Self.recordsDestinations[0])
    }

    func testRecordsDestinations2() {
        auditMenuDestinations(hub: "記録", names: Self.recordsDestinations[1])
    }

    func testRecordsDestinations3() {
        auditMenuDestinations(hub: "記録", names: Self.recordsDestinations[2])
    }

    func testResearchDestinations1() {
        auditMenuDestinations(hub: "しらべる", names: Self.researchDestinations[0])
    }

    func testResearchDestinations2() {
        auditMenuDestinations(hub: "しらべる", names: Self.researchDestinations[1])
    }

    private func auditMenuDestinations(hub: String, names: [String]) {
        var found: [String] = []
        var missing: [String] = []
        do {
            for name in names {
                launch()
                guard openMenuHub(hub) else {
                    missing.append("\(hub)")
                    continue
                }
                // 数のタイルは「0、参加ライブ」のように数と名前を続けて読み、行は「プレイリスト、説明」と
                // 名前から読む。名前で区切られるものだけを取る
                // (「投稿」で「歌詞の投稿状況」を押さないよう、含むでなく端で見る)。
                let target = app.buttons
                    .matching(NSPredicate(format: "label == %@ OR label ENDSWITH %@ OR label BEGINSWITH %@ OR label BEGINSWITH %@",
                                          name, "、\(name)", "\(name),", "\(name)、")).firstMatch
                // 区分の画面はメニューが閉じてから少し遅れて出る。出る前に送ると、出た後の画面を
                // 下まで送り切って上の段の行き先を押せなくなるので、行き先が出るまで待ってから送る。
                _ = target.waitForExistence(timeout: 5)
                var tries = 0
                while !(target.exists && target.isHittable) && tries < 4 {
                    app.swipeUp(velocity: .fast)
                    tries += 1
                }
                guard target.exists, target.isHittable else {
                    print("LAYOUT-AUDIT 見つからない行き先: \(hub) › \(name)")
                    missing.append("\(hub) › \(name)")
                    continue
                }
                target.tap()
                found += sweep(screen: "\(hub) › \(name)", maxSwipes: 8)
            }
        }
        // 行き先が見つからないのは、画面の作りが変わってこの巡回が古くなったしるし (黙って何も見ずに通さない)。
        XCTAssertTrue(missing.isEmpty, "見つからない行き先が \(missing.count) 件 (巡回の行き先を直す):\n\(missing.joined(separator: "\n"))")
        XCTAssertTrue(found.isEmpty, "崩れが \(found.count) 件:\n\(found.joined(separator: "\n"))")
    }

    // MARK: - 道具

    /// いま前に出ているページの伏せた文字。全要素を総なめすると、数千行の一覧の画面で
    /// アプリとの接続が切れるので、最初の 1 つで止める。
    private var probe: XCUIElement {
        app.staticTexts.matching(identifier: "imas.layoutAudit").firstMatch
    }

    /// 上から下まで送りながら、見えている範囲の崩れを集める (「画面 — 崩れの説明」、重ねない)。
    private func sweep(screen: String, maxSwipes: Int = 14) -> [String] {
        guard probe.waitForExistence(timeout: 5) else {
            print("LAYOUT-AUDIT 検知なしの画面: \(screen)")
            XCTAssertFalse(Self.audited.contains(screen), "「\(screen)」から崩れの検知が消えた。何も確かめていない")
            return []
        }
        print("LAYOUT-AUDIT 見た画面: \(screen)")
        var found: [String] = []
        func collect() {
            // 判定は報告が落ち着いてから 0.3 秒後に走る。
            Thread.sleep(forTimeInterval: 0.6)
            guard probe.exists, let value = probe.value as? String, !value.isEmpty else { return }
            for line in value.split(separator: "\n") {
                let entry = "\(screen) — \(line)"
                if !found.contains(entry) { found.append(entry) }
            }
        }
        collect()
        // 下まで来たら送るのをやめる。遅れて読み込む画面を途中で切らないよう、2 回続けて動かなかったときだけ。
        var last = visiblePixels()
        var still = 0
        var swipes = 0
        while swipes < maxSwipes, still < 2 {
            app.swipeUp(velocity: .slow)
            swipes += 1
            collect()
            let now = visiblePixels()
            still = (now != nil && now == last) ? still + 1 : 0
            last = now
        }
        print("LAYOUT-AUDIT 送った回数: \(screen) \(swipes)/\(maxSwipes)")
        return found
    }

    /// 画面が動いたかを比べるための画素。時計 (上端) とスクロールバー (右端) は、送らなくても変わるので除く。
    /// 動く絵がある画面では毎回違う値になり、上限まで送る (見落とす側には倒れない)。
    private func visiblePixels() -> Data? {
        guard let image = XCUIScreen.main.screenshot().image.cgImage else { return nil }
        let top = image.height / 12
        let right = image.width / 24
        let area = CGRect(x: 0, y: top, width: image.width - right, height: image.height - top)
        guard let cropped = image.cropping(to: area) else { return nil }
        return UIImage(cgImage: cropped).pngData()
    }

    /// タブを開く。下へ送るとタブバーが畳まれて押せなくなる (iOS 26) ので、押せるまで上へ戻してから押す。
    /// 左上の自分のアイコンから横メニューを開き、区分 (「記録」など) を押す。
    private func openMenuHub(_ hub: String) -> Bool {
        // 入口のアイコンはタブのルートの左上にある。P デスクのタブで開く。
        guard selectTab("Pデスク") else { return false }
        // 読み上げは「メニュー」(ログイン中は「メニュー (名前)」)。閉じた横メニューの「メニューを閉じる」は除く。
        let menu = app.buttons
            .matching(NSPredicate(format: "label == %@ OR label BEGINSWITH %@", "メニュー", "メニュー (")).firstMatch
        guard menu.waitForExistence(timeout: 5), menu.isHittable else {
            let labels = app.buttons.allElementsBoundByIndex.prefix(30).map(\.label)
            print("LAYOUT-AUDIT 見えているボタン: \(labels)")
            XCTFail("横メニューの入口 (左上の自分のアイコン) を押せない")
            return false
        }
        menu.tap()
        // 区分の行は「記録、参加 3」のように数を続けて読むことがある。
        let item = app.buttons
            .matching(NSPredicate(format: "label == %@ OR label BEGINSWITH %@ OR label BEGINSWITH %@", hub, "\(hub)、", "\(hub),"))
            .firstMatch
        guard item.waitForExistence(timeout: 5), item.isHittable else {
            XCTFail("横メニューの「\(hub)」を押せない")
            return false
        }
        item.tap()
        // 横メニューは閉じてから 0.2 秒ほど置いて区分の画面 (シート) を出す。画面の題が出るまで待つ。
        guard app.navigationBars[hub].waitForExistence(timeout: 8)
                || app.navigationBars.staticTexts[hub].waitForExistence(timeout: 2) else {
            XCTFail("横メニューの「\(hub)」を押しても画面が出ない")
            return false
        }
        return true
    }

    private func selectTab(_ name: String) -> Bool {
        let tab = app.tabBars.firstMatch.buttons[name]
        for _ in 0..<5 where !(tab.exists && tab.isHittable) {
            app.swipeDown(velocity: .fast)
        }
        guard tab.waitForExistence(timeout: 5), tab.isHittable else {
            XCTFail("タブ「\(name)」を押せない")
            return false
        }
        tab.tap()
        if !tab.isSelected { tab.tap() }
        return true
    }
}
