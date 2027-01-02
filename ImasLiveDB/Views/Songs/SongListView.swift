import os
import SwiftUI

/// 行の中で、当たった語に色を敷く欄。
///
/// 以前は検索欄の頭に「曲名⌄」の切り替え (曲名 / 歌唱 / 作詞作曲 / 歌詞) があり、その選択でもあった。
/// 今は検索欄に文のまま打ち、何で探すかはコア (`song_sentence`) が文から決める。
enum SongSearchMode: String, Hashable {
    case title, performer, creator
}

enum SongListMode: String, CaseIterable {
    case songs
    case albums
    case series

    /// 名前絞り込みが絞る対象。検索欄の頭のチップに出す。
    var nameFilterLabel: String {
        switch self {
        case .songs:  String(localized: L10n.Songs.listTargetSongs)
        case .albums: String(localized: L10n.Songs.listTargetAlbums)
        case .series: String(localized: L10n.Songs.listTargetSeries)
        }
    }
}

struct SongListView: View {
    @Environment(AppDatabase.self) private var database
    @Environment(CloudKitSyncEngine.self) private var syncEngine
    @State private var vm = SongListViewModel()
    /// ブランドの選択 (ブランドだけを使う。ほかの条件は `sheetQuery`)。
    @State private var filter = SongSearchFilter()
    /// 絞り込みシートで選んだ条件 (曲タイプ・サブスク・サービス・歌唱・作家・CD・ライブ・会場)。
    @State private var sheetQuery = songSearchDefaultQuery()
    /// 検索欄の文から拾った札のうち、外したもの (その語は拾わない)。
    @State private var dismissedChips: [String] = []
    /// 並び (`SongSearchSort` の鍵)。空 = おまかせ (条件に合わせてコアが決める)。
    @State private var sortKey: String = ""
    /// nil = その並びのデフォルト方向、 true=昇順、 false=降順
    @State private var sortAscending: Bool? = nil
    /// 「ChatGPTに聞く」で開く文。
    @State private var naturalSearch: NaturalSearchQuery?
    /// 歌詞の検索語を引いた文 (同じ語で何度も引かない)。
    @State private var lyricsQueried: String?
    @State private var showFilter = false
    @State private var sheetDestination: DetailDestination?
    /// 行の左スワイプ「プレイリスト」で足す曲。
    @State private var playlistTarget: Song?
    @State private var searchText = SongListView.initialSearchText()
    /// 検索欄を押したあとの画面 (大きな欄・最近・例・候補) の開き閉じ。
    /// ⚠️ この画面の `body` では中身を読まない (読むと開くたびに一覧を組み直す)。
    @State private var searchPresenter = SongSearchPresenter()
    /// 検索欄のプレースホルダに出している例の文 (数秒ごとに入れ替える)。
    @State private var exampleIndex = 0
    private static var examples: [String] { examplesByLanguage.value }
    private static let examplesByLanguage = PerLanguage { songSearchExamples() }
    @State private var lyricsSearching = false
    /// 新規曲作成 sheet。
    @State private var showSongCreate = false
    /// 未ログイン時のログイン誘導 sheet。
    @State private var showLoginPrompt = false
    @AppStorage("songListMode") private var listMode: SongListMode = .songs
    @AppStorage("songs_collect_filter") private var collectFilter: SongCollectFilter = .all
    /// 「その他」(歌枠カバー等 brand_id='other') を一覧に出すか。既定 OFF で隠す。
    @AppStorage("songs_show_other_brand") private var showOtherBrand = false
    /// ライブ履歴のみのファントム曲 (セトリにしか無いカバー等) を一覧から隠す。既定 ON。
    @AppStorage("songs_exclude_live_only") private var excludeLiveOnly = true
    /// 「KAMISABI収録曲のみ」。判定はコアに渡すだけ。`showOtherBrand`/`excludeLiveOnly` と違い
    /// これは「既定の見せ方」ではなく一時的な絞り込みなので `@AppStorage` にしない
    /// (Android 側もインメモリで再起動すると消える。ここだけ永続化すると挙動が食い違う)。
    @State private var kamisabiOnly = false
    /// マイマーク絞り込み (担当/お気に入り/メモ)。 旧 MyMarks タブの統合後継。
    @State private var myMarkFilter = SongMyMarkFilter()
    /// コミュニティタグ絞り込み (複数指定可)。選択タグ全てが付いた曲 (AND) に絞る。
    @State private var selectedTags: [CommunityTag] = []
    /// 「コールガイドがある曲のみ」。
    /// ⚠️ `@AppStorage` にしないこと。通信が要る絞り込みが起動直後から効いていると、
    /// オフライン起動時に理由の分からない空一覧になる。
    @State private var callGuideOnly = false
    /// 「歌詞のタイミングがある曲のみ」(再生に合わせて歌詞を追える曲)。`callGuideOnly` と同じ理由で保存しない。
    @State private var lyricTimingOnly = false
    @State private var partsOnly = false
    /// 「歌詞がある曲のみ」。`callGuideOnly` と同じ理由で保存しない。
    @State private var lyricsOnly = false
    @State private var showTagPicker = false
    @State private var showIntroDon = false
    /// 曲一覧の「この絞り込みでイントロドン」導線の表示/非表示 (設定アプリから戻せる)。
    @AppStorage("songlist_introdon_bar_hidden") private var introDonBarHidden = false

    /// イントロドン設定から「絞り込んで出題」で来た時の選択モード。
    /// true のとき常に「この範囲で出題」ボタンを出し、押すと onSelectPool で呼び元へ返す。
    var selectionMode = false
    var onSelectPool: (([Song], String) -> Void)? = nil
    @Environment(\.dismiss) private var dismissSelf

    /// 絞り込みシート・検索欄の文 (コアが組んだ条件)・画面の軸を合わせた、一覧を引く条件。
    ///
    /// 検索欄の文から組んだ条件 (`vm.searchView`) は絞り込みシートの条件を含んでいる
    /// (`songSearchView` がシートの条件と合わせて返す)。まだ組めていなければシートの条件だけ。
    /// 画面の軸 (ブランド・マイマーク・タグ・コール等・KAMISABI・並び) はここで重ねる。
    private var composedQuery: SongSearchQuery {
        var q = (vm.searchViewText == searchText ? vm.searchView?.query : nil) ?? sheetQuery
        if searchText.isEmpty { q = sheetQuery }
        for brand in filter.brandIds.sorted() where !q.brands.contains(brand) { q.brands.append(brand) }
        q.hidden = HiddenCondition(includeRemixes: false, includeOtherBrand: showOtherBrand,
                                   excludeLiveOnly: excludeLiveOnly, kamisabiOnly: kamisabiOnly)
        switch collectFilter {
        case .all: break
        case .collected: q.mine.collected = true
        case .uncollected: q.mine.collected = false
        }
        q.mine.favorite = q.mine.favorite || myMarkFilter.requireFavorite
        q.mine.note = q.mine.note || myMarkFilter.requireNote
        q.mine.myPick = q.mine.myPick || myMarkFilter.requireMyPick
        q.mine.tags = selectedTags.map(\.id)
        q.has.callGuide = q.has.callGuide || callGuideOnly
        q.has.lyricTiming = q.has.lyricTiming || lyricTimingOnly
        q.has.parts = q.has.parts || partsOnly
        q.has.lyrics = q.has.lyrics || lyricsOnly
        // 文が並びを言っていれば (「多い順」) それ、無ければ画面の並び。
        if q.sort.key.isEmpty {
            q.sort = SortCondition(key: sortKey, ascending: sortAscending)
        }
        return q
    }

    /// 現在の UI 状態をデータ取得用リクエストへまとめる。
    private var loadRequest: SongListRequest {
        SongListRequest(query: composedQuery, text: listMode == .songs ? searchText : "", dismissed: dismissedChips)
    }

    /// 検索欄の文・外した札・シートの条件が変わったら、コアに条件と札を組み直させて一覧を引く。
    private func searchInputChanged() {
        vm.updateSearchView(text: searchText, dismissed: dismissedChips, sheet: sheetQuery) {
            vm.scheduleLoad(loadRequest, debounce: true)
            scheduleLyricsSearchIfNeeded()
        }
    }

    /// 現在の UI 状態で曲リストを即時再ロードする（チップ解除などフィルタ変更の共通導線）。
    private func reload() {
        vm.scheduleLoad(loadRequest, debounce: false)
    }

    var body: some View {
        // selectionMode = true (イントロドン設定画面から push されてくるケース) では、
        // 親が既に NavigationStack を持っているため自前で持つとネストになり、
        // タイトルバー領域が二重表示されて空白が大きく出る + 戻る操作が2回分働く。
        // root 用途 (タブの root) でだけ自前 NavigationStack を使う。
        if selectionMode {
            content
        } else {
            NavigationStack {
                content
            }
            // 検索モードはナビバーごと覆う (バーを隠すと、下の一覧の上端が動いて組み直しになる)。
            .overlay { searchModeHost }
        }
    }

    private var searchModeHost: some View {
        SongSearchModeHost(
            presenter: searchPresenter,
            text: searchText,
            vm: vm,
            dismissed: dismissedChips,
            sheet: sheetQuery,
            prompt: searchPrompt,
            examples: Self.examples,
            onSubmit: { text in
                if text != searchText { dismissedChips = [] }
                searchText = text
                runLyricsSearchIfNeeded()
            })
    }

    /// 押すと検索モードに移る検索欄か (楽曲の一覧だけ。アルバム・シリーズはその場で打つ)。
    private var opensSearchMode: Bool { listMode == .songs && !selectionMode }

    /// 検索欄のプレースホルダ (楽曲の一覧では例の文を入れ替える)。
    private var searchPrompt: String {
        opensSearchMode && !Self.examples.isEmpty
            ? Self.examples[exampleIndex % Self.examples.count]
            : String(localized: L10n.Songs.listSearchPrompt)
    }

    /// 文の中の歌詞の検索語 (「歌詞 〇〇」)。サーバに問い合わせて、当たった曲で一覧を絞る。
    ///
    /// 打鍵ごとには投げない (D1 の読み取りを打鍵数で消費しないため)。確定 (検索キー) か、
    /// 打つ手が止まってから投げる。同じ語は 2 度引かない。
    private func runLyricsSearchIfNeeded() {
        let query = vm.searchView?.query.lyrics?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !query.isEmpty else {
            if lyricsQueried != nil {
                lyricsQueried = nil
                vm.setLyricsHits(nil)
                reload()
            }
            return
        }
        guard LyricsFeature.isAvailable, query != lyricsQueried else { return }
        lyricsQueried = query
        lyricsSearching = true
        Task {
            defer { lyricsSearching = false }
            do {
                let hits = try await AppContainer.shared.lyricsSearchReading
                    .searchLyrics(query: simpleLyricsQuery(raw: query))
                vm.setLyricsHits(Dictionary(hits.map { ($0.songId, $0.snippets) },
                                            uniquingKeysWith: { a, _ in a }))
            } catch {
                Logger.database.error("lyrics_list_search_failed: \(error.localizedDescription)")
                vm.setLyricsHits([:])
            }
            reload()
        }
    }

    @State private var lyricsDebounce: Task<Void, Never>?

    /// 歌詞の検索語があるときだけ、打つ手が止まってから引く。
    private func scheduleLyricsSearchIfNeeded() {
        lyricsDebounce?.cancel()
        lyricsDebounce = Task {
            try? await Task.sleep(for: .milliseconds(1200))
            guard !Task.isCancelled else { return }
            runLyricsSearchIfNeeded()
        }
    }

    /// 楽曲一覧の本体。修飾子をひとつの式に並べると型の推論が終わらずビルドが落ちるため、
    /// contentBody → contentWithSearchMode → contentWithNavigation → contentWithSheets
    /// → contentWithLoad → content の順に段を分けて付けている。
    @ViewBuilder
    private var contentBody: some View {
            VStack(spacing: 0) {
                // 何も打っていない間は、文で打てると分かるように例の文を札で並べる (押すとその文で探す)。
                if listMode == .songs, searchText.isEmpty, !selectionMode { exampleChips }
                // 拾った語 (名前・決まった言葉) と絞り込みの札。外すと条件から消える。
                if listMode == .songs { searchChipBar } else { removableFilterBar }
                // 同じ語がアイドル・ライブに何件あるか。
                CrossTabCountChips(query: searchText, from: .songs, showsNaturalSearch: false)
                tagFilterErrorBanner
                callGuideFilterErrorBanner
                kamisabiCompletionBanner
                introDonLaunchBar
                listContent
                    .refreshable {
                        await syncEngine.performIncrementalSync(database: database)
                        await vm.scheduleLoad(loadRequest, debounce: false).value
                    }
            }
            .background(DS.bg)
    }

    /// 一覧に、例の文の入れ替えとキーボードの扱いを付けたもの。
    private var contentWithSearchMode: some View {
        contentBody
            // 検索モードのキーボードで、下の一覧の高さを変えない。
            .ignoresSafeArea(opensSearchMode ? .keyboard : [], edges: .bottom)
            .task(id: searchText.isEmpty) {
                // 例の文をプレースホルダで入れ替える (何も打っていない間だけ。検索モードの間は止める)。
                guard searchText.isEmpty, Self.examples.count > 1 else { return }
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(4))
                    guard !Task.isCancelled else { return }
                    guard !searchPresenter.isPresented else { continue }
                    withAnimation { exampleIndex = (exampleIndex + 1) % Self.examples.count }
                }
            }
            // 絞り込み欄がナビバーの中にあるので `.searchable` のキャンセルボタンが無い。
            // スクロールでキーボードを閉じられないと、打った後に一覧が半分隠れたままになる。
            .scrollDismissesKeyboard(.immediately)
    }

    /// 検索語・札・シートの変化への反応と、ナビバーを付けたもの。
    private var contentWithNavigation: some View {
        contentWithSearchMode
            .onChange(of: searchText) { _, _ in searchInputChanged() }
                .onChange(of: dismissedChips) { _, _ in searchInputChanged() }
                .onChange(of: sheetQuery) { _, _ in searchInputChanged() }
                .navigationTitle(String(localized: L10n.Nav.destinationSongs))
                // 絞り込みフィールドをナビバー内に置くので、タイトルは常に inline。
                // (.large だと大タイトル 52pt + バーの 2 行になり、畳んだ意味が無くなる)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { toolbarContent }
                .imasSideMenuEdge { SideMenuState.shared.open() }
    }

    /// 一覧に、絞り込み・作成・ChatGPT などのシートを付けたもの。
    private var contentWithSheets: some View {
        contentWithNavigation
                .sheet(isPresented: $showFilter) {
                    SongFilterView(
                        nameFilter: $searchText,
                        filter: $filter,
                        sheetQuery: $sheetQuery,
                        sortKey: $sortKey,
                        sortAscending: $sortAscending,
                        listMode: $listMode,
                        collectFilter: $collectFilter,
                        myMarkFilter: $myMarkFilter,
                        showOtherBrand: $showOtherBrand,
                        excludeLiveOnly: $excludeLiveOnly,
                        callGuideOnly: $callGuideOnly,
                        lyricTimingOnly: $lyricTimingOnly,
                        partsOnly: $partsOnly,
                        lyricsOnly: $lyricsOnly,
                        kamisabiOnly: $kamisabiOnly
                    )
                    .environment(database)
                    .presentationDetents([.medium, .large])
                    // 何も変えずに閉じたときは読み直さない (全曲を引き直して一覧が一瞬消える)。
                    .onDisappear { if vm.lastLoadedRequest != loadRequest { reload() } }
                }
                .sheet(item: $playlistTarget) { AddToPlaylistSheet(song: $0) }
                .sheet(item: $naturalSearch) { q in
                    NaturalSearchSheet(initialQuery: q.text, contextChips: q.chips, unmatchedWords: q.unmatchedWords) { picked in
                        // 「一覧で見る」: ChatGPT の答えを札にして一覧に戻す。
                        searchText = ""
                        dismissedChips = []
                        sheetQuery.picked = picked
                    }
                }
                .sheet(item: $sheetDestination) { dest in
                    DetailSheetView(destination: dest)
                        .environment(database)
                }
                .sheet(isPresented: $showSongCreate, onDismiss: { reload() }) {
                    SongEditView(newSongBrandId: filter.brandIds.count == 1 ? filter.brandIds.first : nil)
                        .environment(database)
                }
                .sheet(isPresented: $showLoginPrompt) {
                    LoginToEditSheet(onSignedIn: { if EditPermission.canEdit { showSongCreate = true } })
                }
                .sheet(isPresented: $showTagPicker) {
                    TagFilterPicker(initialSelection: selectedTags, onDone: applyTagFilter)
                }
                .navigationDestination(isPresented: $showIntroDon) {
                    // いま表示中(絞り込み済み)の曲をそのまま出題プールにしてイントロドンへ。
                    IntroGameSetupView(
                        presetPool: vm.displayedSongs.map(\.song),
                        presetLabel: String(localized: L10n.Songs.listNarrowed)
                    )
                    .environment(database)
                }
    }

    /// 一覧に、読み込みと絞り込みの変化への反応を付けたもの。
    private var contentWithLoad: some View {
        contentWithSheets
                // 初回(またはマーク依存フィルタ時)だけ全件ロード。タブ再表示のたびに
                // 重い fetchSongs+出演者マップを走らせてスピナーを出さないよう、既にロード済みなら
                // 行アイコン用のマーク集合だけ軽く更新する (他タブでのお気に入り変更を反映)。
                .task {
                    #if DEBUG
                    // 撮影用: 絞り込みシート (と、その中の画面) を開いた状態で起動する。
                    if ProcessInfo.processInfo.environment["INITIAL_SONG_FILTER"] != nil { showFilter = true }
                    // 撮影用: 検索モード (大きな欄・最近・例・候補) を開いた状態で起動する。
                    if ProcessInfo.processInfo.environment["INITIAL_SEARCH_MODE"] != nil { searchPresenter.open(from: .zero) }
                    #endif
                    if vm.searchView == nil { searchInputChanged() }
                    if vm.songs.isEmpty || isMarkDependentFilterActive {
                        await vm.scheduleLoad(loadRequest, debounce: false).value
                    } else {
                        await vm.refreshMarkDisplays()
                    }
                }
                .onChange(of: filter.brandIds) { _, _ in reload() }
                .onChange(of: showOtherBrand) { _, _ in reload() }
                .onChange(of: excludeLiveOnly) { _, _ in reload() }
                .onChange(of: kamisabiOnly) { _, _ in reload() }
    }

    /// 通信で集合を引き直してから読み直す絞り込みへの反応を付けたもの。
    private var content: some View {
        contentWithLoad
                // 集合の解決に通信が要るので、他のトグルと違って解決を待ってから引き直す。
                .onChange(of: callGuideOnly) { _, enabled in
                    Task {
                        await vm.resolveCallGuideFilter(enabled)
                        reload()
                    }
                }
                .onChange(of: lyricTimingOnly) { _, enabled in
                    Task {
                        await vm.resolveLyricTimingFilter(enabled)
                        reload()
                    }
                }
                .onChange(of: partsOnly) { _, enabled in
                    Task {
                        await vm.resolvePartFilter(enabled)
                        reload()
                    }
                }
                .onChange(of: lyricsOnly) { _, enabled in
                    Task {
                        await vm.resolveLyricsFilter(enabled)
                        reload()
                    }
                }
                .trackScreen("song_list")
    }

    /// 新規曲作成導線。ログイン済みなら作成 sheet、未ログインならログイン誘導。
    private func startCreate() {
        if EditPermission.canEdit {
            showSongCreate = true
        } else {
            showLoginPrompt = true
        }
    }

    /// 起動時に入れておく検索語。通常は空。
    ///
    /// DEBUG では `INITIAL_SEARCH` で埋められる。検索欄に文字が入っている状態
    /// (スコープ切替のチップ列・「別のタブ」の件数) は、打たないと出ない一方で
    /// シミュレータには文字入力の口が無く、スクショが撮れなかった。
    /// `SCREENSHOT_MODE` / `INITIAL_TAB` / `DAILY_PICK_KIND` と同じ流儀。
    static func initialSearchText() -> String {
        #if DEBUG
        return ProcessInfo.processInfo.environment["INITIAL_SEARCH"] ?? ""
        #else
        return ""
        #endif
    }

    /// 適用中フィルタの removable チップ列 (デザインの filters セクション)。
    /// マイマーク / 回収 / 表示形式 / タグ を横スクロールで一覧し、各チップ右の × で個別解除。
    /// いま表示中の曲でイントロドンを始める導線 (絞り込みバーの直下)。
    /// 絞り込み/検索している時のみ・4曲以上・非表示でないとき表示。
    @ViewBuilder
    private var introDonLaunchBar: some View {
        // 出題範囲は一覧に出ている曲 (`vm.displayedSongs`) そのもの。
        let playable = IntroGameSession.playable(vm.displayedSongs.map(\.song)).count
        if selectionMode {
            // イントロドン設定から「絞り込んで出題」で来た選択モード。
            // 絞り込みの有無に関わらず常に出し、押したら呼び元(設定)に範囲を返して戻る。
            selectionConfirmBar(playable: playable)
        } else {
            let filtering = filterBadgeCount > 0 || !searchText.isEmpty
            if filtering && playable >= 4 && !introDonBarHidden {
                normalIntroDonBar(playable: playable)
            }
        }
    }

    @ViewBuilder
    private func selectionConfirmBar(playable: Int) -> some View {
        // 呼び元 (IntroGameSetupView) が onSelectPool 内で showSongFilter = false を実行する
        // ことで navigationDestination が解除されて 1 回戻る。ここで追加で dismissSelf() を
        // 呼ぶと 2 回戻りになる (= 設定画面を更に飛び越えて IntroDonHome まで戻る) ため、
        // dismiss はせず onSelectPool だけ呼ぶ。
        ImasSuggestionBar(
            systemImage: "checkmark.circle.fill",
            title: String(localized: L10n.Songs.listIntroPick),
            detail: playable < 4 ? String(localized: L10n.Songs.listIntroNeed(count: playable)) : String(localized: L10n.Songs.count(count: playable)),
            style: .prominent,
            isEnabled: playable >= 4,
            showsChevron: true
        ) {
            AppAnalytics.tap("song_list.introdon_select")
            onSelectPool?(vm.displayedSongs.map(\.song), selectionRangeLabel)
        }
    }

    /// いま表示中の曲でこの場でイントロドンを始める通常導線 (絞り込みバー直下)。
    @ViewBuilder
    private func normalIntroDonBar(playable: Int) -> some View {
        ImasSuggestionBar(
            systemImage: "music.note.list",
            title: String(localized: L10n.Songs.listIntroStart),
            detail: String(localized: L10n.Songs.count(count: playable)),
            style: .subtle,
            action: {
                AppAnalytics.tap("song_list.introdon")
                showIntroDon = true
            },
            onDismiss: {
                AppAnalytics.tap("song_list.introdon_hide")
                withAnimation { introDonBarHidden = true }
            },
            dismissLabel: String(localized: L10n.Songs.listIntroHideA11y)
        )
    }

    /// 選択モードで呼び元に返す範囲ラベル (適用中フィルタの簡潔な説明)。
    private var selectionRangeLabel: String {
        if !searchText.isEmpty { return String(localized: L10n.Songs.listSearchRange(query: searchText)) }
        let chips = activeFilterChips
        if !chips.isEmpty { return chips.map(\.label).joined(separator: "・") }
        return String(localized: L10n.Songs.listNarrowed)
    }

    /// タグ絞り込みの取得に失敗した (オフライン等) ことを知らせるバナー。
    /// 「タグに合致する曲が0件」との誤読を避けるため、`resolveTagFilter` は失敗時に一覧を
    /// 空にせず本フラグだけ立てる。ここでその状態をユーザーに明示する。
    @ViewBuilder
    private var tagFilterErrorBanner: some View {
        if vm.tagFilterError || vm.topicTagError {
            ImasNotice(kind: .warning, message: String(localized: L10n.Songs.listFailedTag))
                .padding(.horizontal, DS.Space.screen)
                .padding(.vertical, DS.Space.gapTight)
        }
    }

    /// コールガイド絞り込みの取得に失敗した (オフライン等) ことを知らせるバナー。
    /// タグ側と同じく、失敗時は絞り込みを適用しないので一覧は絞られていない。
    @ViewBuilder
    private var callGuideFilterErrorBanner: some View {
        if vm.lyricsFilterError {
            ImasNotice(kind: .warning, message: String(localized: L10n.Songs.listFailedLyrics))
                .padding(.horizontal, DS.Space.screen)
                .padding(.vertical, DS.Space.gapTight)
        }
        if vm.partFilterError {
            ImasNotice(kind: .warning, message: String(localized: L10n.Songs.listFailedParts))
                .padding(.horizontal, DS.Space.screen)
                .padding(.vertical, DS.Space.gapTight)
        }
        if vm.lyricTimingFilterError {
            ImasNotice(kind: .warning, message: String(localized: L10n.Songs.listFailedTiming))
                .padding(.horizontal, DS.Space.screen)
                .padding(.vertical, DS.Space.gapTight)
        }
        if vm.callGuideFilterError {
            ImasNotice(kind: .warning, message: String(localized: L10n.Songs.listFailedCall))
                .padding(.horizontal, DS.Space.screen)
                .padding(.vertical, DS.Space.gapTight)
        }
    }

    /// KAMISABI 収録曲だけに絞り込んでいる間だけ出す所持コンプ。
    ///
    /// **分母は `vm.songs`/`vm.displayedSongs` を数えない。** KAMISABI はブランドごとの
    /// 別商品 (ML 50 曲 / SideM 50 曲 / シャニ 50 曲) で、150 は「1 商品の収録数」ではない。
    /// 表示中の一覧 (ブランド/マイマーク/検索語で動く) を分母にすると、絞り込むたびに
    /// 違う意味の数字になってしまう。分母の規則はコア一本 (`vm.kamisabiCompletion` は
    /// `SnapshotStore.kamisabiCompletion` の値そのまま) なので、検索語を打って表示行数が
    /// 減っても分母はブレない — それが正しい挙動 (「収録 50 曲中 7 曲所持」は検索とは無関係)。
    @ViewBuilder
    private var kamisabiCompletionBanner: some View {
        if kamisabiOnly, listMode == .songs, !vm.isLoading, let completion = vm.kamisabiCompletion {
            ImasNote(kamisabiCompletionLabel(completion: completion), systemImage: UserMarkKind.owned.activeIcon)
                .padding(.horizontal, DS.Space.screen)
                .padding(.vertical, DS.Space.gapTight)
        }
    }

    @ViewBuilder
    private var removableFilterBar: some View {
        ImasFilterBar(items: activeFilterChips.map { .init(id: $0.id, title: $0.label, onRemove: $0.remove) })
    }

    /// 何も打っていない間に出す、例の文の札 (押すとその文で探す) と、プレースホルダの例の位置の点。
    @ViewBuilder
    private var exampleChips: some View {
        VStack(spacing: DS.Space.gapTight) {
            ImasPageDots(count: Self.examples.count, index: exampleIndex % max(Self.examples.count, 1))
            ImasChipRow(fades: true) {
                ForEach(Self.examples, id: \.self) { example in
                    Button {
                        AppAnalytics.tap("song_list.search_example")
                        SongSearchHistory.add(example)
                        searchText = example
                    } label: {
                        ImasChip(text: example, style: .outlined)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.vertical, DS.Space.gapTight)
    }

    /// 検索欄の下の札 1 段: 文から拾ったもの・絞り込みシートのもの (コアの札) → 画面の軸のもの。
    @ViewBuilder
    private var searchChipBar: some View {
        let core: [ImasSearchChipBar.Item] = (vm.searchView?.chips ?? []).map { chip in
            ImasSearchChipBar.Item(id: chip.key, kind: chip.kind, name: chip.name, detail: chip.detail) {
                AppAnalytics.tap("song_list.chip_remove")
                if chip.fromText {
                    dismissedChips.append(chip.key)
                } else {
                    sheetQuery = songSearchRemoveChip(query: sheetQuery, key: chip.key)
                }
            }
        }
        let screen = activeFilterChips.map {
            ImasSearchChipBar.Item(id: $0.id, kind: $0.kind, name: $0.label, remove: $0.remove)
        }
        ImasSearchChipBar(items: core + screen)
    }

    /// 行頭に並ぶ removable フィルタチップの定義。
    private struct ActiveFilterChip: Identifiable {
        let id: String
        /// 札の種類の小さな字。
        var kind: String = ""
        let label: String
        let remove: () -> Void
    }

    private var activeFilterChips: [ActiveFilterChip] {
        var chips: [ActiveFilterChip] = []
        if myMarkFilter.requireMyPick {
            chips.append(.init(id: "pick", kind: String(localized: L10n.Songs.filterMyMarks), label: String(localized: L10n.Common.myPick)) { myMarkFilter.requireMyPick = false; reload() })
        }
        if myMarkFilter.requireFavorite {
            chips.append(.init(id: "fav", kind: String(localized: L10n.Songs.filterMyMarks), label: String(localized: L10n.Events.filterFavorite)) { myMarkFilter.requireFavorite = false; reload() })
        }
        if myMarkFilter.requireNote {
            chips.append(.init(id: "note", kind: String(localized: L10n.Songs.filterMyMarks), label: String(localized: L10n.Events.filterHasNote)) { myMarkFilter.requireNote = false; reload() })
        }
        switch collectFilter {
        case .all: break
        case .collected:
            chips.append(.init(id: "collected", kind: String(localized: L10n.Songs.filterMyMarks), label: String(localized: L10n.Songs.filterCollected)) { collectFilter = .all; reload() })
        case .uncollected:
            chips.append(.init(id: "uncollected", kind: String(localized: L10n.Songs.filterMyMarks), label: String(localized: L10n.Songs.filterUncollected)) { collectFilter = .all; reload() })
        }
        // アルバム/シリーズ表示ではこの絞り込みは効かない (曲行を絞る条件なので)。
        // 効いていない条件をチップに出すと、外しても件数が変わらず理由が分からなくなる。
        if lyricsOnly, listMode == .songs {
            // 解除の後始末は `onChange(of: lyricsOnly)` が担う。
            chips.append(.init(id: "lyrics", kind: String(localized: L10n.Songs.filterExists), label: String(localized: L10n.Songs.lyrics)) { lyricsOnly = false })
        }
        if callGuideOnly, listMode == .songs {
            // 解除の後始末 (集合を捨てて引き直す) は `onChange(of: callGuideOnly)` が担う。
            chips.append(.init(id: "call_guide", kind: String(localized: L10n.Songs.filterExists), label: String(localized: L10n.Nav.destinationCallGuide)) { callGuideOnly = false })
        }
        if lyricTimingOnly, listMode == .songs {
            // 解除の後始末は `onChange(of: lyricTimingOnly)` が担う。
            chips.append(.init(id: "lyric_timing", kind: String(localized: L10n.Songs.filterExists), label: String(localized: L10n.Songs.filterTiming)) { lyricTimingOnly = false })
        }
        if partsOnly, listMode == .songs {
            chips.append(.init(id: "lyric_parts", kind: String(localized: L10n.Songs.filterExists), label: String(localized: L10n.Songs.filterParts)) { partsOnly = false })
        }
        if kamisabiOnly, listMode == .songs {
            // 解除の後始末 (再読み込み) は `onChange(of: kamisabiOnly)` が担う。
            chips.append(.init(id: "kamisabi", label: String(localized: L10n.Songs.filterKamisabi)) { kamisabiOnly = false })
        }
        for tag in selectedTags {
            // 重複なしの曲数を表示 (totalUses は票数合計=同曲への複数票を含み実曲数とズレるため使わない)。
            // 単一タグ時は取得済みの該当曲数、複数タグ時は名前のみ。
            let label: String
            if selectedTags.count == 1, !vm.tagVoteCounts.isEmpty {
                label = String(localized: L10n.Songs.filterTagCount(name: tag.name, count: vm.tagVoteCounts.count))
            } else {
                label = tag.name
            }
            chips.append(.init(id: "tag_\(tag.id)", kind: String(localized: L10n.Songs.tag), label: label) { removeTag(tag) })
        }
        return chips
    }

    /// 個別タグの解除。残ったタグで再計算する。
    private func removeTag(_ tag: CommunityTag) {
        applyTagFilter(selectedTags.filter { $0.id != tag.id })
    }

    @ViewBuilder
    private var listContent: some View {
        switch listMode {
        case .songs:
            songsListContent
        case .albums:
            AlbumGridView(
                selectedBrandIds: filter.brandIds,
                searchText: searchText
            ) { album in
                sheetDestination = .filteredSongs(.cdSeries(album.cdSeries))
            }
            .environment(database)
        case .series:
            SeriesGridView(
                selectedBrandIds: filter.brandIds,
                searchText: searchText
            ) { series in
                sheetDestination = .filteredSongs(.seriesGroup(series.name))
            }
            .environment(database)
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        standardListToolbar(
            filterBadge: filterBadgeCount,
            onFilter: {
                AppAnalytics.tap("song_list.filter")
                showFilter = true
            },
            menuActions: songMenuActions
        ) {
            // 文のまま打てる。拾った語には欄の中で色を敷く (範囲はコア)。
            ImasSentenceSearchField(
                prompt: searchPrompt,
                text: $searchText,
                highlights: listMode == .songs ? (vm.searchView?.highlights ?? []) : [],
                highlightsText: vm.searchViewText,
                onSubmit: runLyricsSearchIfNeeded,
                // 楽曲の一覧では、押したら検索モード (大きな欄・最近・例・候補) に移る。
                onBeginEditing: opensSearchMode ? { frame in
                    AppAnalytics.tap("song_list.search_open")
                    openSearchMode(from: frame)
                } : nil)
        }
    }

    private func openSearchMode(from frame: CGRect) {
        // 閉じている途中なら、いまの位置からもう一度広げる。
        if searchPresenter.isPresented {
            searchPresenter.expand(reduceMotion: UIAccessibility.isReduceMotionEnabled)
        } else {
            searchPresenter.open(from: frame)
        }
    }

    private var songMenuActions: [ListToolbarAction] {
        var actions: [ListToolbarAction] = []
        if EditPermission.showEditAffordance {
            actions.append(ListToolbarAction(id: "add", title: String(localized: L10n.Songs.add), systemImage: "plus") {
                AppAnalytics.tap("song_list.add")
                startCreate()
            })
        }
        actions.append(ListToolbarAction(
            id: "tag",
            title: selectedTags.isEmpty ? String(localized: L10n.Songs.filterByTag) : String(localized: L10n.Songs.filterTagsSelected(count: selectedTags.count)),
            systemImage: selectedTags.isEmpty ? "tag" : "tag.fill"
        ) {
            AppAnalytics.tap("song_list.tag_filter")
            showTagPicker = true
        })
        if filterBadgeCount > 0 {
            actions.append(ListToolbarAction(id: "clear", title: String(localized: L10n.Events.filterClear),
                                             systemImage: "xmark.circle", isDestructive: true) {
                AppAnalytics.tap("song_list.filter_clear")
                resetAllFilters()
            })
        }
        return actions
    }

    /// 検索欄の文以外の絞り込みの名前 (絞り込みシートの札・画面の軸の札)。0 曲の理由に出す。
    private var narrowingLabels: [String] {
        // ChatGPT の答えの札 (picked) は外す対象ではないので数えない。
        let sheet = (vm.searchView?.chips ?? []).filter { !$0.fromText && $0.key != "picked" }.map { "\($0.kind) \($0.name)".trimmingCharacters(in: .whitespaces) }
        let screen = activeFilterChips.map { "\($0.kind) \($0.label)".trimmingCharacters(in: .whitespaces) }
        let brands = filter.brandIds.isEmpty ? [] : [String(localized: L10n.Events.infoBrand)]
        return sheet + screen + brands
    }

    /// 検索欄の文 (と文から拾った札)・ChatGPT の答えの札は残して、ほかの絞り込みを外す。
    private func clearNarrowingKeepingText() {
        let picked = sheetQuery.picked
        let text = searchText
        let dismissed = dismissedChips
        let mode = listMode
        let sort = (sortKey, sortAscending)
        resetAllFilters()
        searchText = text
        dismissedChips = dismissed
        listMode = mode
        (sortKey, sortAscending) = sort
        sheetQuery.picked = picked
    }

    private func resetAllFilters() {
        filter = SongSearchFilter()
        sheetQuery = songSearchDefaultQuery()
        dismissedChips = []
        sortKey = ""
        sortAscending = nil
        listMode = .songs
        collectFilter = .all
        myMarkFilter = SongMyMarkFilter()
        selectedTags = []
        // `callGuideOnly` を false にすると `onChange` が別 Task で解除+reload を回すので、
        // ここでは触らない。結果として reload は 2 回走るが、どちらも同じ条件で同じ一覧を
        // 引き直すだけなので実害は無い (解除の後始末を 2 箇所に書く方が壊れやすい)。
        callGuideOnly = false
        lyricTimingOnly = false
        partsOnly = false
        lyricsOnly = false
        kamisabiOnly = false
        Task {
            await vm.resolveTagFilter([])
            reload()
        }
    }

    /// タグ絞り込みを適用。複数選択時は各タグの song_id 集合の **積集合** (AND) を取り、
    /// その曲だけ表示する。0 件選択なら絞り込み解除。集合解決は VM が担う。
    private func applyTagFilter(_ tags: [CommunityTag]) {
        selectedTags = tags
        if !tags.isEmpty { listMode = .songs }
        Task {
            await vm.resolveTagFilter(tags)
            reload()
        }
    }

    /// 絞り込みバッジには表示形式・回収フィルタ状態 + マイマーク絞り込みも含める
    private var filterBadgeCount: Int {
        var count = filter.brandIds.isEmpty ? 0 : 1
        count += vm.searchView?.chips.filter { !$0.fromText }.count ?? 0
        if listMode != .songs { count += 1 }
        if collectFilter != .all { count += 1 }
        if !selectedTags.isEmpty { count += 1 }
        if callGuideOnly, listMode == .songs { count += 1 }
        if lyricTimingOnly, listMode == .songs { count += 1 }
        if partsOnly, listMode == .songs { count += 1 }
        if lyricsOnly, listMode == .songs { count += 1 }
        if kamisabiOnly, listMode == .songs { count += 1 }
        count += myMarkFilter.activeCount
        return count
    }

    // MARK: - Views

    private var songsListContent: some View {
        Group {
            // 歌詞検索中もスケルトンにする。前の結果を消した直後は絞り込み無しの状態
            // (= 全曲) なので、そのまま出すと 1,991 件が一瞬めくれてから絞られる。
            // 読み直しの間は、出ている一覧をそのまま残す (届いたら差し替わる)。毎回スケルトンに
            // すると、並び替えや絞り込みのたびに一覧が消えてスクロール位置も失う。
            // スケルトンは出すものがまだ無い最初の読み込みだけ。
            if (vm.isLoading && vm.songs.isEmpty) || lyricsSearching {
                ScrollView {
                    ImasListSkeleton(rows: 12, thumb: .square)
                        .padding(.top, DS.sp3)
                }
                .scrollDisabled(true)
                .background(DS.bg)
            } else if vm.songs.isEmpty && filterBadgeCount > 0 && searchText.isEmpty && sheetQuery.picked == nil {
                ImasEmptyState(
                    systemImage: "line.3.horizontal.decrease",
                    title: String(localized: L10n.Songs.listFilterEmptyTitle),
                    message: String(localized: L10n.Common.filterEmptyMessage)
                )
            } else {
                let display = vm.displayedSongs
                // 検索欄の文か ChatGPT の答え (札) で引いたのに 0 曲。
                if (!searchText.isEmpty || sheetQuery.picked != nil) && display.isEmpty && !showsAskChatGPT {
                    let filters = narrowingLabels
                    if filters.isEmpty {
                        ImasEmptyState(
                            systemImage: "line.3.horizontal.decrease",
                            title: String(localized: L10n.Events.listSearchEmptyTitle),
                            message: String(localized: L10n.Songs.listSearchEmpty(query: searchText))
                        )
                    } else {
                        // 検索欄の文ではなく、ほかの絞り込みのせいで 0 曲。外せば何曲かも出す。
                        // ChatGPT の答えは端末のマイマーク等を知らずに選ぶので、ここで 0 曲になりうる。
                        let restCount = searchText.isEmpty ? sheetQuery.picked.map { $0.songIds.count } : vm.textOnlyCount
                        let rest = restCount.map { $0 > 0 ? String(localized: L10n.Songs.listWithoutFilters(count: $0)) : String(localized: L10n.Songs.listWithoutFiltersZero) } ?? ""
                        ImasEmptyState(
                            systemImage: "line.3.horizontal.decrease",
                            title: String(localized: L10n.Events.listSearchEmptyTitle),
                            message: String(localized: L10n.Songs.listNarrowedToZero(filters: filters.joined(separator: "・"), rest: rest)),
                            actionTitle: String(localized: L10n.Songs.listRemoveFilters),
                            action: {
                                AppAnalytics.tap("song_list.clear_narrowing")
                                clearNarrowingKeepingText()
                            }
                        )
                    }
                } else {
                    VStack(spacing: 0) {
                        countSortBar(count: display.count)
                            .frame(maxWidth: DS.readableContentWidth)
                            .frame(maxWidth: .infinity)
                        songsList(display)
                    }
                }
            }
        }
        // 空状態は自分では縦に伸びないので、そのままだと上下に白帯を残して
        // 画面の真ん中に浮く (スコープの件数チップまで一緒に下がる)。
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// 件数 + ソートコントロール (デザインの csort 行)。
    ///
    /// 並び替えはその場のメニューで切り替える。並びの名前はコアが返す (おまかせのときは
    /// 条件から決めた並び。披露を訊けば「披露回数順」、初披露なら「初披露の新しい順」)。
    private func countSortBar(count: Int) -> some View {
        ImasListSummary(
            count: count,
            unit: String(localized: L10n.Songs.song),
            sortOptions: Self.sortOptions.map(\.key),
            sortSelection: Binding(get: { vm.sortKey }, set: { changeSortKey($0) }),
            sortLabel: { key in Self.sortOptions.first { $0.key == key }?.label ?? vm.sortLabel },
            sortAscending: Binding(get: { vm.sortAscending }, set: { changeSortAscending($0) })
        )
    }

    private static var sortOptions: [SongSearchSortOption] { sortOptionsByLanguage.value }
    private static let sortOptionsByLanguage = PerLanguage { songSearchSortOptions(withUserMarks: true) }

    /// 軸を変えたら方向はその軸の既定に戻す。前の軸で選んだ向きを持ち越すと、
    /// 「披露回数順」が少ない順から始まるような、選んだ直後に意図と逆の並びになる。
    private func changeSortKey(_ key: String) {
        guard key != vm.sortKey else { return }
        AppAnalytics.tap("song_list.quick_sort")
        sortKey = key
        sortAscending = nil
        reload()
    }

    private func changeSortAscending(_ ascending: Bool) {
        guard ascending != vm.sortAscending else { return }
        AppAnalytics.tap("song_list.quick_sort_direction")
        if sortKey.isEmpty { sortKey = vm.sortKey }
        sortAscending = ascending
        reload()
    }

    /// 並び順の根拠として行に出す指標。その順で並べていない時は出さない。
    private func rowMetric(for songId: String) -> SongRowMetric? {
        if let count = vm.counts[songId] { return .performances(count) }
        if vm.sortKey == "collected_rate" {
            return .collectRate(collected: vm.collectedCounts[songId] ?? 0, total: vm.performanceCounts[songId] ?? 0)
        }
        return nil
    }

    /// 規則で拾い残しがあり、ChatGPT とつないでいる人にだけ「ChatGPTに聞く」を出す。
    private var showsAskChatGPT: Bool {
        guard listMode == .songs, !selectionMode, vm.searchViewText == searchText,
              let view = vm.searchView, !view.unmatchedWords.isEmpty else { return false }
        return ChatGPTPlanSession.shared.canUsePlan && naturalSearchAccepts(query: searchText)
    }

    private func songsList(_ display: [SongWithArtists]) -> some View {
        List {
            // 語の一部だけが当たった曲 (全部当たる曲が無いとき) の手前に見出しを 1 回。
            // 見出しを ForEach の中に条件つきで混ぜると、1 件が何行になるか決まらず、List が行を数えるために
            // 画面の外の曲まで全部組み立てる (約 2,000 曲で、画面が変わるたびに数百 ms 止まる)。
            // 見出しの前と後で ForEach を分け、1 件 = 1 行にそろえる。
            let near = vm.firstNearId.flatMap { id in display.firstIndex { $0.song.id == id } }
            ForEach(near.map { Array(display[..<$0]) } ?? display) { songRow($0) }
            if let near {
                ImasSectionHeader(String(localized: L10n.Songs.listNear), style: .small)
                    .listRowInsets(EdgeInsets(top: DS.Space.gapLoose, leading: DS.sp5, bottom: DS.Space.gapTight, trailing: DS.sp5))
                    .listRowBackground(DS.bg)
                    .listRowSeparator(.hidden)
                ForEach(Array(display[near...])) { songRow($0) }
            }
            if showsAskChatGPT {
                Button {
                    AppAnalytics.tap("song_list.ask_chatgpt")
                    let chips = (vm.searchView?.chips ?? []).filter(\.fromText).map { "\($0.kind) \($0.name)".trimmingCharacters(in: .whitespaces) }
                    naturalSearch = NaturalSearchQuery(text: searchText, chips: chips,
                                                       unmatchedWords: vm.searchView?.unmatchedWords ?? [])
                } label: {
                    HStack(spacing: DS.Space.rowGap) {
                        Image(systemName: "text.magnifyingglass")
                            .foregroundStyle(.tint)
                        Text(String(localized: L10n.Songs.listAskChatgpt)).imasText(.rowTitle)
                        Spacer(minLength: DS.Space.gap)
                        ImasRowChevron()
                    }
                    .frame(minHeight: DS.Size.touch)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .listRowInsets(EdgeInsets(top: 0, leading: DS.sp5, bottom: 0, trailing: DS.sp5))
                .listRowBackground(DS.surface)
            }
        }
        .listStyle(.plain)
        .readableContentMargins()
        .scrollContentBackground(.hidden)
        .background(DS.bg)
    }

    private func songRow(_ item: SongWithArtists) -> some View {
        // iOS 18 では Button label 内に Button (再生ボタン等) を
        // 入れ子にすると tap が両方とも吸われて反応領域が狭くなる。
        // 行全体は onTapGesture で受け、内側の再生ボタンは独立して機能させる。
        SongRowView(
            item: item,
            collectedCount: vm.collectedCounts[item.song.id],
            isMyPick: vm.myPickSongIds.contains(item.song.id),
            hasNote: vm.notedSongIds.contains(item.song.id),
            masteryLevel: UserMarkService.shared.mastery(songId: item.song.id),
            onCollectedTap: { sheetDestination = .songHistory(item.song) },
            tagVoteCount: selectedTags.count == 1 ? vm.tagVoteCounts[item.song.id] : nil,
            lyricsSnippets: vm.lyricsHits?[item.song.id] ?? [],
            searchMatch: titleWord.map { SongRowMatch(text: $0, scope: .title) },
            metric: rowMetric(for: item.song.id),
            note: vm.notes[item.song.id]
        )
        .contentShape(Rectangle())
        .onTapGesture {
            sheetDestination = .song(item.song)
        }
        .masterySwipe(songId: item.song.id) { playlistTarget = item.song }
        .listRowInsets(EdgeInsets(top: 0, leading: DS.sp5, bottom: 0, trailing: DS.sp5))
        .listRowBackground(DS.surface)
        .listRowSeparatorTint(DS.sep)
    }

    // MARK: - Data

    /// マーク集合に依存する絞り込みが効いているか (結果セット自体がマークで変わる)。
    /// これが効いている時はタブ再表示でも全件再取得して整合させる。
    private var isMarkDependentFilterActive: Bool {
        songSearchUsesUserMarks(query: composedQuery)
    }

    /// 行の曲名に色を敷く語 (条件の曲名の語の先頭)。
    private var titleWord: String? {
        composedQuery.words.first
    }
}
