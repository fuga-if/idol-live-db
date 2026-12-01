import XCTest

/// 画面を巡回して、崩れの検知 (`ImasLayoutAudit`、規則は imas-core `layout_audit.rs`) の報告が
/// 0 件であることを確かめる。
///
/// アプリを `LAYOUT_AUDIT=1` で起動すると、`ImasPage` の画面は崩れ (面のくっつき・重なり・はみ出し・
/// 数の格子の取り残しと段の背丈ずれ) を伏せた文字 `imas.layoutAudit` の値に並べる。ここでは
/// タブ・一覧の先頭の行の詳細・プロデュースから行ける画面を開き、下まで送りながらその値を集める。
/// 行き先ごとにアプリを起動し直す (前の画面の状態やシートの閉じ損ねを持ち越さない)。
///
/// 落ちたら失敗文に「どの画面の・どの面が・どう崩れたか」が並ぶ。シミュレータで同じ環境変数を付けて
/// 起動すると、崩れた面が赤枠で囲まれる。
///
/// 検知を持つのは `ImasPage` で組んだ画面だけ (OS の List の画面は対象外)。検知の無い画面は
/// ログに「検知なしの画面」と出して飛ばす。
@MainActor
final class LayoutAuditUITests: XCTestCase {
    private var app: XCUIApplication!

    /// タブの順。並べ替えた利用者でも、名前で押すので順は問わない。
    private static let tabs = ["スケジュール", "ライブ", "楽曲", "アイドル", "プロデュース"]

    /// プロデュースの記録と入口から行ける画面。押しても外へ飛んだり何かを送ったりしないものだけ。
    private static let produceDestinations = [
        "参加ライブ", "予想", "お気に入り", "投稿", "投票", "回収", "習熟度", "収支", "名刺入れ",
        "プレイリスト", "用語辞典", "統計", "年表", "タグ", "コールガイド", "歌詞の投稿状況", "ほかのお題",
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

    func testProduceDestinations() {
        var found: [String] = []
        for name in Self.produceDestinations {
            launch()
            guard selectTab("プロデュース") else { continue }
            // 数のタイルは「0、参加ライブ」のように数と名前を続けて読む。名前で終わるものだけを取る
            // (「投稿」で「歌詞の投稿状況」を押さないよう、含むでなく終わるで見る)。
            let target = app.buttons
                .matching(NSPredicate(format: "label == %@ OR label ENDSWITH %@", name, "、\(name)")).firstMatch
            var tries = 0
            while !(target.exists && target.isHittable) && tries < 10 {
                app.swipeUp(velocity: .fast)
                tries += 1
            }
            guard target.exists, target.isHittable else {
                print("LAYOUT-AUDIT 見つからない行き先: \(name)")
                continue
            }
            target.tap()
            found += sweep(screen: "プロデュース › \(name)", maxSwipes: 8)
        }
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
        for _ in 0..<maxSwipes {
            app.swipeUp(velocity: .slow)
            collect()
        }
        return found
    }

    /// タブを開く。下へ送るとタブバーが畳まれて押せなくなる (iOS 26) ので、押せるまで上へ戻してから押す。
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
