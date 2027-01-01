import PhotosUI
import SwiftUI

/// ノートを書く・書き直すシートを開くときの中身。
struct NoteEditorRequest: Identifiable {
    var kind: String
    var title: String = ""
    var markdown: String = ""
    /// 参戦レポの公演 (古い順)。
    var showIds: [String] = []
    /// 書き直す元のノート (新しく書くなら nil)。
    var noteId: String?
    /// 続きから書く下書き。
    var draftId: String?
    /// その下書きを最後に保存した時刻 (Web など別の端末が先に書き換えていたら気づくため)。
    var draftUpdatedAt: String?
    let id = UUID()
}

/// ノートを書く画面。
///
/// 静かな紙 1 枚に、題と本文を書く (`note_editor.html`)。広い余白・細い題・ゆったりした本文で、
/// 道具は本文を書いているときだけキーボードの上に出す (「Aa」でキーボードの代わりに書式のパネル、
/// 差し込みを押すと差し込みの道具)。保存の状態は上に小さく出すだけ。
/// 書いている途中は 2 秒止まるたびに下書きに残す (本人だけ・端末をまたぐ)。✓ で公開前のプレビューに
/// 切り替え (同じ紙面を書けなくして見せる)、そこで ✓ を押して初めて公開する。< で書く画面に戻る。
/// 公開の前に @ID を確かめ (`WriterHandleService.ensureBeforePublish`)、公開したら Web の URL を渡せる。
struct NoteWritingSheet: View {
    let request: NoteEditorRequest
    /// 公開した・下書きを残した (一覧を読み直す)。
    var onChange: () -> Void = {}

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var editor = NoteEditorBridge()
    @State private var kind = "free"
    @State private var showIds: [String] = []
    @State private var showLabel: String?
    @State private var draftId: String?
    @State private var draftUpdatedAt: String?
    /// 別の端末と書き換えがぶつかり、新しい下書きに分けたときの知らせ。
    @State private var forkedNotice: String?
    @State private var saveState: SaveState = .idle
    /// 書く手が止まるのを待つ間 (2 秒)。押し直すたびに取り消す。
    @State private var draftTask: Task<Void, Never>?
    /// 送っている最中の保存。取り消さず、次の保存はこれが終わってから (同じ下書きを続けて送ったとき、
    /// 前の保存の時刻を受け取る前に次を送ると、自分の保存とぶつかったと誤って下書きを分けてしまう)。
    @State private var savingTask: Task<Void, Never>?
    @State private var showsSaveFailed = false
    @State private var lastSaved: NoteService.Payload?
    @State private var isPublishing = false
    @State private var errorMessage: String?
    @State private var publishedId: String?
    /// 公開前のプレビュー中 (書けない紙面で見せている)。
    @State private var isPreviewing = false
    @State private var linkText: String?
    @State private var picker: Chooser?
    @State private var showsWebPrompt = false
    @State private var webInput = ""
    @State private var webProblem: String?
    @State private var units: [Unit] = []
    /// 最後に見えたキーボードの高さ (書式のパネルを同じ高さで出す)。
    @State private var keyboardHeight: CGFloat = 0
    /// 選んでいるセトリの差し込みの公演のセトリ (範囲のメニューに並べる)。
    @State private var rangeSongs: [String: [NoteSetlistSong]] = [:]
    /// セトリの曲を選ぶ公演 (公演を選ぶシートが閉じてから曲を選ぶシートを開く)。
    @State private var setlistShow: SetlistShowPick?
    /// 歌詞の引用で選んだ曲 (曲を選ぶシートが閉じてから行を選ぶシートを開く)。
    @State private var lyricsSong: Song?
    @State private var showsPhotoPicker = false
    @State private var photoItem: PhotosPickerItem?
    /// 画像を上げている間の進み具合 (0〜1)。上げていなければ nil。
    @State private var uploadProgress: Double?
    @State private var uploadError: String?
    private static var imageTexts: NoteImageTexts { imageTextsByLanguage.value }
    private static let imageTextsByLanguage = PerLanguage { noteImageTexts() }

    private enum SaveState: Equatable {
        case idle, saving, saved, failed
    }

    private enum Chooser: String, Identifiable {
        case song, idol, unit, setlist, show, lyrics
        var id: String { rawValue }
    }

    private struct SetlistShowPick: Identifiable {
        let showId: String
        let name: String
        var id: String { showId }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                NotePaper.bg.ignoresSafeArea()
                if let publishedId {
                    NotePublishedView(noteId: publishedId, title: editor.title) { dismiss() }
                } else {
                    NoteEditorWebView(bridge: editor)
                        .ignoresSafeArea(.container, edges: .bottom)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if publishedId == nil, !isPreviewing, editor.focused == "body" { tools }
            }
            .animation(.easeOut(duration: 0.2), value: editor.panel)
            .toolbar { header }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(NotePaper.bg, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .modifier(SubmitToolbar(enabled: publishedId == nil, isPreviewing: isPreviewing, canPreview: canPublish,
                                    isSubmitting: isPublishing, onCancel: close, onPreview: startPreview,
                                    onBack: endPreview, onSubmit: { Task { await publish() } }))
            .imasSavingOverlay(isPublishing, label: String(localized: L10n.Notes.editorPublishing))
            .imasSavingOverlay(uploadProgress != nil, label: Self.imageTexts.uploading, progress: uploadProgress)
            .imasErrorAlert(Self.imageTexts.failedTitle, message: $uploadError)
            .photosPicker(isPresented: $showsPhotoPicker, selection: $photoItem, matching: .images)
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                photoItem = nil
                Task { await upload(item) }
            }
            .imasErrorAlert(String(localized: L10n.Notes.editorPublishFailed), message: $errorMessage)
            .alert(String(localized: L10n.Notes.editorSaveFailedTitle), isPresented: $showsSaveFailed) {
                Button(String(localized: L10n.Notes.editorSaveFailedStay), role: .cancel) {}
                Button(String(localized: L10n.Notes.editorSaveFailedDiscard), role: .destructive) { dismiss() }
            } message: {
                Text(String(localized: L10n.Notes.editorSaveFailedMessage))
            }
            .alert(String(localized: L10n.Notes.editorForked), isPresented: Binding(get: { forkedNotice != nil }, set: { if !$0 { forkedNotice = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(forkedNotice ?? "")
            }
            .sheet(item: Binding(get: { linkText.map { LinkPick(text: $0) } }, set: { linkText = $0?.text })) { pick in
                ArticleLinkPicker(text: pick.text) { kind, id, display in
                    editor.insertLink(kind: kind, id: id, text: display)
                }
            }
            .sheet(item: $picker) { picker in pickerSheet(picker) }
            .sheet(item: $setlistShow) { pick in
                NoteSetlistSongPicker(showId: pick.showId, showName: pick.name) { json in editor.insertEmbeds(json: json) }
            }
            .sheet(item: $lyricsSong) { song in
                NoteLyricsQuoteSheet(song: song) { json in editor.insertEmbed(json: json) }
            }
            .alert(String(localized: L10n.Notes.editorWebTitle), isPresented: $showsWebPrompt) {
                TextField("https://", text: $webInput)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                Button(String(localized: L10n.Notes.editorInsert)) { insertWeb() }
                Button(String(localized: L10n.Common.actionCancel), role: .cancel) {}
            } message: {
                Text(webProblem ?? Self.imageTexts.webPromptHint)
            }
            .interactiveDismissDisabled(editor.isDirty && publishedId == nil)
        }
        .tint(NotePaper.ink)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification), perform: noteKeyboard)
        .task { await prepare() }
        .onChange(of: editor.json) { _, _ in scheduleDraft() }
        .onChange(of: editor.title) { _, _ in scheduleDraft() }
        .onChange(of: editor.linkRequest) { _, req in if let req { linkText = req.text } }
        .onChange(of: editor.metaTaps) { _, _ in picker = kind == "report" ? .show : nil }
        .onChange(of: kind) { _, _ in refreshMeta(); scheduleDraft() }
        .trackScreen("note_editor")
    }

    // MARK: - 頭

    @ToolbarContentBuilder
    private var header: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            VStack(spacing: NotePaper.Space.stack) {
                Menu {
                    Picker(String(localized: L10n.Notes.editorKind), selection: $kind) {
                        ForEach(noteKinds(), id: \.wire) { option in
                            Text(option.label).tag(option.wire)
                        }
                    }
                } label: {
                    HStack(spacing: NotePaper.Space.inline) {
                        Text(noteKindLabel(wire: kind))
                        Image(systemName: "chevron.down").font(NotePaper.Font.chevron)
                    }
                    .font(NotePaper.Font.body)
                    .foregroundStyle(NotePaper.ink2)
                }
                .disabled(isPreviewing)
                .accessibilityLabel(String(localized: L10n.Notes.editorKindA11y(kind: noteKindLabel(wire: kind))))
                Text(statusLine)
                    .font(NotePaper.Font.eyebrow)
                    .foregroundStyle(NotePaper.ink3)
                    .contentTransition(.opacity)
                    .animation(.easeOut(duration: 0.2), value: statusLine)
            }
        }
        // 戻る・進む。キーボードを閉じていても押せるよう、道具の帯でなく頭に置く (プレビュー中は出さない)。
        if publishedId == nil, !isPreviewing {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { editor.undo() } label: { Image(systemName: "arrow.uturn.backward") }
                    .disabled(!editor.canUndo)
                    .accessibilityLabel(String(localized: L10n.Notes.editorUndo))
                Button { editor.redo() } label: { Image(systemName: "arrow.uturn.forward") }
                    .disabled(!editor.canRedo)
                    .accessibilityLabel(String(localized: L10n.Notes.editorRedo))
            }
        }
    }

    /// 保存の状態と文字数。小さく静かに。プレビュー中はまだ公開していないことを出す。
    private var statusLine: String {
        if isPreviewing { return String(localized: L10n.Notes.editorPreviewing) }
        let count = noteCharCount(markdown: editor.markdown)
        let state: String = switch saveState {
        case .idle: draftId == nil ? "" : String(localized: L10n.Notes.editorDraft)
        case .saving: String(localized: L10n.Notes.editorSaving)
        case .saved: String(localized: L10n.Notes.editorSaved)
        case .failed: String(localized: L10n.Notes.editorSaveFailedTitle)
        }
        let chars = count > 0 ? String(localized: L10n.Notes.editorChars(chars: count.formatted())) : ""
        let uploading = editor.pendingImages > 0 ? "\(Self.imageTexts.uploading)…" : ""
        return [uploading.isEmpty ? state : uploading, chars].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private var canPublish: Bool {
        !isPublishing && editor.pendingImages == 0 && !editor.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !editor.markdown.isEmpty
    }

    // MARK: - 道具 (本文を書いているときだけ)

    /// キーボードの上の帯。差し込みを選んでいる間は差し込みの道具 (セトリなら何曲目から何曲目か・上下・下に書く)、
    /// ほかは書く道具。「Aa」でキーボードの代わりに書式のパネル (キーボードと同じ高さ) を出す。
    private var tools: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                if let embed = editor.embed { embedTools(embed) } else { writeTools }
            }
            .padding(.horizontal, NotePaper.Space.toolsH)
            .padding(.vertical, NotePaper.Space.toolsV)
            if editor.panel, editor.embed == nil {
                NoteFormatPanel(block: editor.block, align: editor.align, bold: editor.bold,
                                canMoveUp: editor.canMoveUp, canMoveDown: editor.canMoveDown,
                                onBlock: { editor.setBlock($0) }, onAlign: { editor.setAlign($0) },
                                onBold: { editor.toggleBold() }, onRule: { editor.insertRule() },
                                onMove: { editor.moveBlock($0) })
                    .frame(height: panelHeight)
                    .transition(.move(edge: .bottom))
            }
        }
        .background(NotePaper.bg.ignoresSafeArea(edges: .bottom))
        .transition(.opacity)
    }

    /// キーボードの高さを覚える (下がるときと、外付けのキーボードで帯だけのときは覚え直さない)。
    private func noteKeyboard(_ note: Notification) {
        guard let frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect,
              let screen = Self.keyWindow?.screen else { return }
        let visible = screen.bounds.maxY - frame.minY
        if visible > NotePaper.Space.keyMax { keyboardHeight = visible }
    }

    private var writeTools: some View {
        Group {
            NoteFormatToggle(isOpen: editor.panel) { editor.setPanel(!editor.panel) }
            NoteToolButton(symbol: "bold", label: String(localized: L10n.Notes.formatBold), on: editor.bold) { editor.toggleBold() }
            if editor.inLink {
                NoteToolButton(symbol: "link.badge.plus", label: String(localized: L10n.Notes.editorUnlink), on: true) { editor.removeLink() }
            } else {
                NoteToolButton(symbol: "link", label: String(localized: L10n.Notes.editorLink)) { editor.beginLink() }
            }
            insertMenu
            Spacer(minLength: 0)
            NoteToolButton(symbol: "keyboard.chevron.compact.down", label: String(localized: L10n.Notes.editorCloseKeyboard)) { closeTools() }
        }
    }

    private func embedTools(_ embed: NoteEditorBridge.SelectedEmbed) -> some View {
        Group {
            if embed.kind == "setlist", let from = embed.from, let to = embed.to {
                NoteSetlistRangeBar(from: from, to: to,
                                    songs: (rangeSongs[embed.id] ?? []).map { .init(no: Int($0.position), title: $0.title) }) { end, no in
                    Task { await pickRange(embed, end: end, no: no) }
                }
                .task(id: embed.id) { await loadRangeSongs(embed.id) }
            }
            Spacer(minLength: 0)
            NoteToolButton(symbol: "arrow.up", label: String(localized: L10n.Notes.editorMoveUp), enabled: editor.canMoveUp) { editor.moveBlock(-1) }
            NoteToolButton(symbol: "arrow.down", label: String(localized: L10n.Notes.editorMoveDown), enabled: editor.canMoveDown) { editor.moveBlock(1) }
            NoteToolButton(symbol: "arrow.turn.down.left", label: String(localized: L10n.Notes.editorWriteBelow)) { editor.writeBelow() }
            NoteToolButton(symbol: "keyboard.chevron.compact.down", label: String(localized: L10n.Notes.editorCloseKeyboard)) { closeTools() }
        }
    }

    /// 書式のパネルの高さ。キーボードと同じ (ホームの印の所はパネルの外の紙が埋める)。
    private var panelHeight: CGFloat {
        guard keyboardHeight > 0 else { return NotePaper.Space.panelFallback }
        return keyboardHeight - (Self.keyWindow?.safeAreaInsets.bottom ?? 0)
    }

    private static var keyWindow: UIWindow? {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows).first(where: \.isKeyWindow)
    }

    private func closeTools() {
        editor.dismissKeyboard()
    }

    private func loadRangeSongs(_ showId: String) async {
        guard rangeSongs[showId] == nil else { return }
        rangeSongs[showId] = await NoteSetlistSongPicker.songs(showId: showId)
    }

    /// セトリの差し込みの始めか終わりを替える (範囲の決まりと差し込みの中身はコア)。
    private func pickRange(_ embed: NoteEditorBridge.SelectedEmbed, end: Bool, no: Int) async {
        guard let from = embed.from, let to = embed.to, let songs = rangeSongs[embed.id], !songs.isEmpty else { return }
        let range = noteSetlistRangePick(current: NoteSetlistRange(from: UInt32(from), to: UInt32(to)), end: end,
                                         value: UInt32(max(no, 1)), count: UInt32(songs.count))
        guard Int(range.from) != from || Int(range.to) != to else { return }
        let name = await Self.showName(embed.id) ?? ""
        AppAnalytics.tap("note_editor.setlist_range")
        editor.replaceEmbed(json: noteSetlistRangeBlockJson(songs: songs, showId: embed.id, range: range,
                                                            hidden: embed.hidden, showName: name))
    }

    private var insertMenu: some View {
        Menu {
            Button { picker = .song } label: { Label(String(localized: L10n.Notes.insertSong), systemImage: "music.note") }
            Button { picker = .idol } label: { Label(String(localized: L10n.Notes.insertIdol), systemImage: "person") }
            Button { picker = .unit } label: { Label(String(localized: L10n.Notes.insertUnit), systemImage: "person.3") }
            Button { picker = .setlist } label: { Label(String(localized: L10n.Notes.insertSetlist), systemImage: "list.number") }
            Button { picker = .lyrics } label: { Label(String(localized: L10n.Notes.insertLyrics), systemImage: "text.quote") }
            Button { showsPhotoPicker = true } label: { Label(Self.imageTexts.menuLabel, systemImage: "photo.on.rectangle") }
            Button {
                webInput = ""
                webProblem = nil
                showsWebPrompt = true
            } label: { Label(String(localized: L10n.Notes.insertUrl), systemImage: "link") }
        } label: {
            Image(systemName: "plus")
                .font(NotePaper.Font.tool(on: false))
                .foregroundStyle(NotePaper.ink3)
                .frame(width: NotePaper.Space.toolWidth, height: NotePaper.Space.toolHeight)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(String(localized: L10n.Notes.editorInsert))
    }

    private struct LinkPick: Identifiable {
        let text: String
        var id: String { text }
    }

    // MARK: - 選ぶ画面

    @ViewBuilder
    private func pickerSheet(_ p: Chooser) -> some View {
        switch p {
        case .song:
            SongSearchPickerView(title: String(localized: L10n.Notes.insertSongTitle)) { songs in
                Task { await insertSongs(songs.map(\.id)) }
            }
            .environment(AppDatabase.shared)
        case .idol:
            IdolPickerView(title: String(localized: L10n.Notes.insertIdol), mode: .single) { ids in
                Task { for id in ids { insert(kind: "idol", id: id, name: await ArticleNameBook.shared.name(kind: "idol", id: id) ?? id) } }
            }
            .environment(AppDatabase.shared)
        case .unit:
            UnitMultiPickerView(selected: [], units: units, title: String(localized: L10n.Notes.insertUnit)) { ids in
                for u in units where ids.contains(u.id) { insert(kind: "unit", id: u.id, name: u.name) }
            }
        case .lyrics:
            SongSearchPickerView(title: String(localized: L10n.Notes.insertLyricsTitle)) { songs in
                guard let song = songs.first else { return }
                // 曲を選ぶシートが閉じきってから行を選ぶシートを開く (シートの上にシートを重ねない)。
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(350))
                    lyricsSong = song
                }
            }
            .environment(AppDatabase.shared)
        case .setlist:
            NoteShowPicker(title: String(localized: L10n.Notes.insertSetlistTitle)) { option in
                guard let option, let id = option.showIds.first else { return }
                // 公演を選ぶシートが閉じきってから曲を選ぶシートを開く (シートの上にシートを重ねない)。
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(350))
                    setlistShow = SetlistShowPick(showId: id, name: option.label)
                }
            }
        case .show:
            NoteShowPicker(title: String(localized: L10n.Notes.reportShowTitle), allowsNone: true, groups: true) { option in
                showIds = option?.showIds ?? []
                showLabel = option?.label
                refreshMeta()
                scheduleDraft()
            }
        }
    }

    /// 曲は曲のカード (ジャケ・歌った人・試聴) で差し込む。セトリの 1 曲と同じ見た目。
    private func insertSongs(_ ids: [String]) async {
        for card in await Self.songCards(ids) { editor.insertEmbed(json: noteSongBlockJson(song: card)) }
    }

    /// 曲のカードの中身 (選んだ順。見つからない曲は飛ばす)。
    static func songCards(_ ids: [String]) async -> [NoteSong] {
        guard !ids.isEmpty, let store = try? await AppContainer.shared.coreSnapshot.loadedStore() else { return [] }
        return (try? store.noteSongs(songIds: ids)) ?? []
    }

    private func insert(kind: String, id: String, name: String) {
        editor.insertEmbed(json: noteEmbedBlockJson(kind: kind, id: id, from: nil, to: nil, name: name))
    }

    /// 選んだ写真を縮めて上げ、返った URL を差し込む。
    private func upload(_ item: PhotosPickerItem) async {
        AppAnalytics.tap("note_editor.image")
        uploadProgress = 0
        defer { uploadProgress = nil }
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else {
                uploadError = noteImageRejectionMessage(status: 400, responseJson: "")
                return
            }
            let url = try await NoteService.uploadImage(data) { p in
                Task { @MainActor in if uploadProgress != nil { uploadProgress = p } }
            }
            editor.insertEmbed(json: noteEmbedBlockJson(kind: "web", id: url, from: nil, to: nil, name: url))
        } catch let f as NoteService.Failure {
            uploadError = f.message
        } catch {
            uploadError = noteImageRejectionMessage(status: 400, responseJson: "")
        }
    }

    /// 書く面に貼られた画像 (仮の枠 `id` が置いてある) を上げ、上がったら枠の所に差し込む。
    /// 書き続けられるよう、上げている間も画面は塞がない (進み具合は枠と帯の一行で見せる)。
    private func uploadPasted(id: String, data: Data) async {
        AppAnalytics.tap("note_editor.image_paste")
        do {
            let url = try await NoteService.uploadImage(data) { _ in }
            editor.fillImage(id: id, json: noteEmbedBlockJson(kind: "web", id: url, from: nil, to: nil, name: url))
        } catch let f as NoteService.Failure {
            editor.cancelImage(id: id)
            uploadError = f.message
        } catch {
            editor.cancelImage(id: id)
            uploadError = noteImageRejectionMessage(status: 400, responseJson: "")
        }
    }

    private func insertWeb() {
        let check = noteWebUrlCheck(input: webInput)
        guard let url = check.url else {
            webProblem = check.problem
            // もう一度出して直してもらう (アラートは押すと閉じる)。
            Task { @MainActor in showsWebPrompt = true }
            return
        }
        editor.insertEmbed(json: noteEmbedBlockJson(kind: "web", id: url, from: nil, to: nil, name: url))
    }

    // MARK: - 読み込み

    private func prepare() async {
        editor.onPasteImage = { id, data in Task { await uploadPasted(id: id, data: data) } }
        kind = request.kind
        showIds = request.showIds
        draftId = request.draftId
        draftUpdatedAt = request.draftUpdatedAt
        if !request.showIds.isEmpty { showLabel = await Self.showsLabel(request.showIds) }
        let names = await Self.embedNames(request.markdown)
        var songs: [NoteSetlistSong] = []
        for showId in noteSetlistSongShows(markdown: request.markdown) {
            songs += await NoteSetlistSongPicker.songs(showId: showId)
        }
        let cards = await Self.songCards(noteEmbeddedSongIds(markdown: request.markdown))
        editor.load(title: request.title, json: noteEditorJson(markdown: request.markdown, names: names, songs: songs, cards: cards))
        lastSaved = payload
        refreshMeta()
        if request.title.isEmpty { editor.focusTitle() }
        units = (try? await AppContainer.shared.unitReading.allUnits()) ?? []
    }

    private func refreshMeta() {
        var parts = [noteKindLabel(wire: kind)]
        if kind == "report" { parts.append(showLabel ?? String(localized: L10n.Notes.reportPickShow)) }
        editor.setMeta(parts.joined(separator: "  ·  "))
    }

    /// 差し込みの名前を引く (曲名・公演名など)。
    static func embedNames(_ markdown: String) async -> [NoteEmbedName] {
        var out: [NoteEmbedName] = []
        for ref in noteEmbeds(markdown: markdown) {
            // セトリは公演の名前、歌詞は曲の名前で引く (対応はコア)。
            let nameKind = noteEmbedNameKind(kind: ref.kind)
            let name: String? = switch nameKind {
            case "show": await showName(ref.id)
            default: await ArticleNameBook.shared.name(kind: nameKind, id: ref.id)
            }
            if let name { out.append(NoteEmbedName(kind: ref.kind, id: ref.id, name: name)) }
        }
        return out
    }

    /// 付けた公演の呼び名 (同じライブの公演は「ライブ名 DAY1・DAY2」の 1 つに。規則はコア)。
    static func showsLabel(_ ids: [String]) async -> String? {
        var candidates: [NoteShowCandidate] = []
        for id in ids {
            guard let show = try? await AppContainer.shared.showReading.show(id: id) else { continue }
            let event = try? await AppContainer.shared.eventReading.event(id: show.eventId)
            candidates.append(NoteShowCandidate(id: show.id, eventId: show.eventId, eventName: event?.name ?? "",
                                                showName: show.name, date: show.date))
        }
        let label = noteShowsLabel(selected: candidates)
        return label.isEmpty ? nil : label
    }

    static func showName(_ id: String) async -> String? {
        guard let show = try? await AppContainer.shared.showReading.show(id: id) else { return nil }
        let event = try? await AppContainer.shared.eventReading.event(id: show.eventId)
        return showDisplayTitle(eventName: event?.name ?? "", showName: show.name, date: show.date)
    }

    // MARK: - 下書き

    private var payload: NoteService.Payload {
        NoteService.Payload(kind: kind, title: editor.title.trimmingCharacters(in: .whitespacesAndNewlines),
                            markdown: editor.markdown, showIds: kind == "report" ? showIds : [], noteId: request.noteId)
    }

    /// 書いている途中は 2 秒止まったら下書きに残す (題か本文があるときだけ)。
    private func scheduleDraft() {
        guard publishedId == nil, AuthService.shared.isSignedIn else { return }
        let p = payload
        guard p != lastSaved, !(p.title.isEmpty && p.markdown.isEmpty) else { return }
        draftTask?.cancel()
        draftTask = Task {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            await enqueueSave(p)
        }
    }

    /// 保存を 1 本ずつ順に送る。
    private func enqueueSave(_ p: NoteService.Payload) async {
        let previous = savingTask
        let task = Task {
            await previous?.value
            guard p != lastSaved else { return }
            await saveDraft(p)
        }
        savingTask = task
        await task.value
    }

    private func saveDraft(_ p: NoteService.Payload) async {
        saveState = .saving
        do {
            let saved = try await NoteService.saveDraft(p, draftId: draftId, baseUpdatedAt: draftUpdatedAt)
            draftId = saved.id
            draftUpdatedAt = saved.updatedAt
            if let message = saved.forkedMessage { forkedNotice = message }
            lastSaved = p
            saveState = .saved
            onChange()
        } catch {
            saveState = .failed
        }
    }

    /// 閉じる。書きかけは下書きに残してから閉じる (捨てるかどうかは聞かない。一覧から消せる)。
    private func close() {
        draftTask?.cancel()
        let p = payload
        guard publishedId == nil, p != lastSaved, !(p.title.isEmpty && p.markdown.isEmpty), AuthService.shared.isSignedIn else {
            dismiss()
            return
        }
        Task {
            await enqueueSave(p)
            // 残せなかったら閉じない (閉じると書いたものが消える)。
            if saveState == .failed { showsSaveFailed = true } else { dismiss() }
        }
    }

    // MARK: - プレビューと公開

    /// 公開の前に、読む人に見える形で見せる。書けない問題があればここで止める (公開はまだしない)。
    private func startPreview() {
        let p = payload
        if let problem = notePublishProblem(title: p.title, markdown: p.markdown) {
            errorMessage = problem
            return
        }
        AppAnalytics.tap("note_editor.preview")
        editor.setReadOnly(true)
        withAnimation(.easeOut(duration: 0.2)) { isPreviewing = true }
    }

    private func endPreview() {
        editor.setReadOnly(false)
        withAnimation(.easeOut(duration: 0.2)) { isPreviewing = false }
    }

    private func publish() async {
        draftTask?.cancel()
        // 送っている最中の下書きの保存を待つ (公開で消す下書きと行き違わないように)。
        await savingTask?.value
        let p = payload
        if let problem = notePublishProblem(title: p.title, markdown: p.markdown) {
            errorMessage = problem
            endPreview()
            return
        }
        guard await WriterHandleService.ensureBeforePublish() != nil else { return }
        isPublishing = true
        defer { isPublishing = false }
        do {
            let id = try await NoteService.publish(p, draftId: draftId)
            editor.isDirty = false
            editor.dismissKeyboard()
            withAnimation(.easeOut(duration: 0.25)) { publishedId = id }
            onChange()
        } catch let failure as NoteService.Failure {
            errorMessage = failure.message
        } catch {
            errorMessage = noteRejectionMessage(status: 0, responseJson: "")
        }
    }
}

/// 書いている間は × と ✓ (✓ はプレビューへ)。プレビュー中は < (書き直す) と ✓ (公開する)。
/// 公開したあとは出さない。種類は 1 つのツールバーの中で替える (付け分けると書く面の WebView が作り直されて
/// 書いたものが消える)。
private struct SubmitToolbar: ViewModifier {
    let enabled: Bool
    let isPreviewing: Bool
    let canPreview: Bool
    let isSubmitting: Bool
    let onCancel: () -> Void
    let onPreview: () -> Void
    let onBack: () -> Void
    let onSubmit: () -> Void

    func body(content: Content) -> some View {
        content.imasSheetToolbar(kind)
    }

    private var kind: ImasSheetToolbarKind? {
        guard enabled else { return nil }
        return isPreviewing
            ? .review(isSubmitting: isSubmitting, onBack: onBack, onSubmit: onSubmit)
            : .preview(canPreview: canPreview, onCancel: onCancel, onPreview: onPreview)
    }
}

/// 公開したあと。静かに URL と共有だけ。
private struct NotePublishedView: View {
    let noteId: String
    let title: String
    let onClose: () -> Void

    @Environment(\.openURL) private var openURL

    var body: some View {
        let url = URL(string: noteWebUrlFor(id: noteId))
        VStack(alignment: .leading, spacing: 0) {
            Text(String(localized: L10n.Notes.published))
                .font(NotePaper.Font.small)
                .tracking(1)
                .foregroundStyle(NotePaper.ink3)
                .padding(.bottom, NotePaper.Space.doneNote)
            Text(title)
                .font(NotePaper.Font.display)
                .tracking(0.6)
                .foregroundStyle(NotePaper.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, NotePaper.Space.doneTitle)
            if let url {
                Text(url.absoluteString)
                    .font(NotePaper.Font.small)
                    .foregroundStyle(NotePaper.ink2)
                    .textSelection(.enabled)
                    .padding(.bottom, NotePaper.Space.doneURL)
                HStack(spacing: NotePaper.Space.doneActions) {
                    ShareLink(item: url, subject: Text(title), message: Text(title)) {
                        Text(String(localized: L10n.Notes.share))
                    }
                    Button(String(localized: L10n.Notes.openPage)) { openURL(url) }
                    Spacer()
                    Button(String(localized: L10n.Common.actionClose), action: onClose)
                }
                .font(NotePaper.Font.action)
                .foregroundStyle(NotePaper.ink)
                .buttonStyle(.plain)
            }
            Spacer()
        }
        .padding(.horizontal, NotePaper.Space.doneSide)
        .padding(.top, NotePaper.Space.doneTop)
        .frame(maxWidth: 640, maxHeight: .infinity, alignment: .topLeading)
    }
}
