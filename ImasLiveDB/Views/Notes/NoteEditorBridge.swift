import SwiftUI
import UIKit
import WebKit

/// ノートの見たまま編集 (`note_editor.html`) との行き来。JS への命令と、JS から届く状態を持つ。
@MainActor
@Observable
final class NoteEditorBridge {
    struct LinkRequest: Equatable {
        let text: String
        let serial: Int
    }

    /// 選んでいる差し込み (押すと選ぶ。道具の帯が、動かす・セトリの範囲を替える・下に書くに替わる)。
    struct SelectedEmbed: Equatable {
        let kind: String
        let id: String
        let from: Int?
        let to: Int?
        let hidden: Bool

        init?(_ body: Any?) {
            guard let d = body as? [String: Any], let kind = d["kind"] as? String, let id = d["id"] as? String else { return nil }
            self.kind = kind
            self.id = id
            from = (d["from"] as? NSNumber)?.intValue
            to = (d["to"] as? NSNumber)?.intValue
            hidden = d["hidden"] as? Bool ?? false
        }
    }

    /// 今の本文 (編集画面の JSON)。
    var json = ""
    var title = ""
    /// カーソルのある段落の種類 (h1 = 大見出し / h = 小見出し / p / ul / q)。
    var block = "p"
    /// カーソルのある段落の寄せ ("" = 左 / center / right)。
    var align = ""
    /// 公開前のプレビュー中 (書けない)。選択メニューに書式を足さない。
    var isReadOnly = false
    var inLink = false
    var bold = false
    /// 戻せる・やり直せる手があるか (書く面の履歴)。
    var canUndo = false
    var canRedo = false
    /// 書いている所 ("body" / "title" / "")。道具は本文を書いているときだけ出す (書式のパネルを開いている間も "body")。
    var focused = ""
    /// 書式のパネルを開いている (キーボードは下げてある)。
    var panel = false
    var embed: SelectedEmbed?
    /// カーソルのある段 (選んだ差し込み) を上・下に動かせるか。
    var canMoveUp = false
    var canMoveDown = false
    var linkRequest: LinkRequest?
    /// 頭の小さな行 (種類・公演) を押した回数 (押されたら公演や種類を選ばせる)。
    var metaTaps = 0
    /// 読み込んでから書き換えたか。
    var isDirty = false
    /// 貼り付け・落とし込みで来て、上げている途中の画像の数 (書く面に仮の枠がある)。上がるまで公開させない。
    var pendingImages = 0
    /// 画像が貼られた (書く面が仮の枠 `id` を置いてある)。上げて `fillImage` か `cancelImage` を呼ぶ。
    @ObservationIgnored var onPasteImage: ((_ id: String, _ data: Data) -> Void)?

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
    func setAlign(_ align: String) { run("editor.setAlign('\(align)')") }
    func toggleBold() { run("editor.toggleBold()") }
    func undo() { run("editor.undo()") }
    func redo() { run("editor.redo()") }
    func insertRule() { run("editor.insertRule()") }
    /// 書式のパネルを開く (キーボードを下げる)・閉じる (キーボードに戻す)。
    func setPanel(_ on: Bool) { run("editor.setPanel(\(on))") }
    /// カーソルのある段・選んだ差し込みを上 (-1)・下 (1) に動かす。
    func moveBlock(_ dir: Int) { run("editor.moveBlock(\(dir < 0 ? -1 : 1))") }
    /// 選んでいる差し込みの下で書き始める。
    func writeBelow() { run("editor.writeBelow()") }
    /// 選んでいる差し込みを置き換える (セトリの範囲を替えたとき。JSON は差し込み 1 つ)。
    func replaceEmbed(json: String) { run("editor.replaceEmbed(\(json))") }
    func insertEmbed(json: String) { run("editor.insertEmbed(\(json))") }
    /// 差し込みをまとめて入れる (セトリの曲を 1 曲ずつ。JSON は配列)。
    func insertEmbeds(json: String) { run("editor.insertEmbeds(\(json))") }
    /// 上がった画像を仮の枠の所に置く (JSON は差し込み 1 つ)。
    func fillImage(id: String, json: String) {
        pendingImages = max(0, pendingImages - 1)
        run("editor.fillImage(\(Self.jsString(id)), \(json))")
    }
    /// 上げられなかった画像の仮の枠を外す。
    func cancelImage(id: String) {
        pendingImages = max(0, pendingImages - 1)
        run("editor.cancelImage(\(Self.jsString(id)))")
    }
    func beginLink() { run("editor.beginLink()") }
    func removeLink() { run("editor.removeLink()") }
    func dismissKeyboard() { run("editor.blur()") }
    func focusTitle() { run("editor.focusTitle()") }
    /// 公開前のプレビュー (書けなくして、外す・案内を隠す)。
    func setReadOnly(_ on: Bool) {
        isReadOnly = on
        run("editor.setReadOnly(\(on))")
    }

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
            align = body["align"] as? String ?? ""
            inLink = body["inLink"] as? Bool ?? false
            bold = body["bold"] as? Bool ?? false
            focused = body["focused"] as? String ?? ""
            canUndo = body["canUndo"] as? Bool ?? false
            canRedo = body["canRedo"] as? Bool ?? false
            panel = body["panel"] as? Bool ?? false
            embed = SelectedEmbed(body["embed"])
            canMoveUp = body["canMoveUp"] as? Bool ?? false
            canMoveDown = body["canMoveDown"] as? Bool ?? false
        case "link":
            serial += 1
            linkRequest = LinkRequest(text: body["text"] as? String ?? "", serial: serial)
        case "meta":
            metaTaps += 1
        case "image":
            // data URL (data:image/png;base64,…) で来る。
            guard let id = body["id"] as? String else { break }
            let url = body["data"] as? String ?? ""
            let data = url.firstIndex(of: ",").flatMap { Data(base64Encoded: String(url[url.index(after: $0)...])) }
            pendingImages += 1
            if let data, let onPasteImage { onPasteImage(id, data) } else { cancelImage(id: id) }
        default:
            break
        }
    }

    /// 紙の色を渡す (ライト・ダークが替わったときも呼ぶ)。
    func applyTheme() {
        let pairs: [(String, Color)] = [("bg", NotePaper.bg), ("ink", NotePaper.ink), ("ink2", NotePaper.ink2),
                                        ("ink3", NotePaper.ink3), ("sep", NotePaper.sep), ("card", NotePaper.card)]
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

/// 文字を選んだときの OS のメニュー (コピー・ペーストの帯) に「書式」を足す WebView。
/// パソコン (Web) の右クリックの書式メニューと同じ命令を呼ぶ。
final class NoteEditorWKWebView: WKWebView {
    weak var bridge: NoteEditorBridge?

    override func buildMenu(with builder: any UIMenuBuilder) {
        super.buildMenu(with: builder)
        guard let bridge, !bridge.isReadOnly, bridge.focused == "body" else { return }
        builder.insertSibling(Self.formatMenu(bridge), afterMenu: .standardEdit)
    }

    private static func formatMenu(_ bridge: NoteEditorBridge) -> UIMenu {
        func item(_ title: String, _ symbol: String, on: Bool, _ run: @escaping @MainActor (NoteEditorBridge) -> Void) -> UIAction {
            UIAction(title: title, image: UIImage(systemName: symbol), state: on ? .on : .off) { [weak bridge] _ in
                MainActor.assumeIsolated { if let bridge { run(bridge) } }
            }
        }
        let kinds = UIMenu(options: .displayInline, children: [
            item(String(localized: L10n.Notes.formatBody), "text.alignleft", on: bridge.block == "p") { $0.setBlock("p") },
            item(String(localized: L10n.Notes.formatHeadingLarge), "textformat.size.larger", on: bridge.block == "h1") { $0.setBlock("h1") },
            item(String(localized: L10n.Notes.formatHeading), "textformat.size.smaller", on: bridge.block == "h") { $0.setBlock("h") },
        ])
        let canAlign = ["p", "h1", "h"].contains(bridge.block)
        let aligns = UIMenu(options: .displayInline, children: canAlign ? [
            item(String(localized: L10n.Notes.formatAlignLeft), "text.alignleft", on: bridge.align.isEmpty) { $0.setAlign("") },
            item(String(localized: L10n.Notes.formatAlignCenter), "text.aligncenter", on: bridge.align == "center") { $0.setAlign("center") },
            item(String(localized: L10n.Notes.formatAlignRight), "text.alignright", on: bridge.align == "right") { $0.setAlign("right") },
        ] : [])
        let bold = item(String(localized: L10n.Notes.formatBold), "bold", on: bridge.bold) { $0.toggleBold() }
        return UIMenu(title: String(localized: L10n.Notes.formatTitle), image: UIImage(systemName: "textformat"), children: [bold, kinds, aligns])
    }
}

struct NoteEditorWebView: UIViewRepresentable {
    let bridge: NoteEditorBridge
    @Environment(\.colorScheme) private var scheme

    func makeCoordinator() -> Coordinator { Coordinator(bridge: bridge) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.userContentController.add(context.coordinator, name: "editor")
        let web = NoteEditorWKWebView(frame: .zero, configuration: config)
        web.bridge = bridge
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
