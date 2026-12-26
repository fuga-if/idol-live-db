import XCTest

/// 画面の待ちを実機で測る (docs/perf/SCREEN-SPEED.md)。`PERF_MEASURE` 付きの Release ビルドで回す。
///
/// 時間はアプリの中の `PerfProbe` が Caches/perf.jsonl に残す。ここは画面を操作するだけ
/// (UI テスト側の時計には、要素を探す時間が混ざるため使わない)。送りの引っかかりだけ XCTest の指標で取る。
/// **投稿・投票・記録・ガチャ・購入のボタンは押さない。** 一覧の行はスワイプしない (参加の登録が出る)。
///
///     xcodebuild test … -only-testing:ImasLiveDBUITests/PerfMeasureUITests TEST_RUNNER_PERF_RUN=online
@MainActor
final class PerfMeasureUITests: XCTestCase {
    private let app = XCUIApplication()
    private var env: [String: String] { ProcessInfo.processInfo.environment }
    private var rounds: Int { Int(env["PERF_ROUNDS"] ?? "") ?? 5 }
    private static let tabs = ["スケジュール", "ライブ", "楽曲", "アイドル", "Pデスク"]

    override func setUp() async throws {
        try XCTSkipIf(env["PERF_RUN"] == nil, "計測のときだけ回す (PERF_RUN を渡す)")
        continueAfterFailure = false
    }

    private func pause(_ seconds: TimeInterval) { Thread.sleep(forTimeInterval: seconds) }

    /// 落とした状態から起動する。`scene` は記録に付ける名前。
    private func launch(_ scene: String, round: Int = 0, settle: TimeInterval = 8) {
        app.terminate()
        pause(1)
        app.launchEnvironment["PERF_RUN"] = "\(env["PERF_RUN"] ?? "").\(scene).\(round)"
        if let sample = env["PERF_SAMPLE"] { app.launchEnvironment["PERF_SAMPLE"] = sample }
        app.launch()
        pause(settle)
    }

    private func tab(_ name: String, wait: TimeInterval = 4) {
        let button = app.tabBars.firstMatch.buttons[name]
        XCTAssertTrue(button.waitForExistence(timeout: 10), "タブ「\(name)」が無い")
        button.tap()
        pause(wait)
    }

    private func tap(x: CGFloat, y: CGFloat, wait: TimeInterval) {
        app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)).tap()
        pause(wait)
    }

    private func snap(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    // 1. 起動 (落とした状態から)
    func test01Launch() {
        for i in 0..<rounds + 1 { launch("launch", round: i, settle: 6) }
        snap("launch")
    }

    // 2. 起動 (裏から戻る)
    func test02Resume() {
        launch("resume")
        for _ in 0..<rounds + 1 {
            XCUIDevice.shared.press(.home)
            pause(4)
            app.activate()
            pause(4)
        }
    }

    // 3・4. タブの初回と 2 回目
    func test03Tabs() {
        for i in 0..<rounds {
            launch("tabs", round: i)
            for name in Self.tabs.dropFirst() { tab(name) }
            for name in Self.tabs { tab(name) }
        }
        snap("tabs")
    }

    // 5. 楽曲の検索に 1 文字ずつ入れる
    func test05Search() {
        launch("search")
        tab("楽曲")
        openSearch()
        for _ in 0..<rounds {
            for ch in ["お", "願", "い", "シ"] {
                app.typeText(ch)
                pause(1.2)
            }
            for _ in 0..<4 {
                app.typeText(XCUIKeyboardKey.delete.rawValue)
                pause(0.8)
            }
        }
        snap("search")
        app.buttons["キャンセル"].firstMatch.tap()
        pause(1)
        // 検索を決めてから一覧が変わるまで。
        for word in ["お願い", "ステラ", "2024年", "しぶりん", "バラード"].prefix(rounds) {
            openSearch()
            app.typeText(word)
            pause(1)
            app.typeText("\n")
            pause(3)
            app.buttons["入力を消す"].firstMatch.tap()
            pause(2)
        }
    }

    private func openSearch() {
        let field = app.navigationBars.textFields.firstMatch
        if field.waitForExistence(timeout: 3) { field.tap() } else { tap(x: 0.45, y: 0.09, wait: 0) }
        pause(1.5)
    }

    // 6. 楽曲の絞り込みを付ける・外す (曲の種類の札。画面を閉じれば消える条件だけを使う)
    func test06Filter() {
        launch("filter")
        tab("楽曲")
        for i in 0..<rounds {
            openFilter()
            if i == 0 { snap("filter sheet") }
            app.buttons.matching(NSPredicate(format: "label == %@", "ソロ")).firstMatch.tap()
            app.buttons["適用"].firstMatch.tap()
            pause(3)
            if i == 0 { snap("filter on") }
            openFilter()
            // 「リセット」はシートの下の方にあり、開いた時点では画面に無い。曲の種類を「すべて」に戻せば同じ。
            app.buttons.matching(NSPredicate(format: "label == %@", "すべて")).firstMatch.tap()
            app.buttons["適用"].firstMatch.tap()
            pause(3)
        }
    }

    private func openFilter() {
        app.navigationBars.buttons.matching(NSPredicate(format: "label CONTAINS %@", "絞り込")).firstMatch.tap()
        pause(1.5)
    }

    // 7. 一覧を速く送る
    func test07ScrollSongs() { scroll("楽曲") }
    func test07ScrollEvents() { scroll("ライブ") }
    func test07ScrollIdols() { scroll("アイドル") }

    private func scroll(_ name: String) {
        launch("scroll")
        tab(name)
        snap("scroll \(name) before")
        fling()
        drag(from: 0.78, to: 0.22)
        pause(1)
        snap("scroll \(name) after")
    }

    /// 上へ送り、下へ戻す。最初の 1 回は XCTest が捨てる (`measure` は rounds + 1 回走る)。
    private func fling() {
        let options = XCTMeasureOptions()
        options.iterationCount = rounds
        options.invocationOptions = [.manuallyStop]
        measure(metrics: [XCTOSSignpostMetric.scrollingAndDecelerationMetric], options: options) {
            drag(from: 0.78, to: 0.22)
            stopMeasuring()
            drag(from: 0.3, to: 0.8)
            pause(1)
        }
    }

    /// 画面の右寄りの縦の線を速く払う (要素を探さない)。
    private func drag(from: CGFloat, to: CGFloat) {
        let a = app.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: from))
        let b = app.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: to))
        a.press(forDuration: 0.01, thenDragTo: b, withVelocity: .init(4000), thenHoldForDuration: 0)
    }

    // 8. 詳細を開く
    func test08SongDetail() { details("楽曲", scene: "song", y: 0.5) }
    func test08IdolDetail() { details("アイドル", scene: "idol", y: 0.5) }
    func test08ShowDetail() { details("ライブ", scene: "event", y: 0.6) }

    private func details(_ name: String, scene: String, y: CGFloat) {
        for i in 0..<rounds {
            launch("detail-\(scene)", round: i)
            tab(name)
            tap(x: 0.4, y: y, wait: 5)
            if i == 0 { snap("detail \(scene)") }
        }
    }

    // 9. セトリが長い公演 (出演者 59 人・60 曲)
    func test09LongSetlist() {
        launch("setlist")
        app.open(URL(string: "imaslivedb://shows/sh_L1210")!)
        pause(6)
        snap("long setlist")
        fling()
        snap("long setlist end")
    }

    // 10. 記録・しらべる
    func test10Records() { hub("記録", ["参加ライブ", "回収"]) }
    func test10Research() { hub("しらべる", ["統計", "年表"]) }

    private func hub(_ hub: String, _ names: [String]) {
        for name in names {
            for i in 0..<rounds {
                launch("hub", round: i, settle: 6)
                tab("Pデスク", wait: 2)
                app.buttons.matching(NSPredicate(format: "label == %@ OR label BEGINSWITH %@", "メニュー", "メニュー ("))
                    .firstMatch.tap()
                pause(1)
                app.buttons.matching(NSPredicate(format: "label == %@ OR label BEGINSWITH %@ OR label BEGINSWITH %@",
                                                 hub, "\(hub)、", "\(hub),")).firstMatch.tap()
                pause(2)
                app.buttons.matching(NSPredicate(
                    format: "label == %@ OR label ENDSWITH %@ OR label BEGINSWITH %@ OR label BEGINSWITH %@",
                    name, "、\(name)", "\(name),", "\(name)、")).firstMatch.tap()
                pause(4)
                if i == 0 { snap("\(hub) \(name)") }
            }
        }
    }

    // 機内モードの入り切り。通信を待つ時間と端末の中の時間を分けるため (名前で 1 つずつ呼ぶ。終わったら必ず Off)。
    func testAirplaneOn() throws { try setAirplane(true) }
    func testAirplaneOff() throws { try setAirplane(false) }

    private func setAirplane(_ on: Bool) throws {
        try XCTSkipIf(env["PERF_AIRPLANE"] == nil, "機内モードを切り替えるときだけ回す")
        let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCUIDevice.shared.press(.home)
        pause(2)
        board.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0))
            .press(forDuration: 0.01, thenDragTo: board.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.6)),
                   withVelocity: .init(1500), thenHoldForDuration: 0)
        pause(2)
        let control = board.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@ OR identifier CONTAINS[c] %@", "機内モード", "airplane")).firstMatch
        XCTAssertTrue(control.waitForExistence(timeout: 5), "機内モードのボタンが無い")
        func isOn() -> Bool { ["1", "オン", "on"].contains("\(control.value ?? "")".lowercased()) }
        print("PERF airplane before=\(String(describing: control.value))")
        XCTAssertGreaterThan(control.frame.minY, 0, "コントロールセンターが開いていない")
        if isOn() != on {
            control.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            pause(3)
        }
        print("PERF airplane after=\(String(describing: control.value))")
        snap("airplane \(on)")
        XCTAssertEqual(isOn(), on)
        XCUIDevice.shared.press(.home)
        pause(1)
    }
}
