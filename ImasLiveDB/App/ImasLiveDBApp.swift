import Nuke
import SwiftUI
import UIKit

@main
struct ImasLiveDBApp: App {
    /// 端末の DB を開く流れ。開けるまで ContentView は作らない (DB を読む画面が先に動かないように)。
    @State private var boot = DatabaseBoot()
    @State private var syncEngine = CloudKitSyncEngine()
    /// 届いたリンク (ウィジェット・共有されたリンク)。ContentView が開いたら nil に戻す。
    ///
    /// 受け口はここ 1 つにする。DB を開いている間は ContentView が居ないうえ、開き終えて
    /// ContentView に差し替わる途中に届くと、ContentView 側の `onOpenURL` がまだ無く、
    /// 取りこぼした (起動直後にリンクを開くと、何も起きないことがあった)。
    @State private var incomingURL: URL?

    /// オンボーディング (HelpView) を初回起動で 1 度だけ自動表示するためのフラグ。
    /// オープン編集モデルへの刷新に伴い v2 へ更新 (既存ユーザーにも新しい説明を 1 度再表示する)。
    private static let onboardingStorageKey = "has_seen_help_v2"
    /// 「今日の1曲」モーダルを 1 日 1 回だけ出すための最終表示日 (YYYY-MM-DD)。
    private static let dailyVoteKey = "daily_vote_last_date"

    /// 起動時に出すシート。オンボーディング優先、無ければ日替わりの今日の1曲。
    /// 担当ブランド (`brandRoles`) は初回起動のオンボーディングを閉じた後に 1 度だけ続けて出す。
    private enum LaunchSheet: Int, Identifiable {
        case onboarding, brandRoles, announcements, dailyVote
        var id: Int { rawValue }
    }
    @State private var launchSheet: LaunchSheet?
    /// 起動時のシートの途中で届いたリンクを優先したので、続けて出すシート (担当ブランド) は出さない。
    @State private var openedByLink = false
    @State private var updateService = UpdateCheckService.shared
    /// 古い版を締め出す下限。下限より古ければ DB も開かずに更新の画面だけを出す。
    @State private var versionGate = MinimumVersionGate.shared
    /// 起動時 reseed が失敗したときに 1 度だけ出すアラートの表示フラグ。
    @State private var showReseedAlert = false
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // コア (Rust) が作る文言の言語。どの画面よりも先に決める。
        #if DEBUG
        // 画面のテスト用。APP_LANGUAGE=ko で選んだ状態から、device で選んでいない状態から始める。
        if let tag = ProcessInfo.processInfo.environment["APP_LANGUAGE"] { AppLanguageChoice.set(tag == "device" ? nil : tag) }
        #endif
        setDisplayLanguage(tag: DisplayLocale.current.languageTag)

        // アナリティクス起動 (GoogleService-Info.plist がある時だけ Firebase 有効化。無ければ no-op)。
        AppAnalytics.start()

        // 端末にしか無いデータの書き込み失敗は、どの画面で起きてもアラートで知らせる。
        LocalWriteFailure.presenter = LocalWriteFailureAlert.present
        BrandColors.startObservingReloads()

        // P名刺のすれちがいモード。オンのままなら再開する (裏で Bluetooth に起こされたときも、ここで
        // 同じ復元の識別子で作り直すと続きが届く)。テストホストでは外に出る副作用を起こさない。
        if !ProcessInfo.processInfo.isRunningTests {
            StreetPassService.shared.resumeIfActive()
        }

        // 曲アートワーク (mzstatic CDN のリモート URL) を永続ディスクキャッシュする。
        // 全 LazyImage は表示サイズへの Resize processor 付きなので、元 JPEG を保持しても
        // 肥大しすぎず、再起動後の再ダウンロードを回避できる。アイドル/ブランド画像は
        // ローカル file URL なので対象外 (キャッシュ不要)。
        ImagePipeline.shared = ImagePipeline {
            $0.dataCache = try? DataCache(name: "com.fugaif.ImasLiveDB.images")
            $0.dataCachePolicy = .automatic
        }

        if ProcessInfo.processInfo.environment["SCREENSHOT_MODE"] == "1" {
            UserDefaults.standard.set("grid", forKey: "idol_list_mode")
        }
        // ContentView の onAppear は TabView 内の遷移で再発火するため、
        // App init 時の 1 回だけ初期値を確定させる。
        let screenshot = ProcessInfo.processInfo.environment["SCREENSHOT_MODE"] == "1"
        let seen = UserDefaults.standard.bool(forKey: Self.onboardingStorageKey)
        if screenshot || Self.opensPreviewDirectly {
            _launchSheet = State(initialValue: nil)
        } else if !seen {
            _launchSheet = State(initialValue: .onboarding)
        } else if Self.shouldShowAnnouncementsOnUpdate() {
            // アプデ後の初回起動で未読のお知らせがあれば、新機能としてお知らせを開く。
            _launchSheet = State(initialValue: .announcements)
        } else {
            // 「今日はもう出したか」の判定はコア (game_progress) が持つ。リセットの単位は
            // 連続達成日数と同じ端末ローカル日なので、日付キーも `DailyPick` から渡す。
            let gate = gameProgressDailySheetGate(
                lastShownDay: UserDefaults.standard.string(forKey: Self.dailyVoteKey),
                todayKey: DailyPick.dayKey())
            // 出す/出さないに関わらず今日を書き戻す (書き忘れで同じ日に何度も出るのを防ぐ)。
            UserDefaults.standard.set(gate.lastShownDay, forKey: Self.dailyVoteKey)
            _launchSheet = State(initialValue: gate.shouldShow ? .dailyVote : nil)
        }
    }

    /// アプリのバージョンが前回起動から変わっていて、かつ未読のお知らせがある時だけ true。
    /// 一度判定したらそのバージョンを記録し、同バージョンでは二度と自動表示しない。
    private static func shouldShowAnnouncementsOnUpdate() -> Bool {
        let current = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        let lastSeen = UserDefaults.standard.string(forKey: AnnouncementDefaults.seenVersionKey)
        guard lastSeen != current else { return false }
        UserDefaults.standard.set(current, forKey: AnnouncementDefaults.seenVersionKey)
        // 初インストール (lastSeen == nil) はオンボーディングに任せ、お知らせは自動表示しない。
        guard lastSeen != nil else { return false }
        return AnnouncementDefaults.hasUnread()
    }

    /// 画面を直接開いて撮る起動か (DEBUG のハーネス)。起動時のシートを重ねない。
    /// `SCREENSHOT_MODE` と違って設定は書き換えないので、実機の自分のデータのままでも使える。
    private static var opensPreviewDirectly: Bool {
        #if DEBUG
        ShowPagePreviewHarness.envTarget != nil
        #else
        false
        #endif
    }

    var body: some Scene {
        WindowGroup {
            Group {
                // 下限より古い版は、どの画面よりも先に止める (古い版のまま同期・編集させない)。
                // 前回取れた下限で判定するので、取りに行く前から効いている。
                if versionGate.requiresUpdate {
                    ForceUpdateView()
                } else {
                    switch boot.state {
                    case .preparing:
                        DatabasePreparingView()
                    case .failed(let detail):
                        DatabaseRecoveryView(detail: detail) {
                            Task { await boot.prepare() }
                        }
                    case .ready(let database):
                        root(database)
                    }
                }
            }
            // 曲名・人名などのデータは日本語なので、日本語以外で表示しているときも日本語として組む
            // (韓国語の端末では「ー」や「・」が韓国語用の字形になり、「ちゃん」の途中で行が折り返す)。
            .typesettingLanguage(Locale.Language(identifier: "ja"), isEnabled: AppLanguage.shared.displayLocale.languageTag != "ja")
            // 日付の選択や標準の部品も、画面の言語で書く。
            .environment(\.locale, AppLanguage.shared.displayLocale.formattingLocale)
            .task { await boot.prepare() }
            .task {
                guard !ProcessInfo.processInfo.isRunningTests else { return }
                await versionGate.refresh(force: true)
            }
            .onChange(of: scenePhase) { _, phase in
                // 前面に居続ける端末にも締め出しを届ける (取り直し間隔はコアが決める)。
                guard phase == .active, !ProcessInfo.processInfo.isRunningTests else { return }
                Task { await versionGate.refresh(force: false) }
            }
            .onOpenURL { url in
                // Spotify アプリから戻ってきた (SDK の繋ぎ直し)。詳細ページの深いリンクではない。
                if url.host() == "spotify-callback" {
                    MusicKitService.shared.handleSpotifyCallback(url)
                    return
                }
                // deeplink 着地時は起動シート (オンボーディング/日替わりピック) を閉じて
                // 詳細ページの提示 (ContentView が incomingURL を開く) を優先する。
                // オンボーディング既読フラグは onDismiss で通常どおり確定される。
                launchSheet = nil
                openedByLink = true
                incomingURL = url
            }
        }
    }

    /// 日付が変わっていたら、称号ガチャの無料と絵を読み直す。
    private func refreshGachaEntry() async {
        guard AuthService.shared.isSignedIn else { return }
        await GachaArtStore.shared.loadEntry()
        await GachaStore.shared.refreshEntry()
    }

    /// DB を開けた後の画面。
    private func root(_ appDatabase: AppDatabase) -> some View {
        ContentView(incomingURL: $incomingURL)
            // 歌詞のピクチャ・イン・ピクチャの元の層を、どの画面でも画面の裏に置いておく
            // (歌詞プレイヤーを閉じた後も PiP を続けられるように)。
            .background(alignment: .topLeading) { LyricsPiPSource().frame(width: 16, height: 9) }
            .environment(appDatabase)
            .environment(syncEngine)
            .task {
                // 起動時 reseed が失敗していれば、旧データで動作中であることをユーザーに知らせる。
                if appDatabase.reseedFailureMessage != nil {
                    showReseedAlert = true
                }
                // テストホストとして起動されたときは、外に出る副作用を起こさない。
                // DB の準備とスナップショットのロードは止めない (テストがそれを読む)。
                guard !ProcessInfo.processInfo.isRunningTests else { return }
                // MusicKit の認可は起動時には取らない。使う画面 (曲詳細・セトリ・イントロクイズ・
                // フル再生) が、使う直前に `MusicKitService.requestAuthorization()` で取る。
                // 以降はいずれも初回描画に不要な非緊急処理。 .utility の detached に落として
                // メインスレッド/協調プールの高優先度枠を初回レンダリングに明け渡す。
                // CloudKit sync は fire-and-forget で fullSync が走っても UI が
                // 待たされないようにする (既存ローカルデータはすぐ表示される)。
                // 進捗は SyncEngine.state を見て UI 側で控えめバナー等に出せる。
                Task.detached(priority: .utility) {
                    await syncEngine.performStartupSync(database: appDatabase)
                }
                // sessionToken / isAdmin を起動時に最新化。
                // sessionToken が期限切れだった場合はここで再ログインを促す UI に切り替わる。
                Task.detached(priority: .utility) { await AuthService.shared.refreshMe() }
                // ローカル通知を再スケジュール (既認可の場合のみ実行される)。
                Task.detached(priority: .utility) { await NotificationService.shared.rescheduleAll(database: appDatabase) }
                // 担当画像ウィジェット用に App Group へギャラリーをミラー。
                Task.detached(priority: .utility) { await WidgetImageBridge.sync(database: appDatabase) }
                // 情報ウィジェット(次のライブ/今日の1曲/チケット締切)用スナップショットを更新。
                Task.detached(priority: .utility) { await InfoWidgetBridge.sync() }
                // App Store に新版が出ていたらお知らせ (iTunes Lookup で自動判定)。
                Task.detached(priority: .utility) { await updateService.check() }
                // ライブのバナーの取り込み元が設定されていれば、新しいライブの分を取る (1 日 1 回)。
                Task { await EventBannerService.shared.syncIfDue() }
                // 称号ガチャの入口 (開いたときの帯・Pデスク) に出す、今日の無料と絵。
                Task { await refreshGachaEntry() }
            }
            .onChange(of: AuthService.shared.isSignedIn) { _, signedIn in
                if signedIn { Task { await refreshGachaEntry() } } else { GachaStore.shared.signedOut() }
            }
            .onChange(of: scenePhase) { _, phase in
                // 貯めた再生回数は、前面に来たとき・背面に回るときに (送る時期なら) 送る。
                if (phase == .active || phase == .background), !ProcessInfo.processInfo.isRunningTests {
                    PlayCountService.shared.flushIfDue()
                }
                // フォアグラウンド復帰で同期を再開/継続する。フルsyncが途中で中断されて
                // いれば残りステップ/チャンクから再開、そうでなければ差分syncで最新化。
                // (再入は SyncEngine 側でガード済みなので二重には走らない)
                // 直近に取り切っていれば走らせない (変更 0 件でも型の数だけ往復するため)。
                guard phase == .active, !ProcessInfo.processInfo.isRunningTests else { return }
                // すれちがいの自動オフを確かめ、名乗る名刺を作り直す。
                StreetPassService.shared.sceneBecameActive()
                Task { await refreshGachaEntry() }
                Task.detached(priority: .utility) {
                    await syncEngine.performForegroundSync(database: appDatabase)
                }
                // アプリを開かない日が続いた後でも、開いた時点で当日の内容に戻す。
                Task.detached(priority: .utility) { await InfoWidgetBridge.sync() }
                Task { await EventBannerService.shared.syncIfDue() }
            }
            .onReceive(NotificationCenter.default.publisher(for: .coreSnapshotDidLoad)) { _ in
                // 同期やローカル編集でマスタが変わったら、情報ウィジェットの中身も作り直す。
                guard !ProcessInfo.processInfo.isRunningTests else { return }
                Task.detached(priority: .utility) { await InfoWidgetBridge.sync() }
            }
            .sheet(item: $launchSheet, onDismiss: {
                // オンボーディングを見たフラグは閉じたら確定 (今日の1曲を閉じた場合は既に true)。
                let firstLaunch = !UserDefaults.standard.bool(forKey: Self.onboardingStorageKey)
                UserDefaults.standard.set(true, forKey: Self.onboardingStorageKey)
                // 初回起動はオンボーディングに続けて担当ブランドを選んでもらう (飛ばしても 1 度きり)。
                // 既存のユーザーには P名刺の画像 (SNS に貼る画像) をはじめて開いたときに出す。
                if firstLaunch, !openedByLink, BrandRoleStore.shouldPrompt {
                    launchSheet = .brandRoles
                }
            }) { item in
                switch item {
                case .onboarding:
                    HelpView()
                case .brandRoles:
                    BrandRoleSetupSheet()
                case .announcements:
                    InboxView()
                case .dailyVote:
                    DailyPickSheet()
                        .environment(appDatabase)
                }
            }
            .alert(String(localized: L10n.AppShell.updateTitle), isPresented: Binding(
                get: { updateService.shouldNotify },
                set: { if !$0 { updateService.dismiss() } }
            )) {
                Button(String(localized: L10n.AppShell.updateAction)) {
                    if let u = updateService.storeURL { UIApplication.shared.open(u) }
                    updateService.dismiss()
                }
                Button(String(localized: L10n.AppShell.updateLater), role: .cancel) { updateService.dismiss() }
            } message: {
                Text(String(localized: L10n.AppShell.updateMessage(version: updateService.availableVersion ?? "")))
            }
            .alert(String(localized: L10n.AppShell.reseedFailedTitle), isPresented: $showReseedAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(appDatabase.reseedFailureMessage ?? "")
            }
            // コールガイドの見た目確認用 (DEBUG のみ)。CALL_GUIDE_PREVIEW 未指定なら何も出ない。
            #if DEBUG
            .debugHarnessCover(CallGuidePreviewHarness.envMode != nil) {
                CallGuidePreviewHarness(mode: CallGuidePreviewHarness.envMode ?? .view)
            }
            .debugHarnessCover(PlayerShotHarness.mode != nil && PlayerShotHarness.mode != "bar") {
                PlayerShotHarness().environment(appDatabase)
            }
            .task {
                guard PlayerShotHarness.mode == "bar" else { return }
                MusicKitService.shared.debugPretend(ids: PlayerShotHarness.ids, index: 0, full: true)
                await NowPlayingModel.shared.refresh()
            }
            // P名刺の見た目確認用 (DEBUG のみ)。PRODUCER_CARD_PREVIEW 未指定なら何も出ない。
            .debugHarnessCover(ProducerCardPreviewHarness.envMode != nil) {
                ProducerCardPreviewHarness(mode: ProducerCardPreviewHarness.envMode ?? .card)
                    .environment(appDatabase)
            }
            // アイドルのプロフィール (見た目・話し方・呼び方) とユニットの呼称表の見た目確認用 (DEBUG のみ)。
            .debugHarnessCover(ProfilePartsPreviewHarness.envMode != nil) {
                ProfilePartsPreviewHarness(mode: ProfilePartsPreviewHarness.envMode ?? .profile)
                    .environment(appDatabase)
            }
            // みんなの投票 v2 の見た目確認用 (DEBUG のみ。サンプルのお題で、本番 API に触らない)。
            .debugHarnessCover(PollPreviewHarness.envMode != nil) {
                PollPreviewHarness(mode: PollPreviewHarness.envMode ?? .active)
                    .environment(appDatabase)
            }
            // 公演の画面を直接開く起動 (SHOW_PAGE_PREVIEW) は、全画面で重ねずライブのタブに積む
            // (ContentView / EventListView)。タブバーを残すため。
            // 曲の詳細を直接開く (DEBUG のみ。SONG_DETAIL_PREVIEW 未指定なら何も出ない)。
            .fullScreenCover(isPresented: .constant(SongDetailPreviewHarness.envTarget != nil)) {
                SongDetailPreviewHarness(songId: SongDetailPreviewHarness.envTarget ?? "")
                    .environment(appDatabase)
            }
            // ノートの一覧 (消す・通報する) の見た目確認用 (DEBUG のみ。サンプルで、本番 API に触らない)。
            .debugHarnessCover(NotesPreviewHarness.envMode != nil) {
                NotesPreviewHarness(mode: NotesPreviewHarness.envMode ?? .everyone)
                    .environment(appDatabase)
            }
            // 右上の自分と「自分」の画面の見た目確認用 (DEBUG のみ。サンプルのアカウントで、本番 API に触らない)。
            .task { MePreviewHarness.applyIfNeeded() }
            .debugHarnessCover(MePreviewHarness.envMode == .crop) {
                MePreviewHarness.CropScreen()
            }
            .sheet(isPresented: .constant(MePreviewHarness.envMode == .me)) {
                MyPageView(scope: .me).environment(appDatabase).environment(syncEngine)
            }
            .sheet(isPresented: .constant(MePreviewHarness.envMode == .edit)) {
                ProfileEditSheet()
            }
            #endif
    }
}

#if DEBUG
extension View {
    /// DEBUG の見た目確認ハーネスを全画面で重ねる。
    ///
    /// 以前は `isPresented: .constant(true)` で重ねていたので閉じる手が無く、実機でこの起動のまま
    /// 使い続けると下のタブバーごと動線が消えて抜けられなかった。下に「タブに戻る」を置いて閉じられる
    /// ようにする。撮影の起動 (`SCREENSHOT_MODE=1`) では写り込まないよう出さない。
    func debugHarnessCover<Cover: View>(_ active: Bool, @ViewBuilder cover: @escaping () -> Cover) -> some View {
        modifier(DebugHarnessCover(initiallyPresented: active, cover: cover))
    }
}

private struct DebugHarnessCover<Cover: View>: ViewModifier {
    @State private var isPresented: Bool
    let cover: () -> Cover

    init(initiallyPresented: Bool, cover: @escaping () -> Cover) {
        _isPresented = State(initialValue: initiallyPresented)
        self.cover = cover
    }

    private var showsCloseButton: Bool {
        ProcessInfo.processInfo.environment["SCREENSHOT_MODE"] != "1"
    }

    func body(content: Content) -> some View {
        content.fullScreenCover(isPresented: $isPresented) {
            cover()
                .overlay(alignment: .bottom) {
                    if showsCloseButton {
                        Button("タブに戻る") { isPresented = false }
                            .buttonStyle(.borderedProminent)
                            .padding(.bottom, DS.sp4)
                    }
                }
        }
    }
}
#endif
