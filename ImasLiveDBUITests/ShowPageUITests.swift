import XCTest

/// 公演の画面 (公演とセトリを 1 つにまとめた画面) を開き、タブが 4 つ出て切り替わることを確かめる。
///
/// 画面は DEBUG のハーネス (`SHOW_PAGE_PREVIEW`) で直接開く。**記録は書かない** (座席を聞くシートは開いて
/// 閉じるだけ) ので、実機の自分のデータのままでも回せる。各タブの画面を添付に残す。
///
///     xcodebuild test -scheme ImasLiveDB -only-testing:ImasLiveDBUITests/ShowPageUITests \
///       -destination 'id=<端末>' TEST_RUNNER_SHOW_PAGE_TARGET=event:<ライブ id>
@MainActor
final class ShowPageUITests: XCTestCase {
    /// 既定で開くライブ (2 日ある・セトリが入っている・ツアーの 1 公演)。
    private static let defaultTarget = "event:ev_学園アイドルマスター_live_tour_-標-_kアリーナ横浜公演_final"

    override func setUp() async throws {
        continueAfterFailure = true
    }

    private func launch(target: String, display: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        // 表示の切り替えは起動のときだけ指定する (保存してある設定は書き換えない)。
        if let display { app.launchEnvironment["SHOW_PAGE_DISPLAY"] = display }
        // SCREENSHOT_MODE は付けない (アイドル一覧の表示の設定を書き換えるので、実機の自分の設定が変わる)。
        // 起動時のシートは SHOW_PAGE_PREVIEW が止める。
        app.launchEnvironment["FAKE_FEEDBACK"] = "1"
        app.launchEnvironment["SHOW_PAGE_PREVIEW"] = target
        app.launch()
        return app
    }

    private func snap(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// 読み込みと動きが落ち着くのを待つ。
    private func settle(_ seconds: TimeInterval = 1.5) {
        Thread.sleep(forTimeInterval: seconds)
    }

    func testFourTabsOfAPastShow() {
        let target = ProcessInfo.processInfo.environment["SHOW_PAGE_TARGET"] ?? Self.defaultTarget
        let app = launch(target: target)

        XCTAssertTrue(app.buttons["セットリスト"].waitForExistence(timeout: 30), "セットリストのタブが出ない")
        settle(3)
        snap("1 セットリスト")

        for (index, name) in ["出演", "公演情報", "参加レポ"].enumerated() {
            let tab = app.buttons[name]
            XCTAssertTrue(tab.exists, "\(name) のタブが出ない")
            tab.tap()
            settle(2.5)
            snap("\(index + 2) \(name)")
        }

        // 記録する前なら、座席を聞くシートを開いて閉じる (記録はしない)。
        let venue = app.buttons["会場で見た"]
        if venue.exists, venue.isHittable {
            venue.tap()
            XCTAssertTrue(app.buttons["記録する"].waitForExistence(timeout: 5), "座席を聞くシートが出ない")
            settle()
            snap("5 座席を聞く")
            app.buttons["キャンセル"].tap()
            settle()
        }

        // 日を替えても同じタブのまま。
        let day2 = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "DAY2")).firstMatch
        if day2.exists, day2.isHittable {
            day2.tap()
            settle(2.5)
            XCTAssertTrue(app.buttons["参加レポ"].isSelected, "日を替えたらタブが変わった")
            snap("6 DAY2 の参加レポ")
            app.buttons["セットリスト"].tap()
            settle(2.5)
            snap("7 DAY2 のセットリスト")
        }
    }

    /// 参加を付けた公演の参加レポ (見た記録・回収の 1 行・折ったサイリウム)。参加した公演が無ければ飛ばす。
    func testReportOfAnAttendedShow() throws {
        let app = launch(target: "attended")
        guard app.buttons["参加レポ"].waitForExistence(timeout: 30) else {
            throw XCTSkip("参加を付けた開催済みの公演が無い")
        }
        app.buttons["参加レポ"].tap()
        settle(3)
        XCTAssertTrue(app.buttons["変更"].exists, "見た記録の行が出ない")
        snap("8 参加レポ (記録したあと)")
        app.swipeUp()
        settle()
        snap("9 参加レポ (記録したあと・続き)")
    }

    /// 詳細表示の行と、1 曲ずつ振り返る画面 (開く・次の曲へ・戻る)。Good も折った本数も押さない (記録を書かない)。
    func testDetailRowsAndSongPager() {
        let target = ProcessInfo.processInfo.environment["SHOW_PAGE_TARGET"] ?? Self.defaultTarget
        let app = launch(target: target, display: "detailed")

        let enter = app.buttons["1曲ずつ見る"]
        XCTAssertTrue(enter.waitForExistence(timeout: 30), "「1曲ずつ見る」が出ない")
        settle(3)
        snap("10 詳細表示の行")

        enter.tap()
        let first = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "1曲目 / ")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 5), "1 曲目から開かない")
        settle(2)
        snap("11 1曲ずつ (1曲目)")

        let next = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "次の曲")).firstMatch
        XCTAssertTrue(next.exists, "次の曲が出ない")
        next.tap()
        let second = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "2曲目 / ")).firstMatch
        XCTAssertTrue(second.waitForExistence(timeout: 5), "次の曲へ進まない")
        settle(2)
        snap("12 1曲ずつ (2曲目)")

        app.swipeLeft()
        let third = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "3曲目 / ")).firstMatch
        XCTAssertTrue(third.waitForExistence(timeout: 5), "横にめくれない")
        settle(2)
        snap("13 1曲ずつ (3曲目)")

        app.buttons["セトリ"].tap()
        XCTAssertTrue(enter.waitForExistence(timeout: 5), "セトリに戻らない")
        settle(2)
        snap("14 セトリに戻ったところ")
    }
}
