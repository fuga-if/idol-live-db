import os
import SwiftUI
import UniformTypeIdentifiers
import UserNotifications

/// 「自分」の画面。プロデュースの右上の自分のアイコン (ほかのタブでは歯車) から開くシート。
/// 上から: 自分 (プロフィール画像・表示名・@ID・自分のブログ) → 担当アイドルと P名刺 → アカウント → 設定類。
struct MyPageView: View {
    /// どこまで出すか。横メニューの頭は「自分」、いちばん下は「設定」。
    enum Scope { case all, me, settings }
    var scope: Scope = .all
    @Environment(AppDatabase.self) private var database
    @Environment(CloudKitSyncEngine.self) private var syncEngine
    @Environment(\.dismiss) private var dismiss
    @AppStorage("defaultBrandId") private var defaultBrandId: String = ""
    /// 文字サイズ (極小 0.7 / 小 0.85 / 中 1.0 / 大 1.15 / 特大 1.3)。OS の Dynamic Type に
    /// 乗算で併用するアプリ内倍率。中(1.0) を境に縮小・拡大の両方向へ調整できる。
    @AppStorage("text_scale") private var textScale: Double = 1.0
    private static let textScaleOptions: [Double] = [0.7, 0.85, 1.0, 1.15, 1.3]
    /// 歌唱者の表示サンプル (実データの 1 人)。設定を切り替えた見え方をその場で見せる。
    private static let performerNameSample = PerformerRow(
        id: "sample",
        name: "下田麻美",
        idolColor: nil,
        idolName: "双海亜美"
    )
    private static var textScaleLabels: [String] { [String(localized: L10n.Mypage.textSizeXs), String(localized: L10n.Mypage.textSizeS), String(localized: L10n.Mypage.textSizeM), String(localized: L10n.Mypage.textSizeL), String(localized: L10n.Mypage.textSizeXl)] }
    private var textScaleIndex: Binding<Int> {
        Binding(
            // 既存ユーザーの保存値 (0.7/0.85/1.0) はそのまま該当インデックスに載る。
            // 未知値のフォールバックは「中」(1.0)。
            get: { Self.textScaleOptions.firstIndex(of: textScale) ?? Self.textScaleOptions.firstIndex(of: 1.0) ?? 2 },
            set: { textScale = Self.textScaleOptions[$0] }
        )
    }
    /// イベント名の作品名プレフィックスを省略表示するか (既定 ON)。OFF でフル表示。
    @AppStorage("event_name_abbreviate") private var abbreviateEventNames: Bool = true
    /// セトリの歌唱者をどの名前で出すか (既定=アイドル名)。
    /// 保存するのはコアが決めた `raw` の文字列 (序数で保存しない)。
    @AppStorage(PerformerNamePref.storageKey) private var performerNameRaw = PerformerNamePref.defaultRaw
    /// 曲一覧の「この絞り込みでイントロドン」導線を隠すか (曲一覧側の×と同じキー)。
    @AppStorage("songlist_introdon_bar_hidden") private var introDonBarHidden: Bool = false
    /// 回収に配信参加も含めるか (既定=現地のみ)。地方勢など配信中心の人向け。
    @AppStorage("collection_include_stream") private var includeStreamInCollection: Bool = false
    /// 担当(推し)カラーをアプリ全体テーマに使うか。
    @AppStorage("theme_use_oshi_color") private var useOshiColor: Bool = false
    /// テーマに使う担当アイドル ID (複数担当から1人選択)。
    @AppStorage("theme_oshi_idol_id") private var themeOshiIdolId: String = ""
    /// ContentView が参照する解決済みテーマ色 hex。無効時は空。
    @AppStorage("theme_oshi_color") private var themeOshiColorHex: String = ""

    // MARK: - 通知設定
    @AppStorage("notif_oshi_birthday") private var notifOshiBirthday: Bool = true
    @AppStorage("notif_live_week") private var notifLiveWeek: Bool = true
    @AppStorage("notif_ticket") private var notifTicket: Bool = true
    @AppStorage("notif_monday") private var notifMonday: Bool = true
    /// 現在の通知認可状態。View の onAppear で更新する。
    /// データ取得はすべて VM 側 (ポート注入)。View は UI 状態だけ持つ。
    @State private var vm = MyPageViewModel()
    @State private var notifAuthStatus: UNAuthorizationStatus = .notDetermined
    /// 担当(推し)に設定済みのアイドル一覧 (テーマ選択用)。
    @State private var imageURL: String = BulkImageImporter.defaultIdolSourceURL
    @State private var importer = BulkImageImporter()
    @State private var showImageImport = false
    @State private var brandImageURL: String = ""
    @State private var showBrandImageImport = false
    @State private var unitImageURL: String = ""
    @State private var showUnitImageImport = false
    @State private var bannerSourceURL: String = ""
    @State private var showBannerImport = false
    @State private var showClearImagesConfirm = false
    @State private var banners = EventBannerService.shared
    /// ライブ一覧をバナーのカードで並べる (ライブ一覧が読む)。
    @AppStorage("events_banner_cards") private var eventBannerCards = false
    @State private var showDeleteAccountConfirm = false
    @State private var isDeletingAccount = false
    @State private var deleteAccountErrorMessage: String?
    @State private var showHelp = false
    /// 公演ページの奥付に表示名を載せるか (サーバの設定の写し)。
    @State private var feedbackStore = ContributionFeedbackStore.shared
    @State private var isSavingCredit = false
    @State private var creditErrorMessage: String?
    /// 書き手の @ID の次に変えられる日時 (サーバの ISO 8601。nil = 今変えられる / まだ読んでいない)。

    // MARK: - バックアップ/引き継ぎコード
    /// 復元時に端末IDも引き継ぐか (上級者向け・既定OFF)。同一端末からの復元でない限りOFFのままにすべき。
    @AppStorage("backup_restore_device_id") private var restoreDeviceIdOnImport: Bool = false
    @State private var isCreatingTransferCode = false
    @State private var transferCode: String?
    @State private var transferCodeExpiresAt: Date?
    @State private var transferCodeErrorMessage: String?
    @State private var importCodeInput = ""
    @State private var isImportingByCode = false
    @State private var backupFileURL: URL?
    @State private var exportErrorMessage: String?
    @State private var showBackupFileImporter = false
    @State private var importResultMessage: String?
    @State private var importErrorMessage: String?

    // admin モデレーション導線。確定契約 §1 で公開フィードは editorId を返さない
    // (編集者匿名性) ため、admin は対象ユーザー ID を直接指定してモデレーション画面を開く。
    @State private var showModerationPrompt = false
    @State private var moderationUserIdInput = ""
    /// 入力された userId でモデレーション画面を開く (sheet 駆動)。
    @State private var moderationTarget: String?

    @Environment(\.openURL) private var openURL
    private var language: AppLanguage { AppLanguage.shared }
    @State private var showLanguage = false
    @State private var showProfileEdit = false
    @State private var showVoterAttributes = false
    @State private var showPlayabilityCheck = false

    private var isSyncing: Bool {
        if case .syncing = syncEngine.state { return true }
        return false
    }

    // 型チェック負荷を下げるため List の中身を上下2つに分割。
    @ViewBuilder
    private var upperSections: some View {
        // 参加ライブ/貢献バッジ/編集履歴 等の個人アクティビティ (あなたの記録) は
        // プロデュースタブに置く (毎日触る入口なので、シートの奥に入れない)。
        accountSection
        if AuthService.shared.adminCapabilities.canModerateUsers {
            adminSection
        }
    }

    @ViewBuilder
    private var lowerSections: some View {
        // 表示言語。読めない言語になっても見つけられるよう、いちばん上に置く。
        ImasListSection {
            Button { showLanguage = true } label: {
                HStack(spacing: 0) {
                    LanguageSettingsRow()
                    ImasRowChevron().padding(.trailing, DS.Space.rowH)
                }
            }
            .buttonStyle(.imasRow)
            .accessibilityIdentifier("language.row")
        }
        // フル再生の許可。曲の行は鳴らせないと試聴に落ちるので、状態と入口をここに出す。
        ImasListSection("Apple Music") { AppleMusicSettingsRow() }
        ImasListSection("Spotify") { SpotifySettingsRow() }
        // 利用者の ChatGPT プランで「文で探す」を動かす。
        ImasListSection("ChatGPT") { ChatGPTSettingsRow() }
        settingsSection
        dataSyncSection
        dataBackupSection
        if let stats = vm.dbStats {
            dataStatsSection(stats)
        }
        creditsSection
        appInfoSection
        #if DEBUG || LIVE_CLOCK_PREVIEW
        DeveloperSettingsSection()
        #endif
    }

    // 型チェック負荷分散: List + chrome を decoratedList に切り出し、alert/sheet 群は body 側に。
    private var decoratedList: some View {
        // 区画ごとに型を消す。List の中身の型が深すぎると、実機 (スタックが小さい) で型を引くときに
        // スタックが溢れて落ちる (2026-12-03、自分の画面を足して開いた瞬間に SIGSEGV)。
        Group {
            if scope == .me {
                // 「自分」はアプリのほかの画面 (プロデュース・アイドル詳細) と同じ紙面の部品で組む。
                AnyView(mePage)
            } else {
                List {
                    if scope != .settings { AnyView(upperSections) }
                    if scope != .me { AnyView(lowerSections) }
                }
                .listStyle(.insetGrouped)
                .imasForm()
                // 言語を切り替えたら行を作り直す (渡す値の無い行は、そのままだと前の言語で残る)。
                .id(language.choice)
            }
        }
        // 行き先は List の外に付ける (List ごと作り直しても、開いている言語の画面が閉じないように)。
        .navigationDestination(isPresented: $showLanguage) { LanguageSettingsView() }
        .onChange(of: language.generation) { Task { await loadAll() } }
        .navigationTitle(scope == .settings ? String(localized: L10n.Mypage.settings) : String(localized: L10n.Mypage.me))
        .imasSheetToolbar(.read(onClose: { dismiss() }))
        .task { await loadAll() }
        .onChange(of: syncEngine.state) {
            if case .completed = syncEngine.state {
                Task { await loadAll() }
            }
        }
    }

    var body: some View {
        NavigationStack {
            decoratedList
            .alert(String(localized: L10n.Mypage.imageImportIdolsTitle), isPresented: $showImageImport) {
                TextField("JSON URL", text: $imageURL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button(String(localized: L10n.Mypage.imageImportAction)) {
                    Task {
                        await importer.importFromURL(imageURL, database: database)
                    }
                }
                Button(String(localized: L10n.Common.actionCancel), role: .cancel) {}
            } message: {
                Text(String(localized: L10n.Mypage.imageImportIdolsMessage))
            }
            .alert(String(localized: L10n.Mypage.imageImportBrandsTitle), isPresented: $showBrandImageImport) {
                TextField("JSON URL", text: $brandImageURL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button(String(localized: L10n.Mypage.imageImportAction)) {
                    Task {
                        await importer.importBrandImagesFromURL(brandImageURL, database: database)
                    }
                }
                Button(String(localized: L10n.Common.actionCancel), role: .cancel) {}
            } message: {
                Text(String(localized: L10n.Mypage.imageImportBrandsMessage))
            }
            .alert(String(localized: L10n.Mypage.imageImportUnitsTitle), isPresented: $showUnitImageImport) {
                TextField("JSON URL", text: $unitImageURL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button(String(localized: L10n.Mypage.imageImportAction)) {
                    Task {
                        await importer.importUnitImagesFromURL(unitImageURL, database: database)
                    }
                }
                Button(String(localized: L10n.Common.actionCancel), role: .cancel) {}
            } message: {
                Text(String(localized: L10n.Mypage.imageImportUnitsMessage))
            }
            .alert(String(localized: L10n.Mypage.bannerTitle), isPresented: $showBannerImport) {
                TextField("JSON URL", text: $bannerSourceURL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button(String(localized: L10n.Mypage.bannerLoad)) {
                    Task { await banners.setSource(bannerSourceURL) }
                }
                Button(String(localized: L10n.Common.actionCancel), role: .cancel) {}
            } message: {
                Text(String(localized: L10n.Mypage.bannerMessage))
            }
            .imasConfirmDestructive(
                String(localized: L10n.Mypage.imageImportClearAll),
                isPresented: $showClearImagesConfirm,
                message: String(localized: L10n.Mypage.imageImportClearAllMessage),
                style: .alert
            ) {
                Task { await importer.clearAllImages() }
            }
            .sheet(isPresented: $showHelp) {
                HelpView()
            }
            .alert(String(localized: L10n.Mypage.adminModeration), isPresented: $showModerationPrompt) {
                TextField(String(localized: L10n.Mypage.adminUserId), text: $moderationUserIdInput)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button(String(localized: L10n.Design.open)) {
                    let trimmed = moderationUserIdInput.trimmingCharacters(in: .whitespaces)
                    if !trimmed.isEmpty { moderationTarget = trimmed }
                }
                .disabled(moderationUserIdInput.trimmingCharacters(in: .whitespaces).isEmpty)
                Button(String(localized: L10n.Common.actionCancel), role: .cancel) {}
            } message: {
                Text(String(localized: L10n.Mypage.adminModerationMessage))
            }
            .sheet(item: Binding(
                get: { moderationTarget.map { ModerationUserID(id: $0) } },
                set: { moderationTarget = $0?.id }
            )) { target in
                NavigationStack {
                    UserModerationView(userId: target.id)
                }
            }
            .imasConfirmDestructive(
                String(localized: L10n.Mypage.deleteAccountTitle),
                isPresented: $showDeleteAccountConfirm,
                actionTitle: String(localized: L10n.Mypage.deleteAccountConfirm),
                message: String(localized: L10n.Mypage.deleteAccountMessage),
                style: .alert
            ) {
                Task { await performAccountDeletion() }
            }
            .imasErrorAlert(String(localized: L10n.Mypage.deleteAccountFailed), message: $deleteAccountErrorMessage)
            .imasErrorAlert(String(localized: L10n.Mypage.backupCodeFailed), message: $transferCodeErrorMessage)
            .imasErrorAlert(String(localized: L10n.Mypage.backupExportFailed), message: $exportErrorMessage)
            .fileImporter(isPresented: $showBackupFileImporter, allowedContentTypes: [.json]) { result in
                switch result {
                case .success(let url):
                    Task { await importBackupFromFile(url) }
                case .failure(let error):
                    importErrorMessage = error.localizedDescription
                }
            }
            .alert(
                importErrorMessage != nil ? String(localized: L10n.Mypage.backupRestoreFailed) : String(localized: L10n.Mypage.backupRestored),
                isPresented: Binding(
                    get: { importResultMessage != nil || importErrorMessage != nil },
                    set: { if !$0 { importResultMessage = nil; importErrorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) {
                    importResultMessage = nil
                    importErrorMessage = nil
                }
            } message: {
                Text(importErrorMessage ?? importResultMessage ?? "")
            }
            .sheet(isPresented: $showProfileEdit) { ProfileEditSheet() }
            .imasSavingOverlay(importer.isImporting, label: importer.statusMessage, progress: importer.progress,
                               blocksInteraction: false)
        }
        .trackScreen("my_page")
    }

    // MARK: - Account Section

    @ViewBuilder
    private var accountSection: some View {
        let auth = AuthService.shared
        if auth.isSignedIn {
            // 並び: 頭 (画像・名前・@ID・編集) → 公開の設定 (ほかの人にどう見えるか) → アカウント → 削除 (離して小さく)。
            // 担当・P名刺・ブログは横メニューにあるので、ここには置かない。
            ImasListSection {
                VStack(spacing: DS.Space.gapLoose) {
                    ProfileAvatarButton(size: 88)
                    VStack(spacing: DS.Space.gapTight) {
                        Text(auth.userName ?? String(localized: L10n.Mypage.accountNoName)).imasText(.cardTitle).lineLimit(2)
                        if let handle = auth.writerHandle {
                            Text("@\(handle)").imasText(.rowSubtitle)
                        }
                    }
                    .multilineTextAlignment(.center)
                    Button {
                        AppAnalytics.tap("my_page.edit_profile")
                        showProfileEdit = true
                    } label: {
                        Label(String(localized: L10n.Mypage.profileEdit), systemImage: "pencil")
                    }
                    .buttonStyle(.imas(.secondary, size: .small))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, DS.Space.gapLoose)
                .listRowBackground(Color.clear)
            }
            ImasListSection(String(localized: L10n.Mypage.privacyTitle)) {
                ImasToggleRow(
                    title: String(localized: L10n.Mypage.privacyCredit),
                    subtitle: String(localized: L10n.Mypage.privacyCreditNote),
                    isOn: creditOptInBinding
                )
                .disabled(isSavingCredit)
                .imasErrorAlert(String(localized: L10n.Mypage.privacyFailed), message: $creditErrorMessage)
                NavigationLink {
                    VoterAttributesSettingsView()
                } label: {
                    // 区画の行は記号なしで頭を揃える (スイッチの行と同じ)。
                    ImasNavRow(title: String(localized: L10n.Mypage.privacyVoter), subtitle: String(localized: L10n.Mypage.privacyVoterNote), showsChevron: false)
                }
                if let handle = auth.writerHandle, let url = URL(string: writerHandlePageUrl(handle: handle)) {
                    Button {
                        AppAnalytics.tap("my_page.open_writer_page")
                        openURL(url)
                    } label: {
                        ImasNavRow(title: String(localized: L10n.Mypage.privacyWriterPage), subtitle: String(localized: L10n.Mypage.privacyWriterPageNote))
                    }
                    .buttonStyle(.plain)
                }
            }
            ImasListSection(String(localized: L10n.Mypage.accountTitle)) {
                // ログイン方法は uid の頭で分かる (Google は API が "google:" を付ける)。
                ImasValueRow(key: String(localized: L10n.Mypage.accountMethod), value: (auth.userId ?? "").hasPrefix("google:") ? "Google" : "Apple")
                if let email = auth.userEmail {
                    ImasValueRow(key: String(localized: L10n.Mypage.accountEmail), value: email)
                }
                #if DEBUG
                if let uid = auth.userId {
                    ImasValueRow(key: "ID", value: uid, monospaced: true)
                }
                #endif
                ImasActionRow(title: String(localized: L10n.Mypage.accountLogout), kind: .destructive) {
                    AppAnalytics.tap("my_page.logout")
                    auth.signOut()
                }
            }
            ImasListSection {
                Button {
                    AppAnalytics.tap("my_page.delete_account")
                    showDeleteAccountConfirm = true
                } label: {
                    Text(String(localized: L10n.Mypage.deleteAccountOpen)).imasText(.note, color: DS.stamp)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .disabled(isDeletingAccount)
                .listRowBackground(Color.clear)
            }
        } else {
            ImasListSection(String(localized: L10n.Mypage.accountTitle)) {
                VStack(spacing: DS.Space.gap) {
                    ImasMeAvatar(monogram: nil, size: 60)
                    Text(String(localized: L10n.Mypage.accountSignInNote))
                        .imasText(.note)
                        .multilineTextAlignment(.center)
                    AppleSignInButton()
                }
                .padding(.vertical, DS.Space.gap)
                .frame(maxWidth: .infinity)
            }
        }
    }

    /// 奥付の掲載の切り替え。サーバが受け付けた値で表示を確定する (失敗したら元のまま)。
    private var creditOptInBinding: Binding<Bool> {
        Binding(
            get: { feedbackStore.creditOptIn },
            set: { isOn in
                AppAnalytics.tap("my_page.credit_opt_in")
                isSavingCredit = true
                Task {
                    defer { isSavingCredit = false }
                    do {
                        try await feedbackStore.setCreditOptIn(isOn)
                    } catch {
                        creditErrorMessage = error.localizedDescription
                    }
                }
            }
        )
    }

    // MARK: - 自分 (紙面)

    /// 「自分」の画面。頭は入場証 (画像・名前・@ID)、続いて 公開の設定・アカウント・管理者、いちばん下に小さく削除。
    /// 担当・P名刺・ブログは横メニューにあるので置かない。
    private var mePage: some View {
        let auth = AuthService.shared
        return ImasPage {
            if auth.isSignedIn {
                VStack(spacing: DS.Space.gap) {
                    ImasPass(
                        leftImprint: "PRODUCER",
                        rightImprint: String(localized: L10n.Mypage.accountSignedIn),
                        // 表示名が空・メールの形なら @ID か「プロデューサー」(コア)。
                        title: userDisplayNameShown(name: auth.userName, handle: auth.writerHandle),
                        subtitle: auth.writerHandle.map { "@\($0)" },
                        onOpen: nil
                    ) {
                        ProfileAvatarButton(size: 60)
                    }
                    ImasCardList {
                        Button {
                            AppAnalytics.tap("my_page.edit_profile")
                            showProfileEdit = true
                        } label: {
                            ImasNavRow(title: String(localized: L10n.Mypage.profileEdit), subtitle: String(localized: L10n.Mypage.profileEditNote),
                                       systemImage: "pencil")
                        }
                        .buttonStyle(.imasRow)
                    }
                }
                ImasSection(String(localized: L10n.Mypage.privacyTitle)) {
                    ImasCardList {
                        ImasToggleRow(title: String(localized: L10n.Mypage.privacyCredit), subtitle: String(localized: L10n.Mypage.privacyCreditNote),
                                      isOn: creditOptInBinding)
                            .disabled(isSavingCredit)
                            .imasErrorAlert(String(localized: L10n.Mypage.privacyFailed), message: $creditErrorMessage)
                        Button {
                            showVoterAttributes = true
                        } label: {
                            ImasNavRow(title: String(localized: L10n.Mypage.privacyVoter), subtitle: String(localized: L10n.Mypage.privacyVoterNote))
                        }
                        .buttonStyle(.imasRow)
                        if let handle = auth.writerHandle, let url = URL(string: writerHandlePageUrl(handle: handle)) {
                            Button {
                                AppAnalytics.tap("my_page.open_writer_page")
                                openURL(url)
                            } label: {
                                ImasNavRow(title: String(localized: L10n.Mypage.privacyWriterPage), subtitle: String(localized: L10n.Mypage.privacyWriterPageNote))
                            }
                            .buttonStyle(.imasRow)
                        }
                    }
                }
                ImasSection(String(localized: L10n.Mypage.accountTitle)) {
                    ImasCardList {
                        // ログイン方法は uid の頭で分かる (Google は API が "google:" を付ける)。
                        ImasValueRow(key: String(localized: L10n.Mypage.accountMethod), value: (auth.userId ?? "").hasPrefix("google:") ? "Google" : "Apple")
                        if let email = auth.userEmail {
                            ImasValueRow(key: String(localized: L10n.Mypage.accountEmail), value: email)
                        }
                        DiscordRoleRow()
                        Button {
                            AppAnalytics.tap("my_page.logout")
                            auth.signOut()
                        } label: {
                            // 区画の行は記号なしで頭を揃える (ログインの行と同じ)。
                            ImasNavRow(title: String(localized: L10n.Mypage.accountLogout), showsChevron: false)
                        }
                        .buttonStyle(.imasRow)
                    }
                }
                if auth.adminCapabilities.canModerateUsers {
                    ImasSection(String(localized: L10n.Mypage.adminTitle)) {
                        ImasCardList {
                            Button {
                                AppAnalytics.tap("my_page.admin_moderation")
                                moderationUserIdInput = ""
                                showModerationPrompt = true
                            } label: {
                                ImasNavRow(title: String(localized: L10n.Mypage.adminModeration), systemImage: "person.badge.shield.checkmark")
                            }
                            .buttonStyle(.imasRow)
                            Button {
                                showPlayabilityCheck = true
                            } label: {
                                ImasNavRow(title: String(localized: L10n.Mypage.adminPlayability), systemImage: "music.note.list")
                            }
                            .buttonStyle(.imasRow)
                        }
                    }
                }
                // 削除はいちばん下に離して小さく、墨の文字で (赤一色にしない)。
                Button {
                    AppAnalytics.tap("my_page.delete_account")
                    showDeleteAccountConfirm = true
                } label: {
                    Text(String(localized: L10n.Mypage.deleteAccountOpen)).imasText(.note).underline()
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, DS.Space.gapLoose)
                }
                .buttonStyle(.plain)
                .disabled(isDeletingAccount)
            } else {
                ImasCard {
                    VStack(spacing: DS.Space.gap) {
                        ImasMeAvatar(monogram: nil, size: 60)
                        Text(String(localized: L10n.Mypage.accountSignInNote))
                            .imasText(.note)
                            .multilineTextAlignment(.center)
                        AppleSignInButton()
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .navigationDestination(isPresented: $showVoterAttributes) { VoterAttributesSettingsView() }
        .navigationDestination(isPresented: $showPlayabilityCheck) { PlayabilityCheckView() }
    }

    // MARK: - Admin Section (モデレーション)

    /// admin 専用。確定契約 §1 で公開フィードは編集者匿名性のため editorId を返さないため、
    /// admin は対象ユーザー ID を直接指定してモデレーション画面 (履歴確認 / BAN / 一括取り消し) を開く。
    @ViewBuilder
    private var adminSection: some View {
        ImasListSection(
            String(localized: L10n.Mypage.adminTitle),
            footer: String(localized: L10n.Mypage.adminNote)
        ) {
            ImasActionRow(title: String(localized: L10n.Mypage.adminModeration), systemImage: "person.badge.shield.checkmark") {
                AppAnalytics.tap("my_page.admin_moderation")
                moderationUserIdInput = ""
                showModerationPrompt = true
            }
            NavigationLink {
                PlayabilityCheckView()
            } label: {
                ImasNavRow(title: String(localized: L10n.Mypage.adminPlayability), systemImage: "music.note.list", showsChevron: false)
            }
        }
    }

    // MARK: - Settings Section

    @ViewBuilder
    private var settingsSection: some View {
        helpSection
        generalSettingsSection
        collectionSettingsSection
        masterySection
        notificationSection
        themeSection
        imageImportSection
    }

    @ViewBuilder
    private var helpSection: some View {
        ImasListSection {
            ImasActionRow(title: String(localized: L10n.Mypage.howToOpen), systemImage: "questionmark.circle.fill") {
                AppAnalytics.tap("my_page.open_help")
                showHelp = true
            }
        }
    }

    @ViewBuilder
    private var generalSettingsSection: some View {
        ImasListSection(String(localized: L10n.Mypage.settings)) {
            NavigationLink {
                TabBarSettingsView()
            } label: {
                ImasNavRow(title: String(localized: L10n.Mypage.settingsTabBar), systemImage: "dock.rectangle", showsChevron: false)
            }

            NavigationLink {
                BrandRoleSettingsView()
            } label: {
                ImasNavRow(title: String(localized: L10n.Mypage.brandRolesTitle), systemImage: "circle.circle", showsChevron: false)
            }

            ImasMenuRow(
                title: String(localized: L10n.Mypage.settingsDefaultBrand),
                systemImage: "square.grid.2x2",
                options: [""] + vm.brands.map(\.id),
                selection: $defaultBrandId
            ) { id in
                id.isEmpty ? String(localized: L10n.Mypage.all) : (vm.brands.first { $0.id == id }?.shortName ?? id)
            }

            VStack(alignment: .leading, spacing: DS.Space.gap) {
                Text(String(localized: L10n.Mypage.textSizeTitle)).imasText(.rowLabel)
                ImasSegmented(labels: Self.textScaleLabels, selection: textScaleIndex)
                // プレビュー: 選んだサイズで実際の見え方を即確認できる (設定画面のラベル自体は
                // システム既定フォントなので変化しないため、ここで反映後の文字を見せる)。
                VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                    Text(String(localized: L10n.Mypage.textSizePreview)).imasText(.rowSubtitle)
                    Text("Timeless Shooting Star").imasText(.rowTitle)
                    Text(String(localized: L10n.Mypage.textSizeSample)).imasText(.rowSubtitle)
                }
                .padding(.top, DS.Space.gapTight)
            }
            .padding(.vertical, DS.Space.gapTight)

            VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                // 選択肢はコアが出す (順も文言もアプリ 1 本)。
                ImasMenuRow(
                    title: String(localized: L10n.Mypage.settingsPerformerName),
                    systemImage: "person.2",
                    options: PerformerNamePref.options.map(\.raw),
                    selection: $performerNameRaw
                ) { raw in
                    PerformerNamePref.options.first { $0.raw == raw }?.label ?? raw
                }
                // 設定値で見え方が変わるサンプル。声優ライブの 1 人分をそのまま出す。
                Text(
                    Self.performerNameSample
                        .displayName(PerformerNamePref.mode(performerNameRaw), isCharacterLive: false)
                        .joined
                )
                .imasText(.meta)
                .padding(.horizontal, DS.Space.rowH)
            }

            ImasToggleRow(title: String(localized: L10n.Mypage.settingsBannerCards),
                          subtitle: String(localized: L10n.Mypage.settingsBannerCardsNote),
                          isOn: $eventBannerCards)

            VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                ImasToggleRow(title: String(localized: L10n.Mypage.settingsShortEventName), isOn: $abbreviateEventNames)
                // 設定値で見え方が変わるサンプル。ON なら作品名プレフィックスを省く。
                Text(eventDisplayName("THE IDOLM@STER SHINY COLORS 3rdLIVE TOUR"))
                    .imasText(.meta)
                    .padding(.horizontal, DS.Space.rowH)
            }

            // 曲一覧の「この絞り込みでイントロドン」導線の表示/非表示 (×で隠した後ここで戻せる)。
            ImasToggleRow(
                title: String(localized: L10n.Mypage.settingsIntroQuizBar),
                isOn: Binding(
                    get: { !introDonBarHidden },
                    set: { introDonBarHidden = !$0 }
                )
            )
        }
    }

    @ViewBuilder
    private var collectionSettingsSection: some View {
        ImasListSection(
            String(localized: L10n.Mypage.collectionTitle),
            footer: String(localized: L10n.Mypage.collectionNote)
        ) {
            ImasToggleRow(title: String(localized: L10n.Mypage.collectionIncludeStream), isOn: $includeStreamInCollection)
                .onChange(of: includeStreamInCollection) {
                    UserMarkService.shared.refreshAutoCollected()
                }
        }
    }

    /// 習熟度の段階。ラベルの好みは人によるので、既定 (聞いた / 覚えた / 完璧) を
    /// 触れるようにしてある。保存は序数なのでラベルを直しても記録は壊れない。
    @ViewBuilder
    private var masterySection: some View {
        ImasListSection(
            String(localized: L10n.Mypage.masteryTitle),
            footer: String(localized: L10n.Mypage.masteryNote)
        ) {
            NavigationLink {
                MasteryScaleSettingsView()
            } label: {
                ImasNavRow(title: String(localized: L10n.Mypage.masterySteps), systemImage: "chart.bar",
                           value: UserMarkService.shared.scale.labels.joined(separator: " / "), showsChevron: false)
            }
        }
    }

    @ViewBuilder
    private var themeSection: some View {
        ImasListSection(
            String(localized: L10n.Mypage.themeTitle),
            footer: String(localized: L10n.Mypage.themeNote)
        ) {
            ImasToggleRow(title: String(localized: L10n.Mypage.themeUseOshi), isOn: $useOshiColor)
            if useOshiColor {
                if vm.pickIdols.isEmpty {
                    ImasNote(String(localized: L10n.Mypage.themeNoOshi))
                        .padding(.horizontal, DS.Space.rowH)
                        .padding(.vertical, DS.Space.gapTight)
                } else {
                    ImasMenuRow(
                        title: String(localized: L10n.Mypage.themePick),
                        options: vm.pickIdols.map(\.id),
                        selection: $themeOshiIdolId
                    ) { id in
                        vm.pickIdols.first { $0.id == id }?.name ?? id
                    }
                }
            }
        }
        .onChange(of: useOshiColor) { syncThemeColor() }
        .onChange(of: themeOshiIdolId) { syncThemeColor() }
    }

    @ViewBuilder
    private var imageImportSection: some View {
        ImasListSection(
            String(localized: L10n.Mypage.imageImportTitle),
            footer: String(localized: L10n.Mypage.imageImportNote)
        ) {
            ImasActionRow(title: String(localized: L10n.Mypage.imageImportIdols), systemImage: "photo.on.rectangle.angled") {
                AppAnalytics.tap("my_page.image_import")
                showImageImport = true
            }
            if let url = vm.idolTemplateURL {
                ShareLink(item: url) {
                    ImasNavRow(title: String(localized: L10n.Mypage.imageImportTemplateIdols), systemImage: "square.and.arrow.down",
                               showsChevron: false, titleLineLimit: 2)
                }
            }

            ImasActionRow(title: String(localized: L10n.Mypage.imageImportBrands), systemImage: "tag") {
                AppAnalytics.tap("my_page.brand_image_import")
                showBrandImageImport = true
            }
            if let url = vm.brandTemplateURL {
                ShareLink(item: url) {
                    ImasNavRow(title: String(localized: L10n.Mypage.imageImportTemplateBrands), systemImage: "square.and.arrow.down",
                               showsChevron: false, titleLineLimit: 2)
                }
            }

            ImasActionRow(title: String(localized: L10n.Mypage.imageImportUnits), systemImage: "person.3") {
                AppAnalytics.tap("my_page.unit_image_import")
                showUnitImageImport = true
            }
            if let url = vm.unitTemplateURL {
                ShareLink(item: url) {
                    ImasNavRow(title: String(localized: L10n.Mypage.imageImportTemplateUnits), systemImage: "square.and.arrow.down",
                               showsChevron: false, titleLineLimit: 2)
                }
            }

            ImasActionRow(title: String(localized: L10n.Mypage.bannerOpen), systemImage: "photo.on.rectangle", isLoading: banners.isSyncing) {
                AppAnalytics.tap("my_page.event_banner_import")
                bannerSourceURL = EventBannerService.inputURL(saved: banners.sourceURL)
                showBannerImport = true
            }
            if !banners.sourceURL.isEmpty {
                VStack(alignment: .leading, spacing: DS.Space.gapTight / 2) {
                    Text(bannerStatusLine).imasText(.note)
                    Text(String(localized: L10n.Mypage.bannerNote))
                        .imasText(.meta)
                }
            }

            // 1 枚目が入る前 (一覧を取りに行っている間) から進み具合を出す。URL の誤りなどの知らせもここに出る。
            if importer.isImporting {
                ImasProgressBar(fraction: importer.progress)
            }
            if !importer.statusMessage.isEmpty {
                Text(importer.statusMessage).imasText(.note)
            }
            if !importer.failures.isEmpty {
                DisclosureGroup {
                    ForEach(importer.failures) { f in
                        VStack(alignment: .leading, spacing: DS.Space.gapTight / 2) {
                            Text(f.key).imasText(.note)
                            Text(f.reason).imasText(.meta)
                        }
                    }
                } label: {
                    Label(String(localized: L10n.Mypage.imageImportFailures(count: importer.failures.count)), systemImage: "exclamationmark.triangle")
                        .imasText(.note, color: DS.warning)
                }
            }

            ImasActionRow(title: String(localized: L10n.Mypage.imageImportClear), systemImage: "trash", kind: .destructive) {
                AppAnalytics.tap("my_page.clear_images")
                showClearImagesConfirm = true
            }
        }
    }

    /// 「180 件・12/21 9:12 に読み込み」。読み込み中や失敗のときはその知らせ。
    private var bannerStatusLine: String {
        if banners.isSyncing { return String(localized: L10n.Mypage.bannerLoading) }
        var parts: [String] = []
        if !banners.statusMessage.isEmpty {
            parts.append(banners.statusMessage)
        } else {
            parts.append(String(localized: L10n.Mypage.bannerCount(count: banners.entries.count)))
        }
        if let last = banners.lastSyncAt {
            let time = last.displayFormatted(.dateTime.month(.defaultDigits).day().hour().minute())
            parts.append(String(localized: L10n.Mypage.bannerLoadedAt(time: time)))
        }
        return parts.joined(separator: "・")
    }

    // MARK: - Notification Section

    private func rescheduleNotifications(turnedOn: Bool) {
        Task {
            await NotificationService.shared.rescheduleAll(
                database: database, reason: turnedOn ? .refresh : .settingTurnedOff)
        }
    }

    @ViewBuilder
    private var notificationSection: some View {
        ImasListSection(
            String(localized: L10n.Mypage.notificationTitle),
            footer: (notifAuthStatus == .authorized || notifAuthStatus == .provisional)
                ? String(localized: L10n.Mypage.notificationNote) : nil
        ) {
            switch notifAuthStatus {
            case .notDetermined, .denied:
                ImasActionRow(title: String(localized: L10n.Mypage.notificationAllow), systemImage: "bell.badge") {
                    AppAnalytics.tap("my_page.request_notification")
                    Task {
                        let granted = await NotificationService.shared.requestAuthorization()
                        if granted {
                            notifAuthStatus = .authorized
                            Task { await NotificationService.shared.rescheduleAll(database: database) }
                        } else {
                            notifAuthStatus = .denied
                        }
                    }
                }
                if notifAuthStatus == .denied {
                    Text(String(localized: L10n.Mypage.notificationDenied))
                        .imasText(.note, color: DS.warning)
                        .padding(.horizontal, DS.Space.rowH)
                        .padding(.vertical, DS.Space.gapTight)
                }
            default:
                ImasToggleRow(title: String(localized: L10n.Mypage.notificationBirthday), isOn: $notifOshiBirthday)
                    .onChange(of: notifOshiBirthday) { _, isOn in rescheduleNotifications(turnedOn: isOn) }
                ImasToggleRow(title: String(localized: L10n.Mypage.notificationLiveWeek), isOn: $notifLiveWeek)
                    .onChange(of: notifLiveWeek) { _, isOn in rescheduleNotifications(turnedOn: isOn) }
                ImasToggleRow(title: String(localized: L10n.Mypage.notificationTicket), isOn: $notifTicket)
                    .onChange(of: notifTicket) { _, isOn in rescheduleNotifications(turnedOn: isOn) }
                ImasToggleRow(title: String(localized: L10n.Mypage.notificationMonday), isOn: $notifMonday)
                    .onChange(of: notifMonday) { _, isOn in rescheduleNotifications(turnedOn: isOn) }
            }
        }
        .task {
            notifAuthStatus = await NotificationService.shared.authorizationStatus()
        }
    }

    // MARK: - Data Sync Section

    @ViewBuilder
    private var dataSyncSection: some View {
        ImasListSection(String(localized: L10n.Mypage.syncTitle)) {
            // 押せない状態表示なので矢印は出さない。末尾は同期中だけくるくる。
            ImasRow(
                title: syncEngine.state.description,
                leading: .icon(syncStateIcon, tone: syncStateTone),
                trailing: isSyncing ? .custom(AnyView(ImasInlineSpinner())) : .none,
                titleLineLimit: 3,
                titleRole: .rowLabel
            )

            ImasActionRow(title: String(localized: L10n.Mypage.syncIncremental), systemImage: "arrow.triangle.2.circlepath") {
                AppAnalytics.tap("my_page.sync_incremental")
                Task { await syncEngine.performIncrementalSync(database: database) }
            }
            .disabled(isSyncing)

            ImasActionRow(title: String(localized: L10n.Mypage.syncFull), systemImage: "arrow.clockwise.icloud") {
                AppAnalytics.tap("my_page.sync_full")
                Task { await syncEngine.performFullSync(database: database) }
            }
            .disabled(isSyncing)

            #if DEBUG
            ImasValueRow(key: "スキーマバージョン", value: vm.schemaVersion)
            ImasValueRow(key: "データバージョン", value: vm.dataVersion)

            if let summary = syncEngine.lastSyncSummary {
                DisclosureGroup {
                    ImasValueRow(key: "modifiedSince", value: summary.modifiedSinceLabel)
                    ImasValueRow(key: "総取得件数", value: "\(summary.totalFetched)")
                    if summary.fetchedByType.isEmpty {
                        ImasNote("(各 RecordType 0 件)")
                    } else {
                        ForEach(summary.fetchedByType.sorted { $0.key < $1.key }, id: \.key) { (k, v) in
                            ImasValueRow(key: k, value: "\(v)")
                        }
                    }
                } label: {
                    Label("直近同期サマリ", systemImage: "list.bullet.rectangle").imasText(.note)
                }
            }
            #endif

            #if DEBUG
            DisclosureGroup {
                ImasValueRow(key: "reseed 結果", value: AppDatabase.lastReseedStatus, copyable: true)
                    .contextMenu {
                        Button {
                            UIPasteboard.general.string = AppDatabase.lastReseedStatus
                        } label: {
                            Label(String(localized: L10n.Design.copy), systemImage: "doc.on.doc")
                        }
                    }
            } label: {
                Label("診断", systemImage: "stethoscope").imasText(.note)
            }
            #endif
        }
    }

    // MARK: - Data Backup Section

    @ViewBuilder
    private var dataBackupSection: some View {
        ImasListSection(
            String(localized: L10n.Mypage.backupTitle),
            footer: String(localized: L10n.Mypage.backupNote)
        ) {
            if let code = transferCode {
                VStack(alignment: .leading, spacing: DS.Space.gap) {
                    Text(code)
                        .font(ImasNumeralSize.date.font)
                        .foregroundStyle(DS.ink)
                        .textSelection(.enabled)
                    if let expiresAt = transferCodeExpiresAt {
                        Text(String(localized: L10n.Mypage.backupCodeExpires(time: expiresAt.displayFormatted(date: .abbreviated, time: .shortened))))
                            .imasText(.meta)
                    }
                    Button {
                        UIPasteboard.general.string = code
                    } label: {
                        Label(String(localized: L10n.Design.copy), systemImage: "doc.on.doc")
                    }
                    .buttonStyle(.imas(.secondary, size: .small))
                }
                .padding(.horizontal, DS.Space.rowH)
                .padding(.vertical, DS.Space.gap)
            }
            ImasActionRow(title: isCreatingTransferCode ? String(localized: L10n.Mypage.backupCreatingCode) : String(localized: L10n.Mypage.backupCreateCode), systemImage: "arrow.up.doc",
                          isLoading: isCreatingTransferCode) {
                AppAnalytics.tap("my_page.backup_create_transfer_code")
                Task { await createTransferCode() }
            }
            .disabled(isCreatingTransferCode)

            HStack(spacing: DS.Space.gap) {
                TextField(String(localized: L10n.Mypage.backupCode), text: $importCodeInput)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                ImasButton(title: String(localized: L10n.Mypage.backupRestore), role: .secondary, size: .small, isLoading: isImportingByCode) {
                    AppAnalytics.tap("my_page.backup_import_by_code")
                    Task { await importByCode() }
                }
                .disabled(isImportingByCode || importCodeInput.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(.horizontal, DS.Space.rowH)
            .padding(.vertical, DS.Space.gapTight)
            .frame(minHeight: DS.Size.touch)

            ImasActionRow(title: String(localized: L10n.Mypage.backupSaveFile), systemImage: "square.and.arrow.up") {
                AppAnalytics.tap("my_page.backup_export_file")
                exportBackupFile()
            }
            if let url = backupFileURL {
                ShareLink(item: url) {
                    ImasNavRow(title: String(localized: L10n.Mypage.backupShareFile), systemImage: "square.and.arrow.up.on.square",
                               showsChevron: false)
                }
            }

            ImasActionRow(title: String(localized: L10n.Mypage.backupRestoreFile), systemImage: "square.and.arrow.down") {
                AppAnalytics.tap("my_page.backup_import_file")
                showBackupFileImporter = true
            }

            ImasToggleRow(title: String(localized: L10n.Mypage.backupRestoreDeviceId), isOn: $restoreDeviceIdOnImport)
        }
    }

    // MARK: - Data Stats Section

    @ViewBuilder
    private func dataStatsSection(_ stats: DatabaseStats) -> some View {
        ImasListSection(String(localized: L10n.Mypage.statsTitle)) {
            ImasValueRow(key: String(localized: L10n.Mypage.statsSongs), value: String(localized: L10n.Mypage.songCount(count: stats.songCount)))
            ImasValueRow(key: String(localized: L10n.Mypage.statsIdols), value: String(localized: L10n.Mypage.peopleCount(count: stats.idolCount)))
            ImasValueRow(key: String(localized: L10n.Mypage.statsEvents), value: String(localized: L10n.Mypage.itemCount(count: stats.eventCount)))
            ImasValueRow(key: String(localized: L10n.Mypage.statsShows), value: String(localized: L10n.Mypage.showCount(count: stats.showCount)))
        }
    }

    // MARK: - App Info Section

    @ViewBuilder
    private var appInfoSection: some View {
        ImasListSection(String(localized: L10n.Mypage.aboutSection)) {
            NavigationLink {
                AboutView()
            } label: {
                ImasNavRow(title: String(localized: L10n.Mypage.aboutApp), showsChevron: false)
            }
            NavigationLink {
                PrivacyPolicyView()
            } label: {
                ImasNavRow(title: String(localized: L10n.Mypage.aboutPrivacy), showsChevron: false)
            }
            NavigationLink {
                TermsOfServiceView()
            } label: {
                ImasNavRow(title: String(localized: L10n.Mypage.aboutTerms), showsChevron: false)
            }
            NavigationLink {
                SupportView()
            } label: {
                ImasNavRow(title: String(localized: L10n.Mypage.aboutSupport), showsChevron: false)
            }
        }
    }

    // MARK: - Credits Section

    @ViewBuilder
    private var creditsSection: some View {
        ImasListSection(String(localized: L10n.Mypage.aboutCredits)) {
            Text(String(localized: L10n.Mypage.aboutUnofficial))
                .imasText(.note)
                .padding(.horizontal, DS.Space.rowH)
                .padding(.vertical, DS.Space.gapTight)
            if let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String {
                ImasValueRow(key: String(localized: L10n.Mypage.aboutVersion), value: version)
            }
        }
    }

    // MARK: - Sync State UI Helpers

    private var syncStateIcon: String {
        switch syncEngine.state {
        case .idle: return "icloud"
        case .syncing: return "icloud.and.arrow.down"
        case .completed: return "checkmark.icloud"
        case .error:
            return syncEngine.state == .requiresFullResync
                ? "arrow.triangle.2.circlepath.icloud"
                : "exclamationmark.icloud"
        }
    }

    private var syncStateTone: ImasIconTile.Tone {
        switch syncEngine.state {
        case .idle: return .neutral
        case .syncing: return .solid
        case .completed: return .positive
        case .error:
            return syncEngine.state == .requiresFullResync ? .attention : .negative
        }
    }

    @MainActor
    private func performAccountDeletion() async {
        isDeletingAccount = true
        defer { isDeletingAccount = false }
        do {
            try await AuthService.shared.deleteAccount()
        } catch {
            deleteAccountErrorMessage = error.localizedDescription
        }
    }

    // MARK: - Backup / Transfer Code

    private func createTransferCode() async {
        isCreatingTransferCode = true
        defer { isCreatingTransferCode = false }
        do {
            let json = try BackupExportImportService.buildEnvelopeJSON(database: database)
            let (code, expiresAt) = try await BackupTransferClient.createTransferCode(payloadJSON: json)
            transferCode = code
            transferCodeExpiresAt = expiresAt
        } catch {
            transferCodeErrorMessage = error.localizedDescription
        }
    }

    private func importByCode() async {
        let code = importCodeInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !code.isEmpty else { return }
        isImportingByCode = true
        defer { isImportingByCode = false }
        do {
            let json = try await BackupTransferClient.fetchTransferCode(code)
            applyBackupImport(json: json)
            importCodeInput = ""
        } catch {
            importErrorMessage = error.localizedDescription
        }
    }

    private func exportBackupFile() {
        do {
            backupFileURL = try BackupExportImportService.exportToFile(database: database)
        } catch {
            exportErrorMessage = error.localizedDescription
        }
    }

    private func importBackupFromFile(_ url: URL) async {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        do {
            let json = try String(contentsOf: url, encoding: .utf8)
            applyBackupImport(json: json)
        } catch {
            importErrorMessage = error.localizedDescription
        }
    }

    /// 引き継ぎコード復元・ファイル復元の共通処理。結果/エラーをアラート用の State に反映する。
    private func applyBackupImport(json: String) {
        do {
            let result = try BackupExportImportService.importEnvelopeJSON(
                json, database: database, restoreDeviceId: restoreDeviceIdOnImport
            )
            importResultMessage = backupImportSummary(
                addedMarks: result.addedMarks,
                addedVotes: result.addedVotes,
                addedPersonalTags: result.addedPersonalTags,
                addedExpenses: result.addedExpenses,
                addedPlaylists: result.addedPlaylists,
                skippedMarks: result.skippedMarks,
                deviceIdRestored: result.deviceIdRestored
            )
        } catch {
            importErrorMessage = error.localizedDescription
        }
    }

    // MARK: - Data Loading

    private func loadAll() async {
        await vm.load()
        syncThemeColor()
    }

    /// 担当テーマ色を現在の選択から再計算し、ContentView 参照用 hex を更新する。
    /// 解決規則は `resolveOshiTheme` (Domain/UseCases) 側でテスト済み。
    private func syncThemeColor() {
        let resolved = resolveOshiTheme(
            isEnabled: useOshiColor,
            currentIdolId: themeOshiIdolId,
            picks: vm.pickIdols
        )
        if let idolId = resolved.idolId {
            themeOshiIdolId = idolId
        }
        themeOshiColorHex = resolved.colorHex
    }
}

// MARK: - ModerationUserID

private struct ModerationUserID: Identifiable {
    let id: String
}
