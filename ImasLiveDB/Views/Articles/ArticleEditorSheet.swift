import SwiftUI
import WebKit

/// 記事を書く・直すシートを開くときの中身。
struct ArticleEditorRequest: Identifiable {
    let target: ArticleTarget
    let title: String
    /// 今の版 (無ければ最初に書く)。
    let article: Article?
    var id: String { "\(target.targetType):\(target.targetId)" }
}

/// 記事の見たまま編集 (note のような書き味)。
///
/// 本文は WebView の contenteditable で書く (iOS / Android 共通の `article_editor.html`)。
/// 段落の種類 (小見出し・本文・箇条書き) とリンクはシートの下の道具で替える。`## ` や `- ` と
/// 打ってもその場で替わる。WebView とは JSON でやりとりし、Markdown との行き来はコアがする。
///
/// 書いている途中は下書きとして自動で保存する (本人だけ・端末をまたぐ)。公開 (✓) で下書きは消える。
/// 先に誰かが書き換えていたら (409)、今の版を見せて、読み込み直すか自分の文で上書きするかを選ぶ。
struct ArticleEditorSheet: View {
    let request: ArticleEditorRequest
    let onSaved: (Article) -> Void
    var api: any ArticleSending = AppContainer.shared.articleSending

    @Environment(\.dismiss) private var dismiss
    @State private var editor = ArticleEditorBridge()
    @State private var baseRevisionId: UInt64?
    @State private var summary = ""
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var conflict: Article?
    @State private var showsConflict = false
    @State private var showsDiscard = false
    @State private var linkText: String?
    @State private var resumedDraft = false
    @State private var draftTask: Task<Void, Never>?
    @State private var lastDraftJSON = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if resumedDraft {
                    ImasNotice(kind: .info, message: String(localized: L10n.Articles.editorResumed))
                        .padding(.horizontal, DS.Space.screen)
                        .padding(.top, DS.Space.gap)
                }
                ArticleEditorWebView(bridge: editor)
                    .background(DS.surface)
                VStack(alignment: .leading, spacing: DS.Space.gap) {
                    ImasFormTextField(label: String(localized: L10n.Articles.editorSummary), text: $summary, prompt: String(localized: L10n.Articles.editorSummaryPrompt))
                    Text(String(localized: L10n.Articles.editorRule))
                        .imasText(.note)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, DS.Space.screen)
                .padding(.vertical, DS.Space.gap)
                .background(DS.bg)
            }
            .background(DS.bg)
            .safeAreaInset(edge: .bottom) { toolbar }
            .navigationTitle(String(localized: L10n.Articles.editorTitle(name: request.title)))
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.submit(canSubmit: editor.hasText && !isSaving, isSubmitting: isSaving,
                                      onCancel: { cancel() }, onSubmit: { Task { await save(force: false) } }))
            .imasSavingOverlay(isSaving, label: String(localized: L10n.Articles.editorPublishing))
            .imasErrorAlert(String(localized: L10n.Articles.editorFailedTitle), message: $errorMessage)
            .imasDiscardConfirmation(isPresented: $showsDiscard) { dismiss() }
            .alert(String(localized: L10n.Articles.editorConflictTitle), isPresented: $showsConflict, presenting: conflict) { current in
                Button(String(localized: L10n.Articles.editorConflictReload)) { load(markdown: current.markdown, base: current.revisionId) }
                Button(String(localized: L10n.Articles.editorConflictOverwrite)) {
                    baseRevisionId = current.revisionId
                    Task { await save(force: true) }
                }
                Button(String(localized: L10n.Common.actionCancel), role: .cancel) {}
            } message: { _ in
                Text(String(localized: L10n.Articles.editorConflictMessage))
            }
            .sheet(item: Binding(get: { linkText.map { LinkPick(text: $0) } }, set: { linkText = $0?.text })) { pick in
                ArticleLinkPicker(text: pick.text) { kind, id, display in
                    editor.insertLink(kind: kind, id: id, text: display)
                }
            }
            .interactiveDismissDisabled(editor.isDirty)
        }
        .task { await prepare() }
        .onChange(of: editor.json) { _, json in scheduleDraft(json) }
        .onChange(of: editor.linkRequest) { _, req in if let req { linkText = req.text } }
        .trackScreen("article_editor")
    }

    // MARK: - 道具

    private var toolbar: some View {
        HStack(spacing: DS.Space.gap) {
            blockButton(String(localized: L10n.Articles.editorHeading), kind: "h")
            blockButton(String(localized: L10n.Articles.editorBody), kind: "p")
            blockButton(String(localized: L10n.Articles.editorList), kind: "ul")
            Spacer()
            if editor.inLink {
                Button(String(localized: L10n.Articles.editorUnlink)) { editor.run("editor.removeLink()") }
                    .buttonStyle(.imas(.plain, size: .small))
            } else {
                Button {
                    editor.run("editor.beginLink()")
                } label: {
                    Label(String(localized: L10n.Articles.editorLink), systemImage: "link")
                }
                .buttonStyle(.imas(.plain, size: .small))
            }
        }
        .padding(.horizontal, DS.Space.screen)
        .padding(.vertical, DS.Space.gapTight)
        .background(DS.surface)
        .overlay(alignment: .top) { Rectangle().fill(DS.sep).frame(height: 0.5) }
    }

    private func blockButton(_ title: String, kind: String) -> some View {
        Button(title) { editor.run("editor.setBlock('\(kind)')") }
            .buttonStyle(.imas(editor.block == kind ? .primary : .plain, size: .small))
            .accessibilityAddTraits(editor.block == kind ? .isSelected : [])
    }

    private struct LinkPick: Identifiable {
        let text: String
        var id: String { text }
    }

    // MARK: - 読み込み・下書き・公開

    private func prepare() async {
        baseRevisionId = request.article?.revisionId
        var markdown = request.article?.markdown ?? articleTemplate(targetType: request.target.targetType)
        if let json = try? await api.send(articleRequest(op: .draftGet(target: request.target))),
           let draft = articleDraftFromJson(json: json),
           draft.baseRevisionId == request.article?.revisionId {
            markdown = draft.markdown.isEmpty ? markdown : draft.markdown
            resumedDraft = !draft.markdown.isEmpty
        }
        load(markdown: markdown, base: request.article?.revisionId)
    }

    private func load(markdown: String, base: UInt64?) {
        baseRevisionId = base
        editor.load(json: articleEditorJson(markdown: markdown))
    }

    /// 書いている途中は 2 秒止まったら下書きに残す。
    private func scheduleDraft(_ json: String) {
        guard !json.isEmpty, json != lastDraftJSON else { return }
        draftTask?.cancel()
        draftTask = Task {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            lastDraftJSON = json
            let md = articleMarkdownFromEditorJson(json: json)
            _ = try? await api.send(articleRequest(op: .draftPut(target: request.target, markdown: md, baseRevisionId: baseRevisionId)))
        }
    }

    private func cancel() {
        if editor.isDirty { showsDiscard = true } else { dismiss() }
    }

    private func save(force: Bool) async {
        draftTask?.cancel()
        let md = articleMarkdownFromEditorJson(json: editor.json)
        let trimmed = summary.trimmingCharacters(in: .whitespacesAndNewlines)
        isSaving = true
        defer { isSaving = false }
        let op = ArticleOp.save(target: request.target, markdown: md, summary: trimmed.isEmpty ? nil : trimmed,
                                baseRevisionId: baseRevisionId)
        let outcome: ArticleSaveOutcome
        do {
            let json = try await api.send(articleRequest(op: op))
            outcome = articleSaveOutcome(status: 200, responseJson: json)
        } catch let failure as ArticleFailure {
            outcome = failure.status == 0
                ? .rejected(message: String(localized: L10n.Articles.editorFailedOffline))
                : articleSaveOutcome(status: UInt16(clamping: failure.status), responseJson: failure.body)
        } catch {
            outcome = .rejected(message: String(localized: L10n.Articles.editorFailedRetry))
        }
        switch outcome {
        case .saved(let article):
            onSaved(article)
            editor.isDirty = false
            dismiss()
        case .conflict(let current):
            // 下書きには残しておく (読み直して書き直せるように)。
            _ = try? await api.send(articleRequest(op: .draftPut(target: request.target, markdown: md, baseRevisionId: baseRevisionId)))
            if let current, !force {
                conflict = current
                showsConflict = true
            } else {
                errorMessage = String(localized: L10n.Articles.editorConflictReopen)
            }
        case .rejected(let message):
            errorMessage = message
        }
    }
}

// MARK: - WebView とのつなぎ

/// 見たまま編集の WebView との行き来。JS への命令と、JS から届く状態を持つ。
@MainActor
@Observable
final class ArticleEditorBridge {
    struct LinkRequest: Equatable {
        let text: String
        let serial: Int
    }

    /// 今の本文 (編集画面の JSON)。
    var json = ""
    /// カーソルのある段落の種類 (h / p / ul)。
    var block = "p"
    var inLink = false
    var isDirty = false
    var linkRequest: LinkRequest?
    var hasText: Bool { !articleMarkdownFromEditorJson(json: json).isEmpty }

    @ObservationIgnored weak var webView: WKWebView?
    @ObservationIgnored private var pending: [String] = []
    @ObservationIgnored private var ready = false
    @ObservationIgnored private var loadedJSON = ""
    @ObservationIgnored private var serial = 0

    func load(json: String) {
        loadedJSON = json
        self.json = json
        isDirty = false
        run("editor.load(\(json))")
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
            run("editor.theme(\(themeJSON()))")
            let queued = pending
            pending.removeAll()
            queued.forEach(run)
        case "change":
            if let j = body["json"] as? String {
                json = j
                isDirty = j != loadedJSON
            }
        case "state":
            block = body["block"] as? String ?? "p"
            inLink = body["inLink"] as? Bool ?? false
        case "link":
            serial += 1
            linkRequest = LinkRequest(text: body["text"] as? String ?? "", serial: serial)
        default:
            break
        }
    }

    private func themeJSON() -> String {
        let pairs: [(String, Color)] = [("bg", DS.surface), ("ink", DS.ink), ("ink2", DS.ink2), ("ink3", DS.ink3), ("sep", DS.sep)]
        let traits = webView?.traitCollection ?? UITraitCollection.current
        let items = pairs.map { "\"\($0.0)\":\"\(Self.hex(UIColor($0.1).resolvedColor(with: traits)))\"" }
        return "{\(items.joined(separator: ","))}"
    }

    private static func hex(_ c: UIColor) -> String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
    }

    private static func jsString(_ s: String) -> String {
        let data = (try? JSONSerialization.data(withJSONObject: [s])) ?? Data("[\"\"]".utf8)
        let arr = String(decoding: data, as: UTF8.self)
        return String(arr.dropFirst().dropLast())
    }
}

struct ArticleEditorWebView: UIViewRepresentable {
    let bridge: ArticleEditorBridge

    func makeCoordinator() -> Coordinator { Coordinator(bridge: bridge) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.userContentController.add(context.coordinator, name: "editor")
        let web = WKWebView(frame: .zero, configuration: config)
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.backgroundColor = .clear
        web.scrollView.keyboardDismissMode = .interactive
        bridge.webView = web
        if let url = Bundle.main.url(forResource: "article_editor", withExtension: "html") {
            web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        }
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "editor")
    }

    final class Coordinator: NSObject, WKScriptMessageHandler {
        let bridge: ArticleEditorBridge
        init(bridge: ArticleEditorBridge) { self.bridge = bridge }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let body = message.body as? [String: Any] else { return }
            MainActor.assumeIsolated { bridge.receive(body) }
        }
    }
}
