import SwiftUI

/// 記事の編集履歴。版ごとに「いつ・誰が・変えたところ・字数の増減」を並べる。
/// 押すとその版の本文と、ひとつ前の版との違いを見て、その版に戻せる (登録ユーザー)。
struct ArticleHistoryView: View {
    let target: ArticleTarget
    let current: Article?
    let onReverted: (Article) -> Void
    var api: any ArticleSending = AppContainer.shared.articleSending

    @Environment(\.dismiss) private var dismiss
    @State private var revisions: [ArticleRevision] = []
    @State private var nextBefore: UInt64?
    @State private var isLoading = true
    @State private var failed = false

    var body: some View {
        List {
            if isLoading && revisions.isEmpty {
                ImasInlineLoading().listRowBackground(Color.clear)
            } else if failed && revisions.isEmpty {
                ImasEmptyState(.failed, title: String(localized: L10n.Articles.historyLoadFailed), actionTitle: String(localized: L10n.Articles.loadErrorAction)) {
                    Task { await load(reset: true) }
                }
                .listRowBackground(Color.clear)
            } else if revisions.isEmpty {
                ImasEmptyState(.empty, title: String(localized: L10n.Articles.historyEmpty)).listRowBackground(Color.clear)
            } else {
                ImasListSection(String(localized: L10n.Articles.historySection), count: "\(revisions.count)") {
                    ForEach(Array(revisions.enumerated()), id: \.element.id) { index, rev in
                        NavigationLink {
                            ArticleRevisionView(target: target, revision: rev,
                                                previous: index + 1 < revisions.count ? revisions[index + 1] : nil,
                                                currentRevisionId: current?.revisionId, api: api) { saved in
                                onReverted(saved)
                                dismiss()
                            }
                        } label: {
                            row(rev)
                        }
                        .disabled(rev.hidden)
                    }
                    if nextBefore != nil {
                        Button(String(localized: L10n.Articles.historyOlder)) { Task { await load(reset: false) } }
                            .buttonStyle(.imas(.plain, size: .small))
                    }
                }
            }
        }
        .imasList()
        .navigationTitle(String(localized: L10n.Articles.historyTitle))
        .navigationBarTitleDisplayMode(.inline)
        .imasSheetToolbar(.read(onClose: { dismiss() }))
        .task { await load(reset: true) }
        .trackScreen("article_history")
    }

    private func row(_ rev: ArticleRevision) -> some View {
        let note: String = {
            if rev.hidden { return String(localized: L10n.Articles.historyHidden) }
            if let from = rev.revertedFrom { return String(localized: L10n.Articles.historyReverted(id: Int(from))) }
            return rev.summary ?? ""
        }()
        return ImasRow(title: rev.editorLabel,
                       subtitle: [Self.date(rev.createdAt), rev.charDeltaLabel, note].filter { !$0.isEmpty }.joined(separator: " · "),
                       emphasis: rev.hidden ? .dimmed : .normal)
    }

    /// "2026-12-01 12:34:56" (UTC) を端末の時刻で「12/1 21:34」。
    static func date(_ raw: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        guard let d = f.date(from: raw) else { return raw }
        let out = DateFormatter()
        out.locale = Locale(identifier: "ja_JP")
        out.dateFormat = "yyyy/M/d H:mm"
        return out.string(from: d)
    }

    private func load(reset: Bool) async {
        isLoading = true
        defer { isLoading = false }
        do {
            let json = try await api.send(articleRequest(op: .history(target: target, before: reset ? nil : nextBefore)))
            guard let page = articleHistoryFromJson(json: json) else { throw ArticleFailure(status: 0, body: "") }
            revisions = reset ? page.revisions : revisions + page.revisions
            nextBefore = page.nextBefore
            failed = false
        } catch {
            failed = true
        }
    }
}

/// 版 1 つ。本文と、ひとつ前の版からの違い。今の版でなければ「この版に戻す」。
struct ArticleRevisionView: View {
    let target: ArticleTarget
    let revision: ArticleRevision
    let previous: ArticleRevision?
    let currentRevisionId: UInt64?
    let api: any ArticleSending
    let onReverted: (Article) -> Void

    @State private var markdown: String?
    @State private var diff: [ArticleDiffLine] = []
    @State private var showsDiff = true
    @State private var isReverting = false
    @State private var errorMessage: String?
    @State private var showsLogin = false

    var body: some View {
        List {
            Section {
                ImasSegmented(options: [true, false], selection: $showsDiff) { $0 ? String(localized: L10n.Articles.revisionDiff) : String(localized: L10n.Articles.revisionBody) }
                    .imasArticleRow()
            }
            if markdown == nil {
                ImasInlineLoading().listRowBackground(Color.clear)
            } else if showsDiff {
                Section {
                    ForEach(Array(diff.enumerated()), id: \.offset) { _, line in diffRow(line) }
                }
            } else if let markdown {
                Section {
                    ImasArticleProse(blocks: articleBlocks(markdown: markdown)) { _, _, _ in }
                        .imasArticleRow()
                }
            }
            if revision.id != currentRevisionId, markdown != nil {
                Section {
                    VStack(alignment: .leading, spacing: DS.Space.gap) {
                        Button(String(localized: L10n.Articles.revisionRevert)) { Task { await revert() } }
                            .buttonStyle(.imas(.secondary))
                            .disabled(isReverting)
                        ImasNote(String(localized: L10n.Articles.revisionRevertNote))
                    }
                    .imasArticleRow()
                }
            }
        }
        .imasList()
        .navigationTitle(String(localized: L10n.Articles.revisionTitle(editor: revision.editorLabel)))
        .navigationBarTitleDisplayMode(.inline)
        .imasSavingOverlay(isReverting, label: String(localized: L10n.Articles.revisionReverting))
        .imasErrorAlert(String(localized: L10n.Articles.revisionFailedTitle), message: $errorMessage)
        .sheet(isPresented: $showsLogin) { LoginToEditSheet() }
        .task { await load() }
    }

    private func diffRow(_ line: ArticleDiffLine) -> some View {
        let (mark, color): (String, Color) = switch line.kind {
        case .added: ("＋", DS.successInk)
        case .removed: ("−", DS.danger)
        case .same: ("　", DS.ink3)
        }
        return HStack(alignment: .firstTextBaseline, spacing: DS.Space.gap) {
            Text(mark).imasText(.body, color: color)
            Text(line.text)
                .imasText(.body, color: line.kind == .same ? DS.ink2 : DS.ink)
                .strikethrough(line.kind == .removed, color: DS.danger)
                .fixedSize(horizontal: false, vertical: true)
        }
        .listRowBackground(DS.surface)
    }

    private func fetch(_ id: UInt64) async -> String? {
        guard let json = try? await api.send(articleRequest(op: .revision(target: target, revisionId: id))) else { return nil }
        return articleRevisionMarkdownFromJson(json: json)
    }

    private func load() async {
        markdown = await fetch(revision.id) ?? ""
        let before = previous.flatMap { $0.hidden ? nil : $0 }
        let old = before == nil ? "" : (await fetch(before!.id) ?? "")
        diff = articleDiff(oldMarkdown: old, newMarkdown: markdown ?? "")
    }

    private func revert() async {
        guard AuthService.shared.isSignedIn else {
            showsLogin = true
            return
        }
        isReverting = true
        defer { isReverting = false }
        let op = ArticleOp.revert(target: target, revisionId: revision.id, baseRevisionId: currentRevisionId)
        let outcome: ArticleSaveOutcome
        do {
            outcome = articleSaveOutcome(status: 200, responseJson: try await api.send(articleRequest(op: op)))
        } catch let f as ArticleFailure {
            outcome = articleSaveOutcome(status: UInt16(clamping: f.status), responseJson: f.body)
        } catch {
            outcome = .rejected(message: String(localized: L10n.Articles.revisionFailedRetry))
        }
        switch outcome {
        case .saved(let a): onReverted(a)
        case .conflict: errorMessage = String(localized: L10n.Articles.revisionFailedConflict)
        case .rejected(let m): errorMessage = m
        }
    }
}
