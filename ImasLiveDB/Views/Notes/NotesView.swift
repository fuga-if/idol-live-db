import SwiftUI

/// ブログ (ブログ) の入口。プロデュース → みんな → ブログ。
///
/// 上の切り替えで「みんな」(新しく公開されたブログ) と「自分」(下書きと公開したもの)。右上の ✎ で書く。
/// みんなのブログは Web のページで読む。自分のブログと下書きは押すと書く画面で開く。
/// 見た目はブログの紙 (`NotePaper`) に揃え、アプリのほかの画面より静かにする。
/// 公開したブログは横に払うか長押しで消せる。みんなのブログは長押しで通報できる (自分のものには出さない)。
struct NotesView: View {
    private static var moderation: NoteModerationTexts { moderationByLanguage.value }
    private static let moderationByLanguage = PerLanguage { noteModerationTexts() }

    @State private var tab: Int
    @State private var latest: [NoteService.Item] = []
    @State private var mine: [NoteService.Item] = []
    @State private var drafts: [NoteService.DraftItem] = []
    @State private var loadError: String?
    @State private var isLoading = true
    @State private var editing: NoteEditorRequest?
    @State private var showsStart = false
    @State private var showLogin = false
    @State private var errorMessage: String?
    /// 自分が公開したブログの id (みんなの一覧で通報を出さないため)。
    @State private var myNoteIds: Set<String> = []
    @State private var withdrawing: NoteService.Item?
    @State private var withdrawError: String?
    @State private var reporting: NoteService.Item?
    @State private var showsReported = false
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    /// `initialTab`: 0 = みんな、1 = 自分。
    init(initialTab: Int = 0) {
        _tab = State(initialValue: initialTab)
    }

    var body: some View {
        List {
            ImasTabs(labels: [String(localized: L10n.Notes.listTabEveryone), String(localized: L10n.Notes.listTabMine)], selection: $tab)
                .listRowBackground(NotePaper.bg)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 8, leading: 24, bottom: 8, trailing: 24))
            if tab == 0 { everyone } else { own }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(NotePaper.bg)
        .navigationTitle(String(localized: L10n.Notes.listTitle))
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
                .accessibilityLabel(String(localized: L10n.Notes.listWrite))
            }
        }
        .refreshable { await load() }
        .task { await load() }
        .onChange(of: tab) { _, _ in Task { await load() } }
        // Web で書いた下書き・公開したブログを、アプリに戻ったときに拾う (書く画面を開いている間は読まない)。
        .onChange(of: scenePhase) { _, phase in
            if phase == .active, editing == nil { Task { await load() } }
        }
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
        .sheet(item: $reporting) { item in
            NoteReportSheet(noteId: item.id) { showsReported = true }
        }
        .imasConfirmDestructive(Self.moderation.deleteConfirm, isPresented: Binding(
            get: { withdrawing != nil },
            set: { if !$0 { withdrawing = nil } }
        ), actionTitle: Self.moderation.deleteButton) {
            if let item = withdrawing { Task { await withdraw(item) } }
        }
        .alert(Self.moderation.reported, isPresented: $showsReported) {
            Button("OK", role: .cancel) {}
        }
        .imasErrorAlert(String(localized: L10n.Notes.listOpenFailed), message: $errorMessage)
        .imasErrorAlert(Self.moderation.deleteFailedTitle, message: $withdrawError)
        .trackScreen("notes")
    }

    // MARK: - みんな

    @ViewBuilder
    private var everyone: some View {
        if isLoading && latest.isEmpty {
            quietLine(String(localized: L10n.Notes.listLoading))
        } else if let loadError, latest.isEmpty {
            quietLine(loadError)
        } else if latest.isEmpty {
            quietLine(String(localized: L10n.Notes.listEmptyEveryone))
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
                .contextMenu {
                    if !isMine(item) {
                        Button {
                            AppAnalytics.tap("notes.report")
                            if AuthService.shared.isSignedIn { reporting = item } else { showLogin = true }
                        } label: { Label(Self.moderation.reportAction, systemImage: "flag") }
                    }
                }
            }
        }
    }

    /// 自分のブログか。公開したものの id で見る (書き手の @ID が同じでも見る)。
    /// 読み込めていなければ通報シートが `GET /notes/:id/me` で確かめる。
    private func isMine(_ item: NoteService.Item) -> Bool {
        if myNoteIds.contains(item.id) { return true }
        if let mine = AuthService.shared.writerHandle, !mine.isEmpty, item.author.handle == mine { return true }
        return false
    }

    // MARK: - 自分

    @ViewBuilder
    private var own: some View {
        if !AuthService.shared.isSignedIn {
            ImasSignInPrompt(message: String(localized: L10n.Notes.listSignIn))
                .noteRow()
        } else if isLoading && mine.isEmpty && drafts.isEmpty {
            quietLine(String(localized: L10n.Notes.listLoading))
        } else if mine.isEmpty && drafts.isEmpty {
            quietLine(loadError ?? String(localized: L10n.Notes.listEmptyMine))
        } else {
            if !drafts.isEmpty {
                sectionLabel(String(localized: L10n.Notes.listDrafts))
                ForEach(drafts) { d in
                    Button { Task { await open(draft: d) } } label: {
                        NoteRow(kind: d.kind, title: d.title.isEmpty ? String(localized: L10n.Notes.listUntitled) : d.title,
                                preview: d.head.isEmpty ? nil : d.head,
                                byline: d.noteId == nil ? nil : String(localized: L10n.Notes.listRewriting), date: d.updatedAt)
                    }
                    .buttonStyle(.plain)
                    .noteRow()
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            Task {
                                await NoteService.deleteDraft(id: d.id)
                                await load()
                            }
                        } label: { Label(String(localized: L10n.Notes.listDeleteDraft), systemImage: "trash") }
                    }
                }
            }
            if !mine.isEmpty {
                sectionLabel(String(localized: L10n.Notes.listPublished))
                ForEach(mine) { item in
                    Button { Task { await open(note: item) } } label: {
                        NoteRow(kind: item.kind, title: item.title, preview: item.preview,
                                byline: item.status == "hidden" ? String(localized: L10n.Notes.listHidden) : nil,
                                date: item.publishedAt)
                    }
                    .buttonStyle(.plain)
                    .noteRow()
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) { withdrawing = item } label: {
                            Label(Self.moderation.deleteAction, systemImage: "trash")
                        }
                    }
                    .contextMenu {
                        if let url = URL(string: noteWebUrlFor(id: item.id)) {
                            Button { openURL(url) } label: { Label(String(localized: L10n.Notes.openPage), systemImage: "safari") }
                            ShareLink(item: url, subject: Text(item.title), message: Text(item.title)) {
                                Label(String(localized: L10n.Notes.share), systemImage: "square.and.arrow.up")
                            }
                        }
                        Button(role: .destructive) { withdrawing = item } label: {
                            Label(Self.moderation.deleteAction, systemImage: "trash")
                        }
                    }
                }
            }
        }
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(NotePaper.Font.label)
            .tracking(1)
            .foregroundStyle(NotePaper.ink3)
            .padding(.top, NotePaper.Space.sectionTop)
            .noteRow()
    }

    private func quietLine(_ text: String) -> some View {
        Text(text)
            .font(NotePaper.Font.body)
            .lineSpacing(6)
            .foregroundStyle(NotePaper.ink3)
            .padding(.vertical, NotePaper.Space.quiet)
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
                // 通報を自分のブログに出さないため。読めなくても一覧は出す (シートの側でも確かめる)。
                if AuthService.shared.isSignedIn, let m = try? await NoteService.mine() {
                    mine = m
                    myNoteIds = Set(m.map(\.id))
                }
            } else if AuthService.shared.isSignedIn {
                async let d = NoteService.drafts()
                async let m = NoteService.mine()
                (drafts, mine) = try await (d, m)
                myNoteIds = Set(mine.map(\.id))
            }
            loadError = nil
        } catch let f as NoteService.Failure {
            loadError = f.message
        } catch {
            loadError = noteRejectionMessage(status: 0, responseJson: "")
        }
    }

    private func withdraw(_ item: NoteService.Item) async {
        AppAnalytics.tap("notes.delete")
        do {
            try await NoteService.withdraw(id: item.id)
            await load()
        } catch let f as NoteService.Failure {
            withdrawError = f.message
        } catch {
            withdrawError = noteModerationRejectionMessage(status: 0, responseJson: "")
        }
    }

    private func open(draft d: NoteService.DraftItem) async {
        do {
            let full = try await NoteService.draft(id: d.id)
            editing = NoteEditorRequest(kind: full.kind, title: full.title, markdown: full.markdown,
                                        showIds: full.shows, noteId: full.noteId, draftId: full.id,
                                        draftUpdatedAt: full.updatedAt)
        } catch let f as NoteService.Failure {
            errorMessage = f.message
        } catch {}
    }

    private func open(note item: NoteService.Item) async {
        do {
            let full = try await NoteService.note(id: item.id)
            editing = NoteEditorRequest(kind: full.kind, title: full.title, markdown: full.markdown,
                                        showIds: full.shows, noteId: full.id)
        } catch let f as NoteService.Failure {
            errorMessage = f.message
        } catch {}
    }
}

/// ブログの通報シート。理由を 1 つ選び、詳しく書くのは任意 (お題の通報シートと同じ形)。
struct NoteReportSheet: View {
    let noteId: String
    let onReported: () -> Void

    private static var reasons: [NoteReportReason] { reasonsByLanguage.value }
    private static let reasonsByLanguage = PerLanguage { noteReportReasons() }
    private static var texts: NoteModerationTexts { textsByLanguage.value }
    private static let textsByLanguage = PerLanguage { noteModerationTexts() }

    @Environment(\.dismiss) private var dismiss
    @State private var reason = Self.reasons.first?.wire ?? "other"
    @State private var detail = ""
    @State private var isSending = false
    @State private var alreadyReported = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ImasFormPage {
                ImasSectionHeader(title: Self.texts.reportLead, tight: true)
                ImasCardList {
                    ForEach(Self.reasons, id: \.wire) { item in
                        ImasSelectableRow(title: item.label, isSelected: reason == item.wire, isSingle: true) {
                            reason = item.wire
                        }
                    }
                }
                ImasFormCard {
                    ImasFormTextArea(label: Self.texts.reportDetailLabel, imprint: nil, systemImage: nil,
                                     text: $detail, prompt: Self.texts.reportDetailPlaceholder, limit: 500)
                }
                if alreadyReported {
                    ImasNote(Self.texts.alreadyReported)
                }
                ImasButton(title: Self.texts.reportButton, role: .destructive, size: .large, isLoading: isSending) {
                    AppAnalytics.tap("notes.report.send")
                    Task { await send() }
                }
                .disabled(alreadyReported)
                ImasNote(Self.texts.reportRule)
            }
            .navigationTitle(Self.texts.reportTitle)
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.read(onClose: { dismiss() }))
            .imasErrorAlert(Self.texts.reportFailedTitle, message: $errorMessage)
        }
        .presentationDetents([.large])
        .interactiveDismissDisabled(isSending)
        .task {
            // 一覧で自分のものと分からなかったときのため、サーバにも訊く。
            guard let state = try? await NoteService.viewerState(id: noteId) else { return }
            if state.mine {
                errorMessage = noteModerationRejectionMessage(
                    status: 400, responseJson: #"{"error":"cannot report your own note"}"#)
            }
            alreadyReported = state.reported || state.mine
        }
    }

    private func send() async {
        isSending = true
        defer { isSending = false }
        do {
            try await NoteService.report(id: noteId, reason: reason, detail: detail)
            dismiss()
            onReported()
        } catch let f as NoteService.Failure {
            errorMessage = f.message
        } catch {
            errorMessage = noteModerationRejectionMessage(status: 0, responseJson: "")
        }
    }
}

/// ブログの一覧の 1 行。罫も飾りも置かず、種類と日付・題・書き出しだけ。
struct NoteRow: View {
    let kind: String
    let title: String
    let preview: String?
    let byline: String?
    let date: String

    var body: some View {
        VStack(alignment: .leading, spacing: NotePaper.Space.rowGap) {
            Text([noteKindLabel(wire: kind), Self.day(date)].filter { !$0.isEmpty }.joined(separator: "  ·  "))
                .font(NotePaper.Font.eyebrow)
                .tracking(0.8)
                .foregroundStyle(NotePaper.ink3)
            Text(title)
                .font(NotePaper.Font.title)
                .tracking(0.4)
                .foregroundStyle(NotePaper.ink)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            if let preview, !preview.isEmpty {
                Text(preview)
                    .font(NotePaper.Font.body)
                    .lineSpacing(5)
                    .foregroundStyle(NotePaper.ink2)
                    .lineLimit(2)
            }
            if let byline {
                Text(byline)
                    .font(NotePaper.Font.label)
                    .foregroundStyle(NotePaper.ink3)
            }
        }
        .padding(.vertical, NotePaper.Space.row)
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
                            NoteShowList(allowsNone: true, groups: true) { choice in
                                onStart(NoteEditorRequest(kind: option.wire, showIds: choice?.showIds ?? []))
                            }
                            .navigationTitle(String(localized: L10n.Notes.reportShowTitle))
                        } label: { kindRow(option) }
                    } else {
                        Button { onStart(NoteEditorRequest(kind: option.wire)) } label: { kindRow(option) }
                            .buttonStyle(.plain)
                    }
                }
            }
            .imasList()
            .navigationTitle(String(localized: L10n.Notes.startTitle))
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
    /// 同じライブの公演をまとめた行 (「DAY1・DAY2」) も出す (参戦レポの公演)。
    var groups = false
    let onPick: (NoteShowChoice?) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            NoteShowList(allowsNone: allowsNone, groups: groups) { option in
                onPick(option)
                dismiss()
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.read(onClose: { dismiss() }))
        }
    }
}

/// 参加を付けた公演の一覧 (開催済みでセトリが入っているものだけ)。ライブごとに見出しを立て、その下に公演を DAY1 → DAY2 の順に並べる
/// (行にライブ名を繰り返さない)。`groups` のときは見出しの下の先頭に「参加した N 公演をまとめて」の行を置き、
/// 1 タップで両日のレポにできる。並べ方・絞り込みはコアの `noteShowSections`。
struct NoteShowList: View {
    var allowsNone = false
    var groups = false
    let onPick: (NoteShowChoice?) -> Void

    @State private var candidates: [NoteShowCandidate] = []
    @State private var query = ""
    @State private var loaded = false

    var body: some View {
        List {
            if allowsNone {
                Section {
                    Button { onPick(nil) } label: {
                        ImasRow(title: String(localized: L10n.Notes.reportNoShow), leading: .icon("pencil.line"))
                    }
                    .buttonStyle(.plain)
                }
            }
            if loaded && candidates.isEmpty {
                ImasNote(String(localized: L10n.Notes.reportEmpty))
            }
            ForEach(noteShowSections(candidates: candidates, groups: groups, query: query), id: \.self) { section in
                ImasListSection(section.title) {
                    ForEach(section.rows, id: \.self) { row in
                        Button { onPick(row.choice) } label: {
                            ImasRow(title: row.title, subtitle: row.detail, trailing: .chevron)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .imasList()
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: String(localized: L10n.Notes.reportSearch))
        .task {
            candidates = await Self.reportableAttended()
            loaded = true
        }
    }

    /// 参加を付けた公演のうち、開催済みでセトリが入っているものだけ (規則はコアの `noteReportableShowIds`)。
    /// 開催前やセトリ未登録の公演はレポに付けても読む側に何も出ない。
    static func reportableAttended() async -> [NoteShowCandidate] {
        let attended = (try? await AppDatabase.shared.attendedShowOptionsAsync()) ?? []
        guard !attended.isEmpty,
              let store = try? await AppContainer.shared.coreSnapshot.loadedStore(),
              let ids = try? store.noteReportableShowIds(showIds: attended.map(\.id), today: JSTDay.today())
        else { return [] }
        let keep = Set(ids)
        return attended.filter { keep.contains($0.id) }.map(\.noteShowCandidate)
    }
}
