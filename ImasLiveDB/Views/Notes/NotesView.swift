import SwiftUI

/// ノート (ブログ) の入口。プロデュース → みんな → ノート。
///
/// 上の切り替えで「みんな」(新しく公開されたノート) と「自分」(下書きと公開したもの)。右上の ✎ で書く。
/// みんなのノートは Web のページで読む。自分のノートと下書きは押すと書く画面で開く。
/// 見た目はノートの紙 (`NotePaper`) に揃え、アプリのほかの画面より静かにする。
struct NotesView: View {
    @State private var tab = 0
    @State private var latest: [NoteService.Item] = []
    @State private var mine: [NoteService.Item] = []
    @State private var drafts: [NoteService.DraftItem] = []
    @State private var loadError: String?
    @State private var isLoading = true
    @State private var editing: NoteEditorRequest?
    @State private var showsStart = false
    @State private var showLogin = false
    @State private var errorMessage: String?
    @Environment(\.openURL) private var openURL

    var body: some View {
        List {
            ImasTabs(labels: ["みんな", "自分"], selection: $tab)
                .listRowBackground(NotePaper.bg)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 8, leading: 24, bottom: 8, trailing: 24))
            if tab == 0 { everyone } else { own }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(NotePaper.bg)
        .navigationTitle("ノート")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(NotePaper.bg, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    AppAnalytics.tap("notes.write")
                    if AuthService.shared.isSignedIn { showsStart = true } else { showLogin = true }
                } label: {
                    Image(systemName: "square.and.pencil")
                }
                .accessibilityLabel("書く")
            }
        }
        .refreshable { await load() }
        .task { await load() }
        .onChange(of: tab) { _, _ in Task { await load() } }
        .sheet(isPresented: $showsStart) {
            NoteStartSheet { request in
                showsStart = false
                // 選ぶシートが閉じきってから書く画面を開く (シートの上にシートを重ねない)。
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(350))
                    editing = request
                }
            }
        }
        .fullScreenCover(item: $editing) { request in
            NoteWritingSheet(request: request) { Task { await load() } }
        }
        .sheet(isPresented: $showLogin) {
            LoginToEditSheet(onSignedIn: { Task { await load() } })
        }
        .imasErrorAlert("開けませんでした", message: $errorMessage)
        .trackScreen("notes")
    }

    // MARK: - みんな

    @ViewBuilder
    private var everyone: some View {
        if isLoading && latest.isEmpty {
            quietLine("読み込んでいます")
        } else if let loadError, latest.isEmpty {
            quietLine(loadError)
        } else if latest.isEmpty {
            quietLine("まだノートがありません。最初の 1 本を書いてみませんか。")
        } else {
            ForEach(latest) { item in
                Button {
                    if let url = URL(string: noteWebUrlFor(id: item.id)) { openURL(url) }
                } label: {
                    NoteRow(kind: item.kind, title: item.title, preview: item.preview,
                            byline: byline(item), date: item.publishedAt)
                }
                .buttonStyle(.plain)
                .noteRow()
            }
        }
    }

    // MARK: - 自分

    @ViewBuilder
    private var own: some View {
        if !AuthService.shared.isSignedIn {
            ImasSignInPrompt(message: "ノートを書くにはログインが必要です")
                .noteRow()
        } else if isLoading && mine.isEmpty && drafts.isEmpty {
            quietLine("読み込んでいます")
        } else if mine.isEmpty && drafts.isEmpty {
            quietLine(loadError ?? "書いたノートと下書きがここに並びます。右上から書きはじめられます。")
        } else {
            if !drafts.isEmpty {
                sectionLabel("下書き")
                ForEach(drafts) { d in
                    Button { Task { await open(draft: d) } } label: {
                        NoteRow(kind: d.kind, title: d.title.isEmpty ? "（題なし）" : d.title,
                                preview: d.head.isEmpty ? nil : d.head,
                                byline: d.noteId == nil ? nil : "公開中のノートの書き直し", date: d.updatedAt)
                    }
                    .buttonStyle(.plain)
                    .noteRow()
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            Task {
                                await NoteService.deleteDraft(id: d.id)
                                await load()
                            }
                        } label: { Label("下書きを消す", systemImage: "trash") }
                    }
                }
            }
            if !mine.isEmpty {
                sectionLabel("公開したノート")
                ForEach(mine) { item in
                    Button { Task { await open(note: item) } } label: {
                        NoteRow(kind: item.kind, title: item.title, preview: item.preview,
                                byline: item.status == "hidden" ? "通報が集まったため伏せられています" : nil,
                                date: item.publishedAt)
                    }
                    .buttonStyle(.plain)
                    .noteRow()
                    .contextMenu {
                        if let url = URL(string: noteWebUrlFor(id: item.id)) {
                            Button { openURL(url) } label: { Label("ページを見る", systemImage: "safari") }
                            ShareLink(item: url) { Label("共有する", systemImage: "square.and.arrow.up") }
                        }
                    }
                }
            }
        }
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12))
            .tracking(1)
            .foregroundStyle(NotePaper.ink3)
            .padding(.top, 18)
            .noteRow()
    }

    private func quietLine(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 14))
            .lineSpacing(6)
            .foregroundStyle(NotePaper.ink3)
            .padding(.vertical, 40)
            .noteRow()
    }

    private func byline(_ item: NoteService.Item) -> String {
        if let h = item.author.handle, !h.isEmpty { return "@\(h)" }
        return item.author.name
    }

    // MARK: - 読み込み・開く

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            if tab == 0 {
                latest = try await NoteService.latest()
            } else if AuthService.shared.isSignedIn {
                async let d = NoteService.drafts()
                async let m = NoteService.mine()
                (drafts, mine) = try await (d, m)
            }
            loadError = nil
        } catch let f as NoteService.Failure {
            loadError = f.message
        } catch {
            loadError = noteRejectionMessage(status: 0, responseJson: "")
        }
    }

    private func open(draft d: NoteService.DraftItem) async {
        do {
            let full = try await NoteService.draft(id: d.id)
            editing = NoteEditorRequest(kind: full.kind, title: full.title, markdown: full.markdown,
                                        showId: full.showId, noteId: full.noteId, draftId: full.id)
        } catch let f as NoteService.Failure {
            errorMessage = f.message
        } catch {}
    }

    private func open(note item: NoteService.Item) async {
        do {
            let full = try await NoteService.note(id: item.id)
            editing = NoteEditorRequest(kind: full.kind, title: full.title, markdown: full.markdown,
                                        showId: full.showId, noteId: full.id)
        } catch let f as NoteService.Failure {
            errorMessage = f.message
        } catch {}
    }
}

/// ノートの一覧の 1 行。罫も飾りも置かず、種類と日付・題・書き出しだけ。
struct NoteRow: View {
    let kind: String
    let title: String
    let preview: String?
    let byline: String?
    let date: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text([noteKindLabel(wire: kind), Self.day(date)].filter { !$0.isEmpty }.joined(separator: "  ·  "))
                .font(.system(size: 11))
                .tracking(0.8)
                .foregroundStyle(NotePaper.ink3)
            Text(title)
                .font(.system(size: 19, weight: .light))
                .tracking(0.4)
                .foregroundStyle(NotePaper.ink)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            if let preview, !preview.isEmpty {
                Text(preview)
                    .font(.system(size: 14))
                    .lineSpacing(5)
                    .foregroundStyle(NotePaper.ink2)
                    .lineLimit(2)
            }
            if let byline {
                Text(byline)
                    .font(.system(size: 12))
                    .foregroundStyle(NotePaper.ink3)
            }
        }
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    /// 「2026-12-02 01:23:45」の日付だけを「2026.12.02」に。
    static func day(_ raw: String) -> String {
        String(raw.prefix(10)).replacingOccurrences(of: "-", with: ".")
    }
}

private extension View {
    func noteRow() -> some View {
        listRowBackground(NotePaper.bg)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 0, leading: 24, bottom: 0, trailing: 24))
    }
}

/// 書きはじめる: 種類を選ぶ。参戦レポは続けて参加した公演を選ぶ。
struct NoteStartSheet: View {
    let onStart: (NoteEditorRequest) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(noteKinds(), id: \.wire) { option in
                    if option.startsFromShow {
                        NavigationLink {
                            NoteShowList(allowsNone: true) { show in
                                onStart(NoteEditorRequest(kind: option.wire, showId: show?.id))
                            }
                            .navigationTitle("どの公演のレポ？")
                        } label: { kindRow(option) }
                    } else {
                        Button { onStart(NoteEditorRequest(kind: option.wire)) } label: { kindRow(option) }
                            .buttonStyle(.plain)
                    }
                }
            }
            .imasList()
            .navigationTitle("なにを書く？")
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.read(onClose: { dismiss() }))
        }
        .presentationDetents([.medium, .large])
    }

    private func kindRow(_ option: NoteKindOption) -> some View {
        ImasRow(title: option.label, subtitle: option.hint)
    }
}

/// 参加した公演から選ぶシート (参戦レポの公演・セトリの差し込み)。
struct NoteShowPicker: View {
    let title: String
    var allowsNone = false
    let onPick: (LedgerShowOption?) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            NoteShowList(allowsNone: allowsNone) { option in
                onPick(option)
                dismiss()
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.read(onClose: { dismiss() }))
        }
    }
}

/// 参加を付けた公演の一覧 (新しい順)。名前で絞れる。
struct NoteShowList: View {
    var allowsNone = false
    let onPick: (LedgerShowOption?) -> Void

    @State private var options: [LedgerShowOption] = []
    @State private var query = ""
    @State private var loaded = false

    var body: some View {
        List {
            if allowsNone {
                Button { onPick(nil) } label: {
                    ImasRow(title: "公演を選ばずに書く", leading: .icon("pencil.line"))
                }
                .buttonStyle(.plain)
            }
            let hits = query.isEmpty ? options : options.filter { $0.label.localizedStandardContains(query) }
            if loaded && options.isEmpty {
                ImasNote("参加を付けた公演がまだありません。ライブの公演で「参加」を付けると、ここから選べます。")
            }
            ForEach(hits) { option in
                Button { onPick(option) } label: {
                    ImasRow(title: option.label, trailing: .chevron)
                }
                .buttonStyle(.plain)
            }
        }
        .imasList()
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "公演を探す")
        .task {
            options = (try? await AppDatabase.shared.attendedShowOptionsAsync()) ?? []
            loaded = true
        }
    }
}
