import XCTest

/// 投票したら票数が見えるお題の画面を、見本のお題で開いて撮る (この枝だけ。本番 API には触らない)。
@MainActor
final class PollRevealTourUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws { continueAfterFailure = true }

    private func launch(_ mode: String, lang: String = "ja", region: String = "ja_JP", extra: [String: String] = [:], args: [String] = []) {
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(lang))", "-AppleLocale", region] + args
        app.launchEnvironment = ["SCREENSHOT_MODE": "1", "FAKE_FEEDBACK": "1", "POLL_PREVIEW": mode,
                                 "POLL_PREVIEW_AUTOLATER": "1"].merging(extra) { _, new in new }
        app.launch()
        Thread.sleep(forTimeInterval: 9)
    }

    private func snap(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
        dump(name)
    }

    /// 画面に見えている部品の、読み上げの言葉と枠をログに書く。文字と押せる物が重なっていれば OVERLAP。
    private func dump(_ name: String) {
        guard let root = try? app.snapshot() else { print("TOUR|\(name)|snapshot failed"); return }
        let screen = root.frame
        var leaves: [(String, String, CGRect)] = []
        func walk(_ e: XCUIElementSnapshot) {
            let kind: String? = switch e.elementType {
            case .staticText: "text"
            case .button: "button"
            case .image: "image"
            case .textField, .textView: "field"
            default: nil
            }
            if let kind, !e.frame.isEmpty, e.frame.intersects(screen) {
                leaves.append((kind, e.label.isEmpty ? e.identifier : e.label, e.frame))
            }
            // ボタンの中の文字はボタンと同じ物なので、中は見ない。
            if e.elementType != .button { e.children.forEach(walk) }
        }
        walk(root)
        for (k, l, f) in leaves {
            print("TOUR|\(name)|\(k)|\(l.replacingOccurrences(of: "\n", with: " "))|\(Int(f.minX)),\(Int(f.minY)),\(Int(f.width))x\(Int(f.height))")
        }
        for i in leaves.indices {
            for j in leaves.indices where j > i {
                let r = leaves[i].2.intersection(leaves[j].2)
                if r.width > 3, r.height > 3, leaves[i].0 != "image", leaves[j].0 != "image" {
                    print("TOUR|\(name)|OVERLAP|\(leaves[i].1) × \(leaves[j].1)|\(Int(r.width))x\(Int(r.height))")
                }
            }
        }
    }

    private func button(_ labels: [String]) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label IN %@", labels)).firstMatch
    }

    private func tap(_ e: XCUIElement) {
        guard e.waitForExistence(timeout: 5) else { XCTFail("見つからない \(e)"); print(app.debugDescription); return }
        if e.isHittable { e.tap() } else { e.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap() }
        Thread.sleep(forTimeInterval: 2.5)
    }

    func test1Create() {
        launch("create")
        snap("create-1 top")
        let after = button(["投票したあと"])
        for _ in 0..<6 where !(after.exists && after.isHittable) { app.swipeUp(); Thread.sleep(forTimeInterval: 0.8) }
        XCTAssertTrue(after.isSelected, "はじめは「投票したあと」")
        snap("create-2 after-vote")
        tap(button(["いつでも"])); snap("create-3 always")
        tap(button(["締切のあと"])); snap("create-4 after-close")
    }

    func test2Reveal() {
        launch("reveal")
        snap("reveal-1 voted")
        app.swipeUp(); Thread.sleep(forTimeInterval: 1.5); snap("reveal-2 voted scrolled")
        app.swipeDown(); Thread.sleep(forTimeInterval: 1.5)
        tap(button(["投票済み", "投票を取消", "取消"]))
        XCTAssertEqual(app.keyboards.count, 0, "キーボードが出た")
        snap("reveal-3 undone")
        tap(button(["投票", "投票する"]))
        Thread.sleep(forTimeInterval: 3)
        XCTAssertEqual(app.keyboards.count, 0, "キーボードが出た")
        snap("reveal-4 voted again")
    }

    func test3Active() {
        launch("active"); snap("active-1")
        app.swipeUp(); Thread.sleep(forTimeInterval: 1.5); snap("active-2")
        app.swipeUp(); Thread.sleep(forTimeInterval: 1.5); snap("active-3")
    }

    func test4Live() {
        launch("live"); snap("live-1")
        app.swipeUp(); Thread.sleep(forTimeInterval: 1.5); snap("live-2")
    }

    func test5Languages() {
        for (lang, region) in [("en", "en_US"), ("ko", "ko_KR")] {
            launch("reveal", lang: lang, region: region); snap("\(lang) reveal")
            launch("create", lang: lang, region: region)
            let after = button(["After you vote", "After voting", "투표한 뒤", "투표한 후", "투표 후"])
            for _ in 0..<9 where !(after.exists && after.isHittable) { app.swipeUp(); Thread.sleep(forTimeInterval: 0.8) }
            snap("\(lang) create")
        }
    }

    func test6LargeText() {
        let big = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityM"]
        launch("reveal", args: big); snap("large reveal")
        launch("create", args: big)
        let after = button(["投票したあと"])
        for _ in 0..<16 where !(after.exists && after.isHittable) { app.swipeUp(); Thread.sleep(forTimeInterval: 0.8) }
        snap("large create")
    }
}
