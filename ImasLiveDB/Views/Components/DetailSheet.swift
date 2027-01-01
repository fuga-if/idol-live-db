import NukeUI
import SwiftUI

/// 詳細表示用のモーダルシート（アプリ全体で共通利用）
enum DetailDestination: Identifiable, Hashable {
    case song(Song)
    /// 楽曲詳細を「披露履歴」タブで開く (一覧の披露/回収バッジから直接ジャンプ)。
    case songHistory(Song)
    /// 楽曲詳細を「歌詞」タブで開く (歌詞検索の結果から直接ジャンプ)。
    /// 歌詞タブが載っていないビルドでは `SongDetailTab.resolved` が情報タブに倒す。
    /// `focusLineIds` を渡すとその行までスクロールして色を敷く (歌詞クイズの出題箇所)。
    case songLyrics(Song, focusLineIds: [String] = [])
    case idol(Idol)
    case event(Event)
    case show(Show)
    case unit(Unit)
    case idolSongHistory(Idol, Song)
    /// アイドルの呼び方の全員 (本人 → 相手・相手 → 本人)。
    case idolCalls(Idol)
    case filteredSongs(SongFilterCriterion)
    case filteredIdols(IdolFilterCriterion)
    case filteredEvents(EventFilterCriterion)
    case filteredShows(ShowFilterCriterion)
    case tagDetail(SongTagEntry)
    /// アイドルタグ (idol_tag_master) 詳細。曲タグとは別プールなので tagDetail とは別ケース。
    case idolTagDetail(SongTagEntry)
    /// ユニットタグ (unit_tag_master) 詳細。曲/アイドルタグとも別プールなので別ケース。
    case unitTagDetail(SongTagEntry)
    /// みんなの投票のお題詳細。実体はサーバ側なので id だけ持ち、画面側で取得する。
    case poll(id: String)
    /// 衣装 1 着の着用公演一覧 (イベントをまたぐ)。
    case costume(CostumeRecord)
    /// 記事 (用語辞典) だけを開く。タグでない言葉のページもこれ。
    case article(ArticleTarget, title: String)
    /// 用語辞典の索引。
    case glossaryIndex

    var id: String {
        switch self {
        case .song(let s): return "song_\(s.id)"
        case .songHistory(let s): return "songHistory_\(s.id)"
        case .songLyrics(let s, let focus): return "songLyrics_\(s.id)_\(focus.joined(separator: ","))"
        case .idol(let i): return "idol_\(i.id)"
        case .event(let e): return "event_\(e.id)"
        case .show(let s): return "show_\(s.id)"
        case .unit(let u): return "unit_\(u.id)"
        case .idolSongHistory(let i, let s): return "idolSongHistory_\(i.id)_\(s.id)"
        case .idolCalls(let i): return "idolCalls_\(i.id)"
        case .filteredSongs(let c): return "filteredSongs_\(c.navigationTitle)"
        case .filteredIdols(let c): return "filteredIdols_\(c.navigationTitle)"
        case .filteredEvents(let c): return "filteredEvents_\(c.navigationTitle)"
        case .filteredShows(let c): return "filteredShows_\(c.navigationTitle)"
        case .tagDetail(let t): return "tagDetail_\(t.id)"
        case .idolTagDetail(let t): return "idolTagDetail_\(t.id)"
        case .unitTagDetail(let t): return "unitTagDetail_\(t.id)"
        case .poll(let id): return "poll_\(id)"
        case .costume(let c): return "costume_\(c.id)"
        case .article(let t, _): return "article_\(t.targetType)_\(t.targetId)"
        case .glossaryIndex: return "glossaryIndex"
        }
    }

    // NavigationStack(path:) で push する用の Hashable 実装。
    // 各 case の id (上記) は一意の文字列なので、 id ベースで等価判定 + ハッシュ化する。
    static func == (lhs: DetailDestination, rhs: DetailDestination) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

struct DetailSheetView: View {
    @Environment(AppDatabase.self) private var database
    @Environment(\.dismiss) private var dismiss
    let destination: DetailDestination
    /// 詳細画面間の遷移は同一シート内の NavigationStack push で行う。
    /// 旧実装は sheet on sheet で重ねていたため画面が迷路化していた。
    @State private var path: [DetailDestination] = []

    var body: some View {
        NavigationStack(path: $path) {
            DetailContentView(destination: destination) { path.append($0) }
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        dismissButton
                    }
                }
                .navigationDestination(for: DetailDestination.self) { dest in
                    DetailContentView(destination: dest) { path.append($0) }
                }
        }
        .spotifyPlaybackAlert()
    }

    private var dismissButton: some View {
        Button { dismiss() } label: {
            Image(systemName: "xmark.circle.fill")
                .foregroundStyle(DS.ink3)
        }
    }
}

/// `DetailDestination` 1 件を実際の詳細画面に解決する唯一の場所。
///
/// シート表示 (`DetailSheetView`) と検索結果からの push (`UnifiedSearchView`) の
/// 両方から使う。ここに集約しておかないと「シートから開いた詳細」と「push で開いた詳細」で
/// 到達できる画面がズレる。子への遷移は呼び出し元の path に委ねる (`navigate`)。
struct DetailContentView: View {
    let destination: DetailDestination
    let navigate: (DetailDestination) -> Void

    var body: some View {
        content(for: destination)
    }

    @ViewBuilder
    private func content(for dest: DetailDestination) -> some View {
        switch dest {
        case .song(let song):
            SongSheetContent(song: song, navigate: { navigate($0) })
                .onAppear { RecentsService.shared.record(kind: .song, id: song.id, name: song.title) }
        case .songHistory(let song):
            SongSheetContent(song: song, initialTab: .history, navigate: { navigate($0) })
                .onAppear { RecentsService.shared.record(kind: .song, id: song.id, name: song.title) }
        case .songLyrics(let song, let focus):
            SongSheetContent(song: song, initialTab: .lyrics, lyricsFocus: focus, navigate: { navigate($0) })
                .onAppear { RecentsService.shared.record(kind: .song, id: song.id, name: song.title) }
        case .idol(let idol):
            // 共通のアイドル詳細 (一覧と同一コンポーネント)。子遷移は共有 path に push。
            IdolDetailView(idol: idol, navigate: { navigate($0) })
                .onAppear { RecentsService.shared.record(kind: .idol, id: idol.id, name: idol.name) }
        case .event(let event):
            EventDetailView(event: event, navigate: { navigate($0) })
        case .show(let show):
            SetlistView(show: show, navigate: { navigate($0) })
        case .unit(let unit):
            UnitDetailView(unit: unit, navigate: { navigate($0) })
        case .idolSongHistory(let idol, let song):
            IdolSongHistoryView(idol: idol, song: song, navigate: { navigate($0) })
        case .idolCalls(let idol):
            IdolCallListView(idol: idol, navigate: { navigate($0) })
        case .filteredSongs(let criterion):
            FilteredSongsView(criterion: criterion, navigate: { navigate($0) })
        case .filteredIdols(let criterion):
            FilteredIdolsView(criterion: criterion, navigate: { navigate($0) })
        case .filteredEvents(let criterion):
            FilteredEventsView(criterion: criterion, navigate: { navigate($0) })
        case .filteredShows(let criterion):
            FilteredShowsView(criterion: criterion, navigate: { navigate($0) })
        case .tagDetail(let tag):
            TagDetailView(tagId: tag.id, tagName: tag.name, navigate: { navigate($0) })
        case .idolTagDetail(let tag):
            IdolTagDetailView(tagId: tag.id, tagName: tag.name, navigate: { navigate($0) })
        case .unitTagDetail(let tag):
            UnitTagDetailView(tagId: tag.id, tagName: tag.name, navigate: { navigate($0) })
        case .poll(let id):
            PollDetailView(pollId: id)
        case .costume(let costume):
            CostumeShowsView(costume: costume, navigate: { navigate($0) })
        case .article(let target, let title):
            ArticleScreen(target: target, title: title, navigate: { navigate($0) })
        case .glossaryIndex:
            GlossaryIndexView(navigate: { navigate($0) })
        }
    }

}

// MARK: - Song Sheet Content

/// 楽曲詳細のタブ。
///
/// 表示順は「曲そのものの情報 → 歌詞 → 現場 (履歴) → みんな (コミュニティ)」。
/// 数値インデックスで持つと差し込みのたびに呼び出し側がズレるので列挙で持つ。
enum SongDetailTab: Int, CaseIterable, Hashable {
    case info
    case lyrics
    case history
    case community

    var label: String {
        switch self {
        case .info: return String(localized: L10n.Songs.detailTabInfo)
        case .lyrics: return String(localized: L10n.Songs.lyrics)
        case .history: return String(localized: L10n.Idols.songHistoryTitle)
        case .community: return String(localized: L10n.Units.detailTabCommunity)
        }
    }

    /// 分析イベント名の末尾に使う識別子 (日本語ラベルはそのまま送らない)。
    var analyticsKey: String {
        switch self {
        case .info: return "info"
        case .lyrics: return "lyrics"
        case .history: return "history"
        case .community: return "community"
        }
    }

    /// 実際に画面へ出すタブ。歌詞は JASRAC の許諾 (`LyricsFeature`) に従う。
    /// 歌詞の表示を閉じている間も、投稿を受け付けていれば投稿の入口として出す。
    /// セグメントバーも初期タブもここを唯一の根拠にする。
    static var available: [SongDetailTab] {
        allCases.filter { $0 != .lyrics || LyricsFeature.isAvailable || LyricsFeature.acceptsSubmissions }
    }

    /// 出せないタブを指定されたときの落とし所。ディープリンクや保存された初期タブが
    /// 歌詞を指していても、載っていないビルドでは情報タブに倒す。
    var resolved: SongDetailTab { Self.available.contains(self) ? self : .info }
}

struct SongSheetContent: View {
    @Environment(AppDatabase.self) private var database
    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var scheme
    let song: Song
    let navigate: (DetailDestination) -> Void

    /// 歌詞タブで示す行 (歌詞クイズの出題箇所)。歌詞が届いたら最初の行までスクロールする。
    let lyricsFocus: [String]

    /// 開く時の初期タブ。
    init(song: Song, initialTab: SongDetailTab = .info, lyricsFocus: [String] = [],
         navigate: @escaping (DetailDestination) -> Void) {
        self.song = song
        self.lyricsFocus = lyricsFocus
        self.navigate = navigate
        _tab = State(initialValue: initialTab.resolved)
    }

    /// データ取得・整形担当。5系統のロード + 楽曲情報行/クレジットの整形を保持する。
    @State private var vm = DetailSheetViewModel()
    @State private var editSong: Song?
    /// 「Spotifyで開く」で見つからなかった・失敗したときの文。
    @State private var spotifyMessage: String?
    @State private var showLoginPrompt = false
    @State private var showPenlightVoteSheet = false
    @State private var showTagPicker = false
    @State private var showsAddToPlaylist = false
    // 参考動画 (SongVideo) オープン編集 (確定契約 §4)。
    /// 参考動画投稿/編集シート。nil=非表示, .create=新規, .edit(video)=編集。
    @State private var videoSheet: SongCommunityEditTarget<SongVideo>?
    /// 未ログインで投稿導線を押した時のログイン誘導。
    @State private var showCommunityLoginPrompt = false

    @State private var tab: SongDetailTab
    /// 出題箇所へのスクロールは 1 回だけ (読み直しや編集のたびに引き戻さない)。
    @State private var didScrollToFocus = false
    /// 歌詞タブが寄せてほしい行 (再生への追従・タイミング記録の次の行)。
    @State private var lyricsScrollTarget: String?
    /// 指でスクロールしている間と直後は追従で引き戻さない (Apple Music の歌詞と同じ)。
    @State private var lyricsFollowPausedUntil: Date = .distantPast
    /// 補足シート。補足は利用者の投稿が主な入口なので、楽曲編集とは別の軽い導線にしている。
    @State private var showNoteEditor = false
    @State private var showLyricSubmission = false
    @State private var showLyricSubmissionLoginPrompt = false
    /// 未ログインで補足の導線を押した時のログイン誘導。
    @State private var showNoteLoginPrompt = false
    /// 補足を直接反映したときの値。`song` は親から渡る固定値なので、送信後すぐ画面に出すために持つ。
    @State private var noteOverride: String??
    /// お気に入りトグル後に依存ビューを再評価させるためのバージョン。
    @State private var markVersion = 0

    private var markService: UserMarkService { UserMarkService.shared }

    /// 画面に出す補足 (直接反映した直後はその値)。
    private var displayNote: String? {
        let note = noteOverride ?? song.note
        return (note?.isEmpty ?? true) ? nil : note
    }

    /// 補足シートに渡す曲 (直接反映した直後の補足を元の値として見せる)。
    private var songWithDisplayNote: Song {
        var current = song
        current.note = displayNote
        return current
    }

    /// 補足の導線。ログイン前ならログインを挟んでから開く (楽曲編集と同じ流れ)。
    private func openNoteEditor() {
        AppAnalytics.tap("song_detail.edit_note")
        if EditPermission.canEdit {
            showNoteEditor = true
        } else {
            showNoteLoginPrompt = true
        }
    }

    /// 歌詞の投稿の導線。投稿はログインが要るので、補足と同じくログインを挟む。
    private func openLyricSubmission() {
        AppAnalytics.tap("song_detail.submit_lyrics")
        if EditPermission.canEdit {
            showLyricSubmission = true
        } else {
            showLyricSubmissionLoginPrompt = true
        }
    }

    /// 配色シード。ソロ曲 (オリジナル歌唱が1人) はそのアイドル個人カラーを使い、
    /// それ以外 (ユニット/全体曲やカラー未設定) はブランド色にフォールバックする。
    private var songSeed: String? {
        if vm.originalArtists.count == 1, let color = vm.originalArtists.first?.color, !color.isEmpty {
            return color
        }
        return vm.brand?.color
    }

    private static let tabsAnchor = "song_detail_tabs"
    private static let scrollSpace = "song_detail_scroll"
    /// 貼り付いたタブの下に隠れない位置 (高さ 0 の印を、画面の上から 1 割の所へ寄せる)。
    private static let underTabs = UnitPoint(x: 0.5, y: 0.1)
    @State private var tabsScrolledPast = false
    /// 歌唱者行を押した回数。増えるたびに「歌唱アイドル」まで流す。
    @State private var singersScrollRequest = 0
    /// 歌詞タブで共有のために選んだ行 (長押しで始まる)。帯は画面の下に浮かべる。
    @State private var lyricShare: LyricShareSelection?

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                // 頭は一緒に流れ、タブだけが上に貼り付く (アイドルの詳細と同じ組み方)。
                LazyVStack(spacing: 0, pinnedViews: [.sectionHeaders]) {
                    hero
                    actionRow
                        .padding(.horizontal, DS.sp6)
                        .padding(.top, DS.sp6)
                    ImasFactLine(facts: factLine)
                        .padding(.horizontal, DS.sp6)
                        .padding(.top, DS.sp5)
                        .padding(.bottom, DS.sp5)
                    // タブの直前の印 (タブは上に貼り付くので、流れたかはこの印で見る)。
                    Color.clear.frame(height: 0)
                        .id(Self.tabsAnchor)
                        .imasTracksScrolledPast(in: Self.scrollSpace, $tabsScrolledPast)
                    Section {
                        VStack(spacing: 0) {
                            switch tab.resolved {
                            case .info: infoTab
                            case .lyrics: lyricsTab
                            case .history: historyTab
                            case .community: communityTab
                            }
                            Color.clear.frame(height: DS.sp9)
                        }
                    } header: {
                        segmentBar
                            .padding(.horizontal, DS.sp6)
                            .background(DS.bg)
                    }
                }
            }
            .coordinateSpace(name: Self.scrollSpace)
            .safeAreaInset(edge: .bottom, spacing: 0) { lyricShareBar }
            .animation(.easeOut(duration: 0.2), value: lyricShare == nil)
            .onChange(of: vm.lyrics) { _, lyrics in scrollToFocus(lyrics, proxy: proxy) }
            .onChange(of: lyricsScrollTarget) { _, target in
                guard let target, tab.resolved == .lyrics, Date() >= lyricsFollowPausedUntil else { return }
                withAnimation(.easeInOut(duration: 0.35)) { proxy.scrollTo(target, anchor: .center) }
            }
            .modifier(PausesFollowWhileScrolling(until: $lyricsFollowPausedUntil))
            // タブを替えたら、前のタブで下まで流していても次のタブは頭 (タブの見出しの下) から見せる。
            .onChange(of: tab) { _, _ in
                lyricShare = nil
                if tabsScrolledPast { proxy.scrollTo(Self.tabsAnchor, anchor: .top) }
            }
            // 歌唱者行 (全体曲の名義) を押したら「歌唱アイドル」まで流す。タブの切り替えで
            // 中身が差し替わるのを 1 拍待ってから送る (先に送ると行き先がまだ無い)。
            .onChange(of: singersScrollRequest) { _, _ in
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(120))
                    withAnimation(.easeInOut(duration: 0.35)) {
                        proxy.scrollTo(SongInfoTab.singersAnchor, anchor: Self.underTabs)
                    }
                }
            }
        }
        .background(DS.bg)
        .navigationTitle(song.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // 頭が流れて見えなくなったら、ナビバーが小さい頭になる (ジャケ・曲名・再生)。
            ToolbarItem(placement: .principal) {
                ImasCompactTitle(title: song.title, seed: songSeed, imageURL: vm.artworkInfo?.artworkURL,
                                 isShown: tabsScrolledPast)
            }
            ToolbarItem(placement: .topBarTrailing) {
                if tabsScrolledPast, canPlay {
                    ImasToolbarButton(systemImage: isPreviewing ? "pause.fill" : "play.fill",
                                      label: isPreviewing ? String(localized: L10n.Songs.playerPause) : String(localized: L10n.Songs.playerPlay)) {
                        AppAnalytics.tap("song_detail.play_compact")
                        togglePlayback()
                    }
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    if EditPermission.showEditAffordance {
                        Button {
                            if EditPermission.canEdit {
                                editSong = song
                            } else {
                                showLoginPrompt = true
                            }
                        } label: {
                            Label(String(localized: L10n.Songs.detailEdit), systemImage: "pencil")
                        }
                    }
                    if EditPermission.showEditAffordance {
                        Button { openNoteEditor() } label: {
                            Label(displayNote == nil ? String(localized: L10n.Songs.noteWrite) : String(localized: L10n.Songs.noteFix), systemImage: "text.bubble")
                        }
                    }
                    NavigationLink {
                        EditHistoryView(recordType: "Song", recordName: song.id, title: song.title)
                    } label: {
                        Label(String(localized: L10n.Components.historyTitle), systemImage: "clock.arrow.circlepath")
                    }
                    Divider()
                    // 外部の歌詞サイトへの導線は置かない (歌詞の投稿の横で「そこから写して」と読めるため。2026-10-06)。
                    if let appleMusicURL = vm.artworkInfo?.appleMusicURL {
                        Button { openURL(appleMusicURL) } label: {
                            Label(String(localized: L10n.Songs.detailOpenAppleMusic), systemImage: "music.note")
                        }
                    }
                    if SpotifyService.shared.isConnected {
                        Button { openInSpotify() } label: {
                            Label(String(localized: L10n.Songs.detailOpenSpotify), systemImage: "arrow.up.right.square")
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(item: $editSong) { s in
            SongEditView(song: s).environment(database)
        }
        .imasErrorAlert(String(localized: L10n.Songs.detailSpotifyFailed), message: $spotifyMessage)
        .sheet(isPresented: $showLoginPrompt) {
            LoginToEditSheet(onSignedIn: { if EditPermission.canEdit { editSong = song } })
        }
        .sheet(isPresented: $showNoteEditor) {
            SongNoteEditSheet(song: songWithDisplayNote) { noteOverride = .some($0) }
        }
        .sheet(isPresented: $showLyricSubmission) {
            LyricSubmissionSheet(song: song)
        }
        .sheet(isPresented: $showLyricSubmissionLoginPrompt) {
            LoginToEditSheet(onSignedIn: { if EditPermission.canEdit { showLyricSubmission = true } })
        }
        .sheet(isPresented: $showNoteLoginPrompt) {
            LoginToEditSheet(onSignedIn: { if EditPermission.canEdit { showNoteEditor = true } })
        }
        .sheet(isPresented: $showPenlightVoteSheet) {
            PenlightVoteSheet(songId: song.id) {
                Task { await vm.loadPenlightVotes(song: song) }
            }
        }
        .sheet(isPresented: $showsAddToPlaylist) { AddToPlaylistSheet(song: song) }
        .sheet(isPresented: $showTagPicker) {
            SongTagPicker(songId: song.id, song: SongWithArtists(song: song, artistNames: song.singerLabel ?? "", performerIdols: vm.originalArtists)) {
                Task { await vm.loadSongTags(song: song) }
            }
        }
        .sheet(item: $videoSheet) { target in
            videoEditSheet(for: target)
        }
        .sheet(isPresented: $showCommunityLoginPrompt) {
            LoginToEditSheet()
        }
        .imasLoadAfterTransition { await vm.loadData(song: song) }
        .onChange(of: tab) { _, newTab in
            // 旧「歌詞を見る」は別画面だったので screen として計測できていた。
            // タブ化に伴い、どのタブが見られているかはここで拾う。
            AppAnalytics.tap("song_detail.tab.\(newTab.analyticsKey)")
        }
        .trackScreen("song_detail")
    }

    /// 歌詞が届いたら出題箇所を画面の中ほどへ寄せる。行の高さが決まってから動かしたいので
    /// 1 拍置く (届いた瞬間はまだ行が並んでいない)。
    private func scrollToFocus(_ lyrics: Lyrics?, proxy: ScrollViewProxy) {
        guard !didScrollToFocus, tab.resolved == .lyrics,
              let target = lyrics?.lines.first(where: { lyricsFocus.contains($0.id) })?.id else { return }
        didScrollToFocus = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            withAnimation(.easeInOut(duration: 0.45)) { proxy.scrollTo(target, anchor: .center) }
        }
    }

    // MARK: - 頭 (ジャケを左 + 題・歌唱者・再生時間 / 再生と印 / 数)

    /// 「タイプを出すかどうか」の条件は `vm.infoRows` 側 1 箇所だけに持たせ、ここでは
    /// その行があれば値を拾うだけにする (同じ条件 (`songType` が空/unknown でない) を
    /// 画面側に書き直すと、条件を直すときに片方だけ直し忘れる)。
    private var heroEyebrow: String? {
        var parts: [String] = []
        if let typeRow = vm.infoRows(for: song).first(where: { $0.field == .songType }) {
            parts.append(typeRow.displayValue)
        }
        if let brandName = vm.brand?.shortName { parts.append(brandName) }
        return parts.isEmpty ? nil : parts.joined(separator: " ・ ")
    }

    /// 再生時間の 1 行。値と「出すかどうか」はどちらも `vm.infoRows` の
    /// 該当行から拾う (新しい判断をここに増やさない。`infoRows` が唯一の根拠)。
    private var heroReleaseMeta: String? {
        vm.infoRows(for: song).first(where: { $0.field == .duration })?.displayValue
    }

    @ViewBuilder
    private var hero: some View {
        ImasSongHead(eyebrow: heroEyebrow, title: song.title) {
            ArtworkImageView(
                url: vm.artworkInfo?.artworkURL,
                size: 112,
                previewURL: vm.artworkInfo?.previewURL,
                songTitle: song.title, songId: song.id,
                seed: songSeed,
                // ジャケを押しても「再生」と同じ (フルで流せる人はフル、流せなければ試聴)。
                onPlay: { Task { await playFull() } }
            )
        } facts: {
            VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                if let artistLine = vm.artistLineInfo(for: song) {
                    artistLineView(artistLine)
                }
                if let meta = heroReleaseMeta {
                    Text(meta).imasText(.imprint, color: DS.ink3)
                }
                // 曲の補足 (「ミリシタ 1 周年記念楽曲」など)。どのタブを開いていても曲の
                // 位置づけが分かるよう、歌唱者・配信日のすぐ下に 1 文で添える。無い曲は何も出さない。
                if let note = displayNote {
                    Text(note)
                        .imasText(.note)
                        .lineLimit(3)
                }
                // KAMISABI (音楽カードゲーム) 収録曲のときだけ、その札をチップで出す。
                // 語 (`kamisabiCardLabel()` = 「KAMISABI 収録」) はコアが決めるので手書きしない。
                if song.hasKamisabiCard {
                    ImasChip(text: kamisabiCardLabel(), style: .themed, seed: songSeed)
                }
            }
        }
        .imasTheme(seed: songSeed)
        .imasCopyable([
            CopyItem(String(localized: L10n.Songs.detailCopyTitle), song.title, key: "song_title"),
            CopyItem(String(localized: L10n.Idols.copyKana), song.titleKana, key: "kana"),
            CopyItem(String(localized: L10n.Songs.detailCopySingers), vm.fullArtistLine(for: song), key: "artists"),
        ])
    }

    /// 歌唱者を「/」で繋いだ 1 行。全体曲は 10 人を超えることがあり、`ImasPerformerChip`
    /// (1 行固定・fixedSize) に入れると画面全体が横に広がって崩れる (原唱 4 人以上の曲は
    /// 605 曲ある)。複数行に折り返せる Text にする。
    ///
    /// 全体曲 (6 人以上) は名義に畳んで出し (コアの `songArtistLine`)、押すと「情報・歌唱」タブの
    /// 「歌唱アイドル」(全員のアイコン) まで送る。全員の名前は消さずにそちらで見せる。
    @ViewBuilder
    private func artistLineView(_ artistLine: SongArtistLine) -> some View {
        // 色の点は付けない (名前の横の点は何も伝えない)。
        if artistLine.isCompact && !vm.originalArtists.isEmpty {
            Button {
                AppAnalytics.tap("song_detail.singers_jump")
                tab = .info
                singersScrollRequest += 1
            } label: {
                HStack(spacing: DS.Space.gapTight) {
                    Text(artistLine.text).imasText(.rowSubtitle).lineLimit(2)
                    Image(systemName: "chevron.right").imasText(.imprint, color: DS.ink3)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: L10n.Songs.detailSingersA11y(artist: artistLine.text, count: vm.originalArtists.count)))
        } else {
            Text(artistLine.text).imasText(.rowSubtitle).lineLimit(2)
        }
    }

    /// 鳴らせるか。Spotify は曲名で探して鳴らすので、Apple Music の情報が無くても押せる。
    private var canPlay: Bool {
        vm.artworkInfo?.previewURL != nil || vm.artworkInfo?.musicKitId != nil
            || MusicKitService.shared.fullPlaybackService == .spotify
    }

    /// 再生 (主ボタン 1 つ) + 記号のボタン (お気に入り・プレイリスト・KAMISABI 所持)。
    private var actionRow: some View {
        HStack(spacing: DS.Space.gap) {
            ImasButton(
                // Apple Music 契約者はフル再生になるので「試聴」とは言えない。
                title: isPreviewing ? String(localized: L10n.Songs.playerStop) : String(localized: L10n.Songs.playerPlay),
                systemImage: isPreviewing ? "stop.fill" : "play.fill",
                role: .primary,
                size: .bar
            ) {
                AppAnalytics.tap("song_detail.play")
                Task { await playFull() }
            }
            .disabled(!canPlay)

            ImasActionTile(systemImage: ImasMarkKind.favorite.systemImage(isOn: isFavorite),
                           label: ImasMarkKind.favorite.accessibilityLabel(isOn: isFavorite),
                           isOn: isFavorite, onColor: DS.favorite,
                           count: vm.favoriteCount(isFavorite: isFavorite)) {
                AppAnalytics.tap("song_detail.toggle_favorite")
                toggleFavorite()
            }
            .id(markVersion)

            ImasActionTile(systemImage: "text.badge.plus", label: String(localized: L10n.Songs.playerAddToPlaylist)) {
                AppAnalytics.tap("song_detail.add_to_playlist")
                showsAddToPlaylist = true
            }

            // KAMISABI (音楽カードゲーム) 収録曲のときだけ、カード所持のトグルを出す。
            // 未収録曲にトグルを出すと「持っていない」のか「そもそも対象外」なのか
            // 読み取れなくなるので、収録曲以外には出さない。
            // `.owned` は円盤所有と記号を共有するため、読み上げを「カード所持」に明示する。
            if song.hasKamisabiCard {
                ImasActionTile(
                    systemImage: isKamisabiOwned ? UserMarkKind.owned.activeIcon : UserMarkKind.owned.icon,
                    label: isKamisabiOwned ? String(localized: L10n.Songs.detailCardOwnedA11y) : String(localized: L10n.Songs.detailCardAddA11y),
                    isOn: isKamisabiOwned
                ) {
                    AppAnalytics.tap("song_detail.toggle_kamisabi_owned")
                    toggleKamisabiOwned()
                }
                .id(markVersion)
            }
        }
    }

    /// 披露・回収・最後に歌われた月。回収が 0 なら出さない。試聴とフルの回数は「情報・歌唱」に置く。
    private var factLine: [ImasFactLine.Fact] {
        var facts: [ImasFactLine.Fact] = [
            .init(label: String(localized: L10n.Songs.historyPerformed),
                  value: String(localized: L10n.Songs.historyCount(count: vm.history.count))),
        ]
        if !vm.collectedShows.isEmpty {
            facts.append(.init(label: String(localized: L10n.Songs.historyCollected),
                               value: String(localized: L10n.Songs.historyCount(count: vm.collectedShows.count))))
        }
        if let last = vm.history.first?.date {
            facts.append(.init(label: String(localized: L10n.Songs.historyLastShort), value: ShortYearMonth.format(last)))
        }
        return facts
    }

    private var isPreviewing: Bool {
        MusicKitService.shared.isPlaying(songId: song.id)
    }

    private var isFavorite: Bool { markService.bool(.favorite, entity: .song, id: song.id) }
    private var isKamisabiOwned: Bool { markService.bool(.owned, entity: .song, id: song.id) }

    /// フル尺で鳴らす (Apple Music か Spotify かは `MusicKitService` が選ぶ)。鳴らせなければ試聴。
    private func playFull() async {
        let player = MusicKitService.shared
        if player.isPlaying(songId: song.id) {
            player.stop()
            return
        }
        if await player.playFullSongs([(songId: song.id, appleMusicId: song.appleMusicId)], startAt: 0) { return }
        // Spotify で鳴らすつもりで鳴らせなかったときは、理由 (ContentView が出す) だけにして試聴には落とさない。
        guard player.spotifyFailure == nil, let previewURL = vm.artworkInfo?.previewURL else { return }
        player.togglePreview(url: previewURL, songId: song.id)
    }

    /// ナビバーの小さい再生。鳴っていれば止めずに一時停止し、もう一度押すと続きから鳴らす。
    private func togglePlayback() {
        let player = MusicKitService.shared
        guard player.nowPlayingSongId == song.id else {
            Task { await playFull() }
            return
        }
        if player.isPlaying { player.pause() } else { player.resume() }
    }

    private func toggleFavorite() {
        do {
            try markService.toggle(.favorite, entity: .song, id: song.id)
            markVersion += 1
        } catch {
            // 書けなかったときは印も数も動かない (数は今の印から出すので、戻す処理は要らない)。
            LocalWriteFailure.report(error, action: String(localized: L10n.Songs.writeFavorite))
        }
    }

    /// KAMISABI カード所持トグル。`UserMarkKind.owned` を円盤所有と共有する
    /// (`user_marks` は端末ローカル唯一データで CloudKit には乗らないが、
    /// `UserMarkBackup` 経由の iCloud KVS バックアップはそのまま効く)。
    /// ON/OFF の判定はここでは持たず、保存済みの値を出すだけ。
    private func toggleKamisabiOwned() {
        do {
            try markService.toggle(.owned, entity: .song, id: song.id)
            markVersion += 1
        } catch {
            LocalWriteFailure.report(error, action: String(localized: L10n.Songs.writeCard))
        }
    }

    // MARK: - Segmented

    private var segmentBar: some View {
        ImasTabs(options: SongDetailTab.available, selection: $tab, seed: songSeed) { $0.label }
    }

    // MARK: - Tab: 情報・歌唱

    private var infoTab: some View {
        SongInfoTab(
            song: song, seed: songSeed, vm: vm, navigate: navigate,
            note: displayNote,
            onEditNote: EditPermission.showEditAffordance ? { openNoteEditor() } : nil
        ) {
            // 参加ライブ登録は履歴タブで個別公演を選んでもらう導線。
            tab = .history
        }
    }

    // MARK: - Tab: 歌詞

    /// 歌詞は束ね取得 (`/songs/{id}/detail`) に同梱されるので、常時読み込みでも
    /// リクエストは増えない。中身は `SongLyricsTab` (VM を読むだけ)。
    @ViewBuilder
    private var lyricsTab: some View {
        if LyricsFeature.isAvailable {
            SongLyricsTab(song: song, seed: songSeed, vm: vm, focusLineIds: Set(lyricsFocus),
                          playback: lyricsPlayback,
                          onSubmitLyrics: canSubmitLyrics ? { openLyricSubmission() } : nil,
                          shareSelection: $lyricShare) {
                Task { await vm.loadServerData(song: song) }
            }
        } else {
            // 歌詞の表示を閉じている間は、投稿の入口だけを出す (歌詞は取りに行かない)。
            lyricSubmissionInvite
        }
    }

    /// 歌詞の一部へのリンクを渡す帯 (選んでいる間だけ)。渡すのは URL だけ。
    @ViewBuilder
    private var lyricShareBar: some View {
        if tab.resolved == .lyrics, let selection = lyricShare, selection.songId == song.id, let lyrics = vm.lyrics {
            ImasLyricShareBar(linesLabel: selection.linesLabel(lyrics), note: selection.note,
                              url: selection.url, seed: songSeed) { lyricShare = nil }
                .padding(.horizontal, DS.sp3)
                .padding(.bottom, DS.sp2)
                .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    /// この曲に歌詞を投稿できるか (投稿の受付中で、アイマス系ブランドのオリジナル曲)。
    private var canSubmitLyrics: Bool {
        LyricsFeature.acceptsSubmissions
            && lyricSubmissionAllowed(brandId: song.brandId ?? "", songType: song.songType, singerLabel: song.singerLabel)
    }

    @ViewBuilder
    private var lyricSubmissionInvite: some View {
        if canSubmitLyrics {
            ImasEmptyState(systemImage: "text.quote",
                           title: String(localized: L10n.Songs.lyricInviteTitle),
                           message: String(localized: L10n.Songs.lyricInviteMessage),
                           actionTitle: String(localized: L10n.Songs.lyricSubmitTitle),
                           action: { openLyricSubmission() },
                           seed: songSeed)
        } else {
            ImasEmptyState(systemImage: "text.quote",
                           title: String(localized: L10n.Songs.lyricClosedTitle),
                           message: String(localized: L10n.Songs.lyricClosedMessage),
                           seed: songSeed)
        }
    }

    /// 歌詞タブとプレイヤーの繋ぎ。追従・記録はフル再生だけ (試聴は位置を突き合わせられない)。
    private var lyricsPlayback: SongLyricsTab.Playback {
        .fullPlayback(songId: song.id,
                    startFull: { await startFullForLyrics() },
                    scrollTo: { lyricsScrollTarget = $0 })
    }

    /// Spotify で曲を探して開く。名義と曲名で突き合わせるので、見分けられなければ開かない。
    private func openInSpotify() {
        Task {
            do {
                if let url = try await SpotifyService.shared.trackURL(songId: song.id) {
                    openURL(url)
                } else {
                    spotifyMessage = String(localized: L10n.Songs.detailSpotifyNotFound)
                }
            } catch {
                spotifyMessage = error.localizedDescription
            }
        }
    }

    /// タイミング記録のためにフル再生を始める。未契約・Apple Music に無い曲は false。
    /// 試聴へは落とさない (`playFull` と違い、位置を突き合わせられない再生は意味が無い)。
    private func startFullForLyrics() async -> Bool {
        let player = MusicKitService.shared
        await player.playFullSongs([(songId: song.id, appleMusicId: song.appleMusicId)], startAt: 0)
        return player.isFullPlayback && player.nowPlayingSongId == song.id
    }

    // MARK: - Tab: 披露履歴

    private var historyTab: some View {
        SongHistoryTab(song: song, seed: songSeed, vm: vm, navigate: navigate)
    }

    // MARK: - Tab: コミュニティ

    /// 中身は `SongCommunityTab`。ここではシート表示を伴う操作だけ引き受ける。
    private var communityTab: some View {
        SongCommunityTab(song: song, seed: songSeed, vm: vm, navigate: navigate) { intent in
            handle(intent)
        }
    }

    /// コミュニティタブからの要求を、この画面が持つシート状態へ落とす。
    private func handle(_ intent: SongCommunityIntent) {
        switch intent {
        case .addTag:        startCommunityEdit { showTagPicker = true }
        case .createVideo:   startCommunityEdit { videoSheet = .create }
        case .editVideo(let video): startCommunityEdit { videoSheet = .edit(video) }
        case .votePenlight:  startCommunityEdit { showPenlightVoteSheet = true }
        case .removeTag(let id):
            Task { await vm.removeSongTag(song: song, tagId: id) }
        // 票を入れるのは書き込みなので、付ける方向だけ共通のゲートを通す (Android と同じ)。
        case .voteTag(let id):
            startCommunityEdit { Task { await vm.voteSongTag(song: song, tagId: id) } }
        }
    }

    // MARK: - Community edit (参考動画) sheet

    @ViewBuilder
    private func videoEditSheet(for target: SongCommunityEditTarget<SongVideo>) -> some View {
        Group {
            if let video = target.editing {
                VideoEditView(video: video) { Task { await vm.loadCommunityContent(song: song) } }
            } else {
                VideoEditView(songId: song.id) { Task { await vm.loadCommunityContent(song: song) } }
            }
        }
        .environment(database)
    }

    /// 投稿/編集導線の共通ゲート: 未ログインはログイン誘導、BAN 済みは何もしない、
    /// ログイン済み・未 BAN のみ `present` を実行する (EditPermission に集約)。
    private func startCommunityEdit(_ present: () -> Void) {
        switch EditPermission.rules.outcomeOnEditTap {
        case .present: present()
        case .promptLogin: showCommunityLoginPrompt = true
        case .ignore: break  // BAN 済み。導線自体を出していない。
        }
    }
}

/// 指でスクロールしている間と離して数秒は、歌詞の追従で引き戻さない。
/// スクロールの段階が取れるのは iOS 18 から。17 では常に追従する。
private struct PausesFollowWhileScrolling: ViewModifier {
    @Binding var until: Date

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.onScrollPhaseChange { _, phase in
                if phase == .interacting || phase == .decelerating {
                    until = Date().addingTimeInterval(4)
                }
            }
        } else {
            content
        }
    }
}
