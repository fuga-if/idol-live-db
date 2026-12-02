import SwiftUI
import UIKit
import WebKit

/// ノートの紙の色。ノートの画面だけはアプリのほかの画面 (会場とチケット) と質感を分け、
/// 静かな紙面にする (2026-12-02 ユーザー「ブログページだけは見た目の質感全然別でいい」)。
/// 色はここ 1 か所に置き、画面には書かない。
enum NotePaper {
    static let bg = Color(uiColor: dynamic(light: 0xFBF9F4, dark: 0x1B1A1E))
    static let ink = Color(uiColor: dynamic(light: 0x2A272E, dark: 0xE8E4DC))
    static let ink2 = Color(uiColor: dynamic(light: 0x6A6470, dark: 0xB3ADA6))
    static let ink3 = Color(uiColor: dynamic(light: 0xA8A29E, dark: 0x77727A))
    static let sep = Color(uiColor: dynamic(light: 0xE8E2D6, dark: 0x34323A))

    private static func dynamic(light: UInt32, dark: UInt32) -> UIColor {
        UIColor { $0.userInterfaceStyle == .dark ? rgb(dark) : rgb(light) }
    }

    private static func rgb(_ v: UInt32) -> UIColor {
        UIColor(red: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }
}

/// ノートの見たまま編集 (`note_editor.html`) との行き来。JS への命令と、JS から届く状態を持つ。
@MainActor
@Observable
final class NoteEditorBridge {
    struct LinkRequest: Equatable {
        let text: String
        let serial: Int
    }

    /// 今の本文 (編集画面の JSON)。
    var json = ""
    var title = ""
    /// カーソルのある段落の種類 (h / p / ul / q)。
    var block = "p"
    var inLink = false
    var bold = false
    /// 書いている所 ("body" / "title" / "")。道具は本文を書いているときだけ出す。
    var focused = ""
    var linkRequest: LinkRequest?
    /// 頭の小さな行 (種類・公演) を押した回数 (押されたら公演や種類を選ばせる)。
    var metaTaps = 0
    /// 読み込んでから書き換えたか。
    var isDirty = false

    var markdown: String { noteMarkdownFromEditorJson(json: json) }

    @ObservationIgnored weak var webView: WKWebView?
    @ObservationIgnored private var pending: [String] = []
    @ObservationIgnored private var ready = false
    @ObservationIgnored private var serial = 0

    func load(title: String, json: String) {
        self.title = title
        self.json = json
        isDirty = false
        run("editor.setTitle(\(Self.jsString(title)))")
        run("editor.load(\(json))")
    }

    func setMeta(_ text: String) { run("editor.setMeta(\(Self.jsString(text)))") }
    func setBlock(_ kind: String) { run("editor.setBlock('\(kind)')") }
    func toggleBold() { run("editor.toggleBold()") }
    func insertRule() { run("editor.insertRule()") }
    func insertEmbed(json: String) { run("editor.insertEmbed(\(json))") }
    func beginLink() { run("editor.beginLink()") }
    func removeLink() { run("editor.removeLink()") }
    func dismissKeyboard() { run("editor.blur()") }
    func focusTitle() { run("editor.focusTitle()") }

    func insertLink(kind: String, id: String, text: String) {
        let args = [kind, id, text].map { Self.jsString($0) }.joined(separator: ",")
        run("editor.insertLink(\(args))")
    }

    func run(_ script: String) {
        guard ready, let webView else {
            pending.append(script)
            return
        }
        webView.evaluateJavaScript(script, completionHandler: nil)
    }

    func receive(_ body: [String: Any]) {
        switch body["type"] as? String {
        case "ready":
            ready = true
            applyTheme()
            let queued = pending
            pending.removeAll()
            queued.forEach(run)
        case "change":
            if let j = body["json"] as? String, j != json {
                json = j
                isDirty = true
            }
        case "title":
            if let t = body["text"] as? String, t != title {
                title = t
                isDirty = true
            }
        case "state":
            block = body["block"] as? String ?? "p"
            inLink = body["inLink"] as? Bool ?? false
            bold = body["bold"] as? Bool ?? false
            focused = body["focused"] as? String ?? ""
        case "link":
            serial += 1
            linkRequest = LinkRequest(text: body["text"] as? String ?? "", serial: serial)
        case "meta":
            metaTaps += 1
        default:
            break
        }
    }

    /// 紙の色を渡す (ライト・ダークが替わったときも呼ぶ)。
    func applyTheme() {
        let pairs: [(String, Color)] = [("bg", NotePaper.bg), ("ink", NotePaper.ink), ("ink2", NotePaper.ink2),
                                        ("ink3", NotePaper.ink3), ("sep", NotePaper.sep)]
        let traits = webView?.traitCollection ?? UITraitCollection.current
        let items = pairs.map { "\"\($0.0)\":\"\(Self.hex(UIColor($0.1).resolvedColor(with: traits)))\"" }
        guard ready, let webView else { return }
        webView.evaluateJavaScript("editor.theme({\(items.joined(separator: ","))})", completionHandler: nil)
    }

    private static func hex(_ c: UIColor) -> String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
    }

    static func jsString(_ s: String) -> String {
        let data = (try? JSONSerialization.data(withJSONObject: [s])) ?? Data("[\"\"]".utf8)
        let arr = String(decoding: data, as: UTF8.self)
        return String(arr.dropFirst().dropLast())
    }
}

struct NoteEditorWebView: UIViewRepresentable {
    let bridge: NoteEditorBridge
    @Environment(\.colorScheme) private var scheme

    func makeCoordinator() -> Coordinator { Coordinator(bridge: bridge) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.userContentController.add(context.coordinator, name: "editor")
        let web = WKWebView(frame: .zero, configuration: config)
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.backgroundColor = .clear
        web.scrollView.keyboardDismissMode = .interactive
        web.scrollView.contentInsetAdjustmentBehavior = .never
        bridge.webView = web
        if let url = Bundle.main.url(forResource: "note_editor", withExtension: "html") {
            web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        }
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        if context.coordinator.scheme != scheme {
            context.coordinator.scheme = scheme
            bridge.applyTheme()
        }
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "editor")
    }

    final class Coordinator: NSObject, WKScriptMessageHandler {
        let bridge: NoteEditorBridge
        var scheme: ColorScheme?
        init(bridge: NoteEditorBridge) { self.bridge = bridge }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let body = message.body as? [String: Any] else { return }
            MainActor.assumeIsolated { bridge.receive(body) }
        }
    }
}
