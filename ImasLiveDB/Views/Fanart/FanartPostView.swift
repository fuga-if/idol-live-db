import PhotosUI
import SwiftUI

/// ファンアートの投稿 (3 段: ① 絵を選ぶ ② タグ・題・ひとこと・元の投稿 ③ 確認)。
///
/// 開いていたアイドル・曲・公演が最初から入る。ログインしていなければログインへ、
/// 作者登録が無ければ先に作者登録 (名前・pixiv・X・ルールへの同意)。
/// 入力の規則 (上限・URL・同意) と絵の大きさはコア (`fanartCheckDraft` / `fanartImagePlan`)。
struct FanartPostView: View {
    let prefill: FanartPrefill
    var onPosted: () -> Void = {}

    @Environment(AppDatabase.self) private var database
    @Environment(\.dismiss) private var dismiss

    private enum Gate: Equatable { case checking, signIn, register, ready, unavailable, failed }
    @State private var gate: Gate = .checking
    @State private var step = 0

    @State private var photo: PhotosPickerItem?
    @State private var showPhotoPicker = false
    @State private var prepareTask: Task<Void, Never>?
    @State private var prepared: FanartImagePrep.Prepared?
    @State private var preview: UIImage?
    @State private var isPreparing = false
    @State private var imageError: String?

    @State private var idolIds: [String]
    @State private var songIds: [String]
    @State private var showIds: [String]
    @State private var tags = FanartTags()
    @State private var title = ""
    @State private var caption = ""
    @State private var sourceUrl = ""
    @State private var agreedOwnWork = false
    @State private var agreedContent = false

    @State private var showIdolPicker = false
    @State private var showSongPicker = false
    @State private var isPosting = false
    @State private var errorMessage: String?
    @State private var postedMessage: String?
    @State private var confirmDiscard = false

    private var session: FanartSession { FanartSession.shared }

    #if DEBUG
    /// 見た目確認のハーネスが渡す (段と見本の絵)。
    private var previewStep = 0
    private var previewImage: Data?

    init(prefill: FanartPrefill, previewStep: Int, previewImage: Data?) {
        self.init(prefill: prefill)
        self.previewStep = previewStep
        self.previewImage = previewImage
    }
    #endif

    init(prefill: FanartPrefill, onPosted: @escaping () -> Void = {}) {
        self.prefill = prefill
        self.onPosted = onPosted
        _idolIds = State(initialValue: prefill.idolIds)
        _songIds = State(initialValue: prefill.songIds)
        _showIds = State(initialValue: prefill.showIds)
    }

    private var check: FanartDraftCheck {
        fanartCheckDraft(input: FanartDraftInput(
            idolCount: UInt32(idolIds.count), songCount: UInt32(songIds.count), showCount: UInt32(showIds.count),
            title: title, caption: caption, sourceUrl: sourceUrl,
            agreedOwnWork: agreedOwnWork, agreedContent: agreedContent))
    }

    /// ② の欄で直せる注意 (同意は ③ で付ける)。
    private var tagIssues: [FanartDraftIssue] { check.issues.filter { $0 != .notAgreed } }

    private var isDirty: Bool {
        prepared != nil || !title.isEmpty || !caption.isEmpty || !sourceUrl.isEmpty
    }

    var body: some View {
        NavigationStack {
            Group {
                switch gate {
                case .checking:
                    ImasLoadingState()
                case .signIn:
                    signInPage
                case .register:
                    FanartArtistRegistration { gate = .ready }
                case .ready:
                    steps
                case .unavailable:
                    ImasEmptyState(systemImage: "paintpalette", title: "ファンアートの投稿は準備中です",
                                   message: "もうしばらくお待ちください。")
                case .failed:
                    ImasEmptyState(.failed, title: "読み込めませんでした", actionTitle: "もう一度") {
                        Task { await checkGate() }
                    }
                }
            }
            .background(DS.bg)
            .navigationTitle(gate == .register ? "作者登録" : "ファンアートを投稿")
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.submit(
                canSubmit: gate == .ready && step == 2 && check.canSubmit && prepared != nil && !isPosting,
                isSubmitting: isPosting,
                onCancel: { isDirty ? (confirmDiscard = true) : dismiss() },
                onSubmit: { Task { await submit() } }
            ))
            .imasSavingOverlay(isPosting, label: "送信中")
            .imasErrorAlert("送信できませんでした", message: $errorMessage)
            .imasDiscardConfirmation(isPresented: $confirmDiscard) { dismiss() }
            .interactiveDismissDisabled(isDirty)
            .alert("投稿しました", isPresented: Binding(get: { postedMessage != nil }, set: { if !$0 { postedMessage = nil } })) {
                Button("OK") { onPosted(); dismiss() }
            } message: {
                Text(postedMessage ?? "")
            }
            .sheet(isPresented: $showIdolPicker) {
                IdolPickerView(title: "アイドル", mode: .multi, selected: Set(idolIds)) { picked in
                    // 前から付いていた順を保ち、増えた分を後ろに足す。
                    idolIds = idolIds.filter(picked.contains) + picked.subtracting(idolIds).sorted()
                    resolveTags()
                }
            }
            .sheet(isPresented: $showSongPicker) {
                SongSearchPickerView { songs in
                    for song in songs where !songIds.contains(song.id) { songIds.append(song.id) }
                    resolveTags()
                }
            }
            .onChange(of: photo) { _, item in
                guard let item else { return }
                // 同じ写真を選び直しても読み直せるように、選んだ値はすぐ空に戻す。
                // 続けて選んだら前の読み込みは止め、最後に選んだものだけを使う。
                photo = nil
                prepareTask?.cancel()
                prepareTask = Task { await prepare(item) }
            }
            .onChange(of: AuthService.shared.isSignedIn) { _, _ in Task { await checkGate() } }
            .task {
                resolveTags()
                await checkGate()
                #if DEBUG
                if let previewImage, let result = try? FanartImagePrep.prepare(previewImage) {
                    prepared = result
                    preview = UIImage(data: result.thumb)
                    title = "春の帰り道"
                    sourceUrl = "https://www.pixiv.net/artworks/123456"
                    agreedOwnWork = true
                }
                step = previewStep
                #endif
            }
        }
        .trackScreen("fanart_post")
    }

    // MARK: - 入口

    private var signInPage: some View {
        ImasFormPage {
            ImasSetupHeader(systemImage: "paintpalette", title: "ログインして投稿",
                            message: "ファンアートは、描いた本人がログインして投稿します。見るだけならログインは要りません。")
            AppleSignInButton()
        }
    }

    private func checkGate() async {
        guard session.isSignedIn else { gate = .signIn; return }
        if gate != .ready { gate = .checking }
        do {
            gate = try await session.reloadArtist() == nil ? .register : .ready
        } catch {
            gate = FanartUnavailable.matches(error) ? .unavailable : .failed
        }
    }

    // MARK: - 段

    private var steps: some View {
        ImasFormPage {
            ImasStepIndicator(labels: ["絵", "タグ", "確認"], current: step) { step = $0 }
                .padding(.vertical, DS.Space.gap)
            switch step {
            case 0: imageStep
            case 1: tagStep
            default: confirmStep
            }
            if step < 2 {
                ImasButton(title: "次へ", role: .primary, size: .large, fillsWidth: true) {
                    withAnimation(.imasStandard) { step += 1 }
                }
                .disabled(step == 0 ? prepared == nil : !tagIssues.isEmpty)
            }
        }
    }

    @ViewBuilder
    private var imageStep: some View {
        Button { showPhotoPicker = true } label: {
            if let preview, let prepared {
                ImasFanartThumb(url: nil, localImage: preview,
                                aspect: CGFloat(prepared.thumbHeight) / CGFloat(max(1, prepared.thumbWidth)),
                                accessibilityLabel: "選んだ絵。押すと選び直せます")
            } else {
                ImasFormCard {
                    ImasFormField(label: "絵", imprint: "IMAGE", systemImage: "photo") {
                        HStack(spacing: DS.Space.gap) {
                            Text(isPreparing ? "読み込み中…" : "写真から絵を選ぶ")
                            Spacer(minLength: DS.Space.gap)
                            ImasRowChevron()
                        }
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(isPreparing)
        .photosPicker(isPresented: $showPhotoPicker, selection: $photo, matching: .images, preferredItemEncoding: .current)
        if let imageError {
            ImasNotice(kind: .warning, message: imageError)
        }
        ImasNote(prepared == nil
                 ? "自分で描いた絵だけを投稿できます。送る前にアプリで描き直し、撮影した場所などの情報は消します。"
                 : "押すと選び直せます。送る前にアプリで描き直し、撮影した場所などの情報は消します。")
    }

    @ViewBuilder
    private var tagStep: some View {
        ImasFormCard {
            ImasFormField(label: "描いたアイドル", imprint: "IDOL", systemImage: "person") {
                FlowLayout(spacing: DS.Space.gap) {
                    ForEach(tags.idols) { idol in
                        ImasFanartTag(text: idol.name,
                                      kind: .idol(iconLabel: idol.shortName,
                                                  imageURL: CustomImageService.shared.imageURL(for: idol.id)),
                                      seed: idol.color, brand: BrandColors.hex(for: idol.brandId)) {
                            idolIds.removeAll { $0 == idol.id }
                            resolveTags()
                        }
                    }
                    addButton("アイドル") { showIdolPicker = true }
                }
            }
            ImasFormField(label: "曲 (なくてもよい)", imprint: "SONG", systemImage: "music.note") {
                FlowLayout(spacing: DS.Space.gap) {
                    ForEach(tags.songs) { song in
                        ImasFanartTag(text: song.title, kind: .song, brand: BrandColors.hex(for: song.brandId)) {
                            songIds.removeAll { $0 == song.id }
                            resolveTags()
                        }
                    }
                    addButton("曲") { showSongPicker = true }
                }
            }
            if !tags.shows.isEmpty {
                ImasFormField(label: "公演", imprint: "SHOW", systemImage: "ticket") {
                    FlowLayout(spacing: DS.Space.gap) {
                        ForEach(tags.shows, id: \.show.id) { entry in
                            ImasFanartTag(text: entry.title, kind: .show, brand: entry.brandHex) {
                                showIds.removeAll { $0 == entry.show.id }
                                resolveTags()
                            }
                        }
                    }
                }
            }
        }
        ImasFormCard {
            ImasFormTextField(label: "題 (なくてもよい)", imprint: "TITLE", text: $title, prompt: "題",
                              error: issueText(for: { if case .titleTooLong = $0 { true } else { false } }))
            ImasFormTextArea(label: "ひとこと (なくてもよい)", imprint: "NOTE", text: $caption,
                             prompt: "描いたときのことなど", limit: Int(fanartUploadLimits().captionMax))
            ImasFormTextField(label: "元の投稿の URL (なくてもよい)", imprint: "SOURCE", systemImage: "link",
                              text: $sourceUrl, prompt: "pixiv・X・Bluesky の投稿の URL",
                              error: issueText(for: { $0 == .sourceUrlInvalid }), keyboard: .URL)
        }
        ForEach(tagIssues.filter { issue in
            if case .titleTooLong = issue { return false }
            return issue != .sourceUrlInvalid
        }, id: \.self) { issue in
            ImasNotice(kind: .warning, message: fanartDraftIssueMessage(issue: issue))
        }
        ImasNote("元の投稿を入れておくと、作品のページから pixiv や X の投稿へ飛べます。")
    }

    @ViewBuilder
    private var confirmStep: some View {
        if let preview, let prepared {
            ImasFanartThumb(url: nil, localImage: preview,
                            aspect: CGFloat(prepared.thumbHeight) / CGFloat(max(1, prepared.thumbWidth)))
        }
        if !tags.isEmpty {
            FlowLayout(spacing: DS.Space.gap) {
                ForEach(tags.idols) { idol in
                    ImasFanartTag(text: idol.name,
                                  kind: .idol(iconLabel: idol.shortName, imageURL: CustomImageService.shared.imageURL(for: idol.id)),
                                  seed: idol.color, brand: BrandColors.hex(for: idol.brandId))
                }
                ForEach(tags.songs) { song in
                    ImasFanartTag(text: song.title, kind: .song, brand: BrandColors.hex(for: song.brandId))
                }
                ForEach(tags.shows, id: \.show.id) { entry in
                    ImasFanartTag(text: entry.title, kind: .show, brand: entry.brandHex)
                }
            }
        }
        if let t = check.title { Text(t).imasText(.cardTitle) }
        ImasFormCard {
            ImasFormToggle(label: "確認", imprint: "CHECK",
                           title: "自分で描いた絵です。公式の画像・ゲーム画面のトレースや加工、AI 生成ではありません",
                           isOn: $agreedOwnWork)
            ImasFormToggle(label: "確認", imprint: "CHECK",
                           title: "成人向け・実在の演者を描いたものではありません",
                           isOn: $agreedContent)
        }
        NavigationLink { TermsOfServiceView() } label: {
            ImasFormCard {
                ImasFormField(label: "利用規約", imprint: "TERMS", systemImage: "doc.text") {
                    HStack(spacing: DS.Space.gap) {
                        Text("ファンアートの投稿のきまり")
                        Spacer(minLength: DS.Space.gap)
                        ImasRowChevron()
                    }
                }
            }
        }
        .buttonStyle(.plain)
        if session.myArtist?.trusted != true {
            ImasNote("はじめの 2 枚は、運営が確認してから公開します。投稿した絵はマイページの「自分のファンアート」でいつでも削除できます。")
        }
    }

    private func addButton(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ImasChip(text: label, systemImage: "plus", style: .outlined)
        }
        .buttonStyle(.imasPress)
        .accessibilityLabel("\(label)を足す")
    }

    private func issueText(for match: (FanartDraftIssue) -> Bool) -> String? {
        check.issues.first(where: match).map { fanartDraftIssueMessage(issue: $0) }
    }

    // MARK: - 処理

    private func resolveTags() {
        tags = FanartTags.resolve(idolIds: idolIds, songIds: songIds, showIds: showIds, database: database)
    }

    private func prepare(_ item: PhotosPickerItem) async {
        isPreparing = true
        imageError = nil
        prepared = nil
        preview = nil
        defer { if !Task.isCancelled { isPreparing = false } }
        guard let data = try? await item.loadTransferable(type: Data.self) else {
            if !Task.isCancelled { imageError = FanartImagePrep.Failure.unreadable.errorDescription }
            return
        }
        do {
            let result = try await Task.detached(priority: .userInitiated) { try FanartImagePrep.prepare(data) }.value
            guard !Task.isCancelled else { return }
            prepared = result
            preview = UIImage(data: result.thumb)
        } catch {
            guard !Task.isCancelled else { return }
            imageError = error.localizedDescription
        }
    }

    private func submit() async {
        // 二度押しで 2 枚送らない (同じフレームで 2 回呼ばれても 1 回だけ)。
        guard let prepared, check.canSubmit, !isPosting else { return }
        isPosting = true
        defer { isPosting = false }
        let c = check
        do {
            let posted = try await AppContainer.shared.fanartGallery.post(FanartUpload(
                image: prepared.image, thumb: prepared.thumb, dhash: prepared.dhash,
                idolIds: idolIds, songIds: songIds, showIds: showIds,
                title: c.title, caption: c.caption, sourceUrl: c.sourceUrl))
            AppAnalytics.tap("fanart.posted")
            FanartSession.shared.didPost(posted)
            postedMessage = fanartPostedMessage(status: posted.status ?? "pending")
        } catch {
            // 画像の置き場がまだ無い (503) ときは、汎用の失敗ではなく準備中として出す。
            if FanartUnavailable.matches(error) { gate = .unavailable } else { errorMessage = error.localizedDescription }
        }
    }
}

// MARK: - 作者登録

/// 投稿の前の作者登録 (投稿の画面の中で 1 回だけ)。
struct FanartArtistRegistration: View {
    let onSaved: () -> Void

    @State private var form = FanartArtistFormState()
    @State private var isSaving = false
    @State private var errorMessage: String?

    var body: some View {
        ImasFormPage {
            ImasSetupHeader(systemImage: "signature", title: "まず作者として登録します",
                            message: "作品のページに出る名前と、pixiv・X のプロフィールです。あとからマイページで直せます。")
            FanartArtistFields(form: $form)
            ImasButton(title: "登録して次へ", role: .primary, size: .large, fillsWidth: true, isLoading: isSaving) {
                Task { await save() }
            }
            .disabled(!form.check.canSave)
        }
        .imasErrorAlert("登録できませんでした", message: $errorMessage)
    }

    private func save() async {
        isSaving = true
        defer { isSaving = false }
        do {
            FanartSession.shared.setArtist(try await form.save())
            onSaved()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// 作者登録の入力。
struct FanartArtistFormState {
    var name = ""
    var pixiv = ""
    var x = ""
    var agreed = false

    init(existing: FanartMyArtist? = nil) {
        guard let existing else { return }
        name = existing.name
        pixiv = existing.pixivUrl ?? ""
        x = existing.xUrl ?? ""
        agreed = true
    }

    var check: FanartArtistCheck {
        fanartCheckArtist(input: FanartArtistInput(name: name, pixiv: pixiv, x: x, agreedToRules: agreed))
    }

    func save() async throws -> FanartMyArtist {
        let c = check
        return try await AppContainer.shared.fanartGallery.saveArtist(name: c.name, pixivUrl: c.pixivUrl, xUrl: c.xUrl)
    }
}

/// 作者登録の欄 (名前・pixiv・X・ルールへの同意)。
struct FanartArtistFields: View {
    @Binding var form: FanartArtistFormState

    private func error(_ match: (FanartArtistIssue) -> Bool) -> String? {
        // 空の名前は打つ前から赤くしない。
        form.check.issues.first(where: { match($0) && $0 != .nameEmpty }).map { fanartArtistIssueMessage(issue: $0) }
    }

    var body: some View {
        ImasFormCard {
            ImasFormTextField(label: "作者名", imprint: "NAME", text: $form.name, prompt: "作品に出る名前",
                              error: error { if case .nameTooLong = $0 { true } else { false } })
            ImasFormTextField(label: "pixiv (なくてもよい)", imprint: "PIXIV", systemImage: "link", text: $form.pixiv,
                              prompt: "https://www.pixiv.net/users/…", error: error { $0 == .pixivInvalid }, keyboard: .URL)
            ImasFormTextField(label: "X (なくてもよい)", imprint: "X", systemImage: "link", text: $form.x,
                              prompt: "ID かプロフィールの URL", error: error { $0 == .xInvalid }, keyboard: .URL)
        }
        ImasNote("X の投稿を元の投稿に入れるときは、ここの X と同じアカウントの投稿にしてください (違うと運営の確認に回ります)。")
        ImasFormCard {
            ImasFormToggle(label: "ルール", imprint: "RULES",
                           title: "自分で描いた絵だけを投稿します。AI 生成・成人向け・実在の人物・公式の画像のトレースや加工は投稿しません",
                           isOn: $form.agreed)
        }
        NavigationLink { TermsOfServiceView() } label: {
            ImasFormCard {
                ImasFormField(label: "利用規約", imprint: "TERMS", systemImage: "doc.text") {
                    HStack(spacing: DS.Space.gap) {
                        Text("ファンアートの投稿のきまり")
                        Spacer(minLength: DS.Space.gap)
                        ImasRowChevron()
                    }
                }
            }
        }
        .buttonStyle(.plain)
    }
}

/// 作者登録を直すシート (マイページから)。
struct FanartArtistEditSheet: View {
    let existing: FanartMyArtist?
    var onSaved: (FanartMyArtist) -> Void = { _ in }

    @Environment(\.dismiss) private var dismiss
    @State private var form: FanartArtistFormState
    @State private var isSaving = false
    @State private var errorMessage: String?

    init(existing: FanartMyArtist?, onSaved: @escaping (FanartMyArtist) -> Void = { _ in }) {
        self.existing = existing
        self.onSaved = onSaved
        _form = State(initialValue: FanartArtistFormState(existing: existing))
    }

    var body: some View {
        NavigationStack {
            ImasFormPage { FanartArtistFields(form: $form) }
                .navigationTitle(existing == nil ? "作者登録" : "作者登録を編集")
                .navigationBarTitleDisplayMode(.inline)
                .imasSheetToolbar(.edit(canSave: form.check.canSave && !isSaving,
                                        onCancel: { dismiss() },
                                        onSave: { Task { await save() } }))
                .imasSavingOverlay(isSaving)
                .imasErrorAlert(message: $errorMessage)
        }
    }

    private func save() async {
        isSaving = true
        defer { isSaving = false }
        do {
            let saved = try await form.save()
            FanartSession.shared.setArtist(saved)
            onSaved(saved)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - ログイン

/// ♡・通報・見ない作者を押したときのログインの誘い。
struct FanartSignInSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ImasFormPage {
                ImasSetupHeader(systemImage: "paintpalette", title: "ログインして使う",
                                message: "♡・通報・作者を見ないようにするにはログインが要ります。見るだけならログインは要りません。")
                AppleSignInButton()
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.read(onClose: { dismiss() }))
            .onChange(of: AuthService.shared.isSignedIn) { _, signedIn in
                if signedIn { dismiss() }
            }
        }
    }
}
