import Foundation
import os

/// SongListView のデータ取得・絞り込みオーケストレーション担当。
///
/// 役割分担:
/// - **コア**: 検索欄の文 → 条件と札 (`songSearchView`)、条件 → 一覧と並び (`songSearch`)。
///   絞り込み・並び・行の一言の規則は全部コアにある。
/// - **VM (ここ)**: 端末の集合 (マーク・タグ・コールガイド・歌詞の当たり) を解決して
///   `SongSearchContext` に詰め、コアに 1 回で引かせる。行アイコン用のマーク集合・回収数の
///   bulk 取得。端末の AI に文を読ませる (拾い残しがあって打つ手が止まったときだけ)。
/// - **View 側**: 検索欄の文・外した札・絞り込みシートの条件・並び・表示モード等の UI 状態を保持し、
///   `SongListRequest` にまとめて VM へ渡す。
@MainActor
@Observable
final class SongListViewModel {
    private(set) var songs: [SongWithArtists] = []
    /// 直近に読み終えた条件。同じ条件での読み直しを省く判断に使う (画面側が見比べる)。
    @ObservationIgnored private(set) var lastLoadedRequest: SongListRequest?
    /// 表示する行 (= `songs`)。以前は検索語で手元を絞っていた名残の名前。
    var displayedSongs: [SongWithArtists] { songs }
    private(set) var isLoading = false

    /// song_id → 行に添える条件の説明 (「初披露 2025.03.30 …」)。
    private(set) var notes: [String: String] = [:]
    /// song_id → 行の末尾に出す回数 (条件に合った披露の回数。披露回数順のとき)。
    private(set) var counts: [String: Int] = [:]
    /// 最初の「近い曲」の song_id (この行の手前に見出し「近い曲」を出す)。
    private(set) var firstNearId: String?
    /// 0 曲のとき、検索欄の文だけ (絞り込みを外す) なら何曲か。0 曲でなければ nil。
    private(set) var textOnlyCount: Int?
    /// 実際に使った並び (おまかせのときはコアが条件から決めたもの)。
    private(set) var sortKey: String = ""
    private(set) var sortLabel: String = ""
    private(set) var sortAscending: Bool = false

    /// 検索欄の文から組んだ条件・札・色の範囲 (コアの `songSearchView`)。
    private(set) var searchView: SongSearchView?
    /// `searchView` を作った文 (打ち進めて変わっていたら色を敷かない)。
    private(set) var searchViewText: String = ""
    /// 端末の AI の答え。文が変わったら捨てる。
    private(set) var aiShape: SongSearchAiShape?
    private var aiTask: Task<Void, Never>?
    private var viewTask: Task<Void, Never>?

    // 行アイコン用のマーク集合・回収数 (song_id ベース)。
    private(set) var collectedCounts: [String: Int] = [:]
    /// song_id → 全公演での披露回数。回収率順の行に出す (分母)。それ以外の並びでは読まない。
    private(set) var performanceCounts: [String: Int] = [:]
    private(set) var myPickSongIds: Set<String> = []
    private(set) var notedSongIds: Set<String> = []

    // タグ絞り込みの解決済み集合 (selectedTags から導出)。
    private(set) var tagSongIds: Set<String>?
    private(set) var tagVoteCounts: [String: Int] = [:]
    /// 直近の `resolveTagFilter` がオフライン等で失敗したか。
    /// 失敗時は「タグに合致する曲が0件」と誤読させないよう、絞り込み自体は適用せず本フラグで通知する。
    private(set) var tagFilterError = false

    /// 文の「爽やかな曲」「ロックな曲」に要るタグを引けなかったか。引けた分だけで当て、本フラグで知らせる。
    private(set) var topicTagError = false

    // コールガイド絞り込みの解決済み集合 (サーバの整備状況から導出)。
    /// コールガイドがある曲の song_id 集合 (nil = この絞り込みなし)。
    private(set) var callGuideSongIds: Set<String>?
    /// 直近の `resolveCallGuideFilter` がオフライン等で失敗したか。
    /// タグ側と同じく、失敗時は絞り込みを適用せず本フラグだけ立てる。
    private(set) var callGuideFilterError = false
    /// 集合がサーバ上限 (200 件) で打ち切られているか。
    /// 歌詞のタイミングがある曲の song_id 集合 (nil = この絞り込みなし)。解決の仕方はコールガイドと同じ。
    private(set) var lyricTimingSongIds: Set<String>?
    private(set) var lyricTimingFilterError = false
    private var currentLyricTimingResolveId = UUID()
    private(set) var partSongIds: Set<String>?
    private(set) var partFilterError = false
    private var currentPartResolveId = UUID()
    /// 歌詞が公開されている曲の song_id 集合 (nil = この絞り込みなし)。失敗規約はコールガイドと同じ。
    private(set) var lyricsSongIds: Set<String>?
    private(set) var lyricsFilterError = false
    private var currentLyricsResolveId = UUID()
    /// `resolveCallGuideFilter` の世代。`await` の間にトグルが動いていたら古い応答は捨てる。
    private var currentCallGuideResolveId = UUID()

    /// KAMISABI 絞り込み中の所持コンプ。絞っていないときは nil (View 側はこれの有無だけを見る)。
    /// **分子・分母とも Swift 側では数え直さない** — 値そのものがコアの
    /// `SnapshotStore.kamisabiCompletion` の返り値そのまま (規則はコア一本)。
    private(set) var kamisabiCompletion: KamisabiCompletion?
    /// 直近の `load()` で使った KAMISABI 絞り込み状態。`refreshMarkDisplays()` は
    /// リクエストを持たないので、同じ条件で引き直すためにここへ控えておく。
    private var kamisabiFilterActive = false
    private var kamisabiBrandId: String?

    private var loadTask: Task<Void, Never>?
    private var currentTaskId: UUID = UUID()

    private let songReading: any SongReading
    private let search: any SongSearchReading
    /// コールガイド・タイミング絞り込みの母集合 (端末に覚えた印)。注入にしてフェイクを差せるようにしてある。
    private let annotations: any LyricAnnotationProviding
    /// 「歌詞がある曲のみ」の母集合 (サーバの公開曲 id。本文は取らない)。
    private let lyricsReading: any LyricsQuizReading
    private var markService: UserMarkService { UserMarkService.shared }

    nonisolated init(
        songReading: any SongReading = AppContainer.shared.songReading,
        search: any SongSearchReading = AppContainer.shared.songSearchReading,
        annotations: any LyricAnnotationProviding = LyricAnnotationStore.shared,
        lyricsReading: any LyricsQuizReading = AppContainer.shared.lyricsQuizReading
    ) {
        self.songReading = songReading
        self.search = search
        self.annotations = annotations
        self.lyricsReading = lyricsReading
    }

    @discardableResult
    func scheduleLoad(_ request: SongListRequest, debounce: Bool) -> Task<Void, Never> {
        loadTask?.cancel()
        let task = Task {
            if debounce {
                try? await Task.sleep(for: .milliseconds(200))
                guard !Task.isCancelled else { return }
            }
            await load(request)
        }
        loadTask = task
        return task
    }

    func load(_ request: SongListRequest) async {
        let taskId = UUID()
        currentTaskId = taskId
        isLoading = true
        defer {
            if currentTaskId == taskId { isLoading = false }
        }
        do {
            try Task.checkCancellation()
            // コンプ率バナーの分母をここで確定する。「表示中の一覧の絞り込み結果」を数えると
            // ブランド/マイマーク/検索語のたびに分母が動いてしまう (KAMISABI はブランドごとの
            // 別商品なので、単一ブランド選択中ならその商品の分母、それ以外は nil = 全商品合算)。
            kamisabiFilterActive = request.query.hidden.kamisabiOnly
            kamisabiBrandId = request.query.brands.count == 1 ? request.query.brands.first : nil
            let context = try await searchContext(request)
            let listing = try await search.search(query: request.query, context: context)
            try Task.checkCancellation()
            var results = listing.songs

            // アイドルアイコン用の performer idol と、回収率の分母は互いに独立なので並べて投げる。
            let songIds = results.map(\.song.id)
            async let performerMapTask = songReading.songPerformerIdolsMap(songIds: songIds)
            async let countsTask = listing.sortKey == "collected_rate"
                ? songReading.songPerformanceCounts() : [:]
            let performerMap = (try? await performerMapTask) ?? [:]
            let totals = (try? await countsTask) ?? [:]
            for i in results.indices {
                results[i].performerIdols = performerMap[results[i].song.id] ?? []
            }
            // 世代ガード: await の間により新しい load が始まっていたら、この結果は stale なので捨てる。
            // 絞り込みのせいで 0 曲なら、文だけなら何曲かも数える (「外すと N 曲」)。
            var textOnly: Int?
            if results.isEmpty, !request.text.trimmingCharacters(in: .whitespaces).isEmpty {
                textOnly = try? await search.countTextOnly(text: request.text, dismissed: request.dismissed, context: context)
            }
            guard currentTaskId == taskId else { return }
            firstNearId = listing.firstNearId
            textOnlyCount = textOnly
            performanceCounts = totals
            notes = listing.notes
            counts = listing.counts
            sortKey = listing.sortKey
            sortLabel = listing.sortLabel
            sortAscending = listing.ascending
            songs = results
            lastLoadedRequest = request
            await refreshMarkDisplays()
        } catch is CancellationError {
            // キャンセル済み
        } catch {
            Logger.database.error("load_failed songs: \(error.localizedDescription)")
        }
    }

    /// 検索の条件が要る端末の集合を解決する。要らない集合は空 / nil のまま (取りに行かない)。
    private func searchContext(_ request: SongListRequest) async throws -> SongSearchContext {
        let q = request.query
        var ctx = SongSearchContext(
            collectedIds: [], favoriteIds: [], noteIds: [], myPickSongIds: [], tagSongIds: nil,
            tagVoteCounts: [:], callGuideSongIds: nil, lyricTimingSongIds: nil, partSongIds: nil,
            lyricsSongIds: nil, lyricsHitIds: nil, attendedShowIds: [], attendedEventIds: [])
        if q.mine.collected != nil {
            ctx.collectedIds = Array(markService.autoCollectedSongIds())
        }
        if q.mine.favorite {
            ctx.favoriteIds = markService.allMarked(kind: .favorite, entity: .song)
        }
        if q.mine.note {
            ctx.noteIds = markService.allMarked(kind: .note, entity: .song)
        }
        if q.mine.myPick {
            ctx.myPickSongIds = Array(await myPickSongIdSet())
        }
        // 集合 AND なので、要求が下りていないときや解決に失敗したときは nil のまま = 絞り込みなし。
        if !q.mine.tags.isEmpty, let tagSongIds {
            ctx.tagSongIds = Array(tagSongIds)
            ctx.tagVoteCounts = tagVoteCounts.mapValues { Int64($0) }
        }
        ctx.tagVotes = await topicTagVotes(search.neededTags(query: q))
        if q.has.callGuide { ctx.callGuideSongIds = callGuideSongIds.map(Array.init) }
        if q.has.lyricTiming { ctx.lyricTimingSongIds = lyricTimingSongIds.map(Array.init) }
        if q.has.parts { ctx.partSongIds = partSongIds.map(Array.init) }
        if q.has.lyrics { ctx.lyricsSongIds = lyricsSongIds.map(Array.init) }
        if q.lyrics != nil, let lyricsHits { ctx.lyricsHitIds = Array(lyricsHits.keys) }
        return ctx
    }

    /// 雰囲気・ジャンル・季節や題材の条件に要るタグの、付いた曲と人数。1 つでも引けなければ nil
    /// (空で返すと、オフラインで一覧が空になる)。何人からを当たりにするかはコアが決める。
    private func topicTagVotes(_ tagIds: [String]) async -> [SongTagVotes]? {
        guard !tagIds.isEmpty else {
            topicTagError = false
            return nil
        }
        var votes: [SongTagVotes] = []
        for id in tagIds {
            guard let songs = try? await CommunityAPI.shared.tag(id: id).songs else {
                // 打ち直しで取りやめた引き直しは、失敗として見せない。
                if !Task.isCancelled { topicTagError = true }
                return nil
            }
            votes += songs.map { SongTagVotes(tagId: id, songId: $0.songId, votes: Int64($0.voteCount)) }
        }
        topicTagError = false
        return votes
    }

    // MARK: - 検索欄の文

    /// 検索欄の文・外した札・絞り込みシートの条件から、条件と札を組み直す。
    ///
    /// 打つたびに呼ぶ。コアの文の読みは数 ms なので待たせない。読み終えたら `onReady` で
    /// 画面に一覧を引き直させる (一覧は画面側が少し待ってから引く)。
    func updateSearchView(text: String, dismissed: [String], sheet: SongSearchQuery,
                          onReady: @escaping @MainActor () -> Void) {
        viewTask?.cancel()
        if text != searchViewText {
            // 文が変わったら AI の答えは捨てる (前の文に対する答え)。
            aiTask?.cancel()
            aiShape = nil
        }
        let ai = aiShape
        viewTask = Task { [weak self] in
            guard let self else { return }
            do {
                let view = try await self.search.view(text: text, dismissed: dismissed, sheet: sheet, ai: ai)
                guard !Task.isCancelled else { return }
                self.searchView = view
                self.searchViewText = text
                onReady()
                self.scheduleAI(text: text, dismissed: dismissed, sheet: sheet, view: view, onReady: onReady)
            } catch {
                Logger.database.error("song_search_view_failed: \(error.localizedDescription)")
            }
        }
    }

    /// 規則で拾い残しがあり、打つ手が止まったら端末の AI に文を読ませる。
    private func scheduleAI(text: String, dismissed: [String], sheet: SongSearchQuery,
                            view: SongSearchView, onReady: @escaping @MainActor () -> Void) {
        guard view.needsAi, aiShape == nil, SongSearchOnDeviceAI.isAvailable else { return }
        aiTask?.cancel()
        aiTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(800))
            guard !Task.isCancelled else { return }
            // 拾えなかった語ごとに名前の候補を添えた文を渡す (文の組み立てはコア)。
            let prompt = (try? await self?.search.aiPrompt(text: text, dismissed: dismissed)) ?? text
            guard !Task.isCancelled, let shape = await SongSearchOnDeviceAI.read(prompt) else { return }
            guard !Task.isCancelled, let self, self.searchViewText == text else { return }
            self.aiShape = shape
            self.updateSearchView(text: text, dismissed: dismissed, sheet: sheet, onReady: onReady)
        }
    }

    /// 打っている途中の語の候補 (検索モードの欄の下に出す)。
    func suggestions(for text: String) async -> [SongSearchSuggestion] {
        (try? await search.suggest(text: text)) ?? []
    }

    /// 検索モードの大きな欄に色を敷く範囲 (一覧の条件は組み直さない)。
    func highlights(for text: String, dismissed: [String], sheet: SongSearchQuery) async -> [TextSpan] {
        (try? await search.view(text: text, dismissed: dismissed, sheet: sheet, ai: nil))?.highlights ?? []
    }

    /// 歌詞検索の結果 (song_id → 一致箇所)。非 nil の間は条件の `lyrics` にこれで当てる。
    ///
    /// スニペットまで一緒に持つのは、行に「どこで引っかかったか」を出すため。
    private(set) var lyricsHits: [String: [LyricsSnippet]]?

    /// 歌詞の検索語に当たった曲を引いて持つ (`nil` を渡すと捨てる)。
    func setLyricsHits(_ hits: [String: [LyricsSnippet]]?) {
        lyricsHits = hits
    }

    /// 一覧行アイコン用のマイマーク集合・回収数を bulk 取得する。
    /// 曲データ本体の再取得を伴わないので、タブ再表示時の軽量リフレッシュにも使う。
    func refreshMarkDisplays() async {
        notedSongIds = Set(markService.allMarked(kind: .note, entity: .song))
        myPickSongIds = await myPickSongIdSet()
        collectedCounts = (try? await songReading.songCollectedCounts()) ?? [:]
        await refreshKamisabiCompletion()
    }

    /// KAMISABI 所持コンプの再計算。絞り込んでいないときは nil に戻す。
    /// `load()` と、マーク変更後の再表示 (`refreshMarkDisplays`) の両方から呼ぶ
    /// (曲詳細でカードを所持済みにして一覧へ戻ってきたときに数字を追従させるため)。
    private func refreshKamisabiCompletion() async {
        guard kamisabiFilterActive else {
            kamisabiCompletion = nil
            return
        }
        let ownedIds = markService.allMarked(kind: .owned, entity: .song)
        kamisabiCompletion = try? await songReading.kamisabiCompletion(brandId: kamisabiBrandId, ownedSongIds: ownedIds)
    }

    /// 担当アイドルが原唱に絡む曲の song_id 集合。担当未設定なら空集合。
    private func myPickSongIdSet() async -> Set<String> {
        let pickIdols = Set(markService.allMarked(kind: .myPick, entity: .idol))
        guard !pickIdols.isEmpty else { return [] }
        return (try? await songReading.songIdsWithAnyArtist(idolIds: pickIdols)) ?? []
    }

    /// タグ絞り込みの song_id 集合を解決する。複数選択時は各タグの song_id 集合の **積集合** (AND)。
    /// 空なら絞り込み解除。単一タグ時のみ票数バッジ用に voteCount を保持する。
    /// 取得失敗時 (オフライン等) は `tagFilterError` を立てて絞り込みを適用しない
    /// (「タグに合致する曲が0件」と「取得失敗」を区別し、オフライン時に一覧を誤って空にしないため)。
    func resolveTagFilter(_ tags: [CommunityTag]) async {
        guard !tags.isEmpty else {
            tagSongIds = nil
            tagVoteCounts = [:]
            tagFilterError = false
            return
        }
        var intersection: Set<String>?
        var counts: [String: Int] = [:]
        var failed = false
        for tag in tags {
            do {
                let tagSongs = try await CommunityAPI.shared.tag(id: tag.id).songs
                let ids = Set(tagSongs.map(\.songId))
                intersection = intersection.map { $0.intersection(ids) } ?? ids
                if tags.count == 1 {
                    counts = Dictionary(tagSongs.map { ($0.songId, $0.voteCount) }, uniquingKeysWith: { a, _ in a })
                }
            } catch {
                failed = true
            }
        }
        tagFilterError = failed
        guard !failed else {
            // 失敗時は絞り込み状態を変更しない (stale な既存集合を保持し、誤って0件にしない)。
            return
        }
        tagSongIds = intersection ?? []
        tagVoteCounts = counts
    }

    /// 「コールガイドがある曲のみ」の song_id 集合を解決する。
    ///
    /// 母集合は端末に覚えた印 (`LyricAnnotationStore`。古ければ取り直す)。失敗規約は
    /// `resolveTagFilter` と同じ: **取得に失敗したら絞り込みを適用しない**
    /// (`callGuideSongIds` を触らず `callGuideFilterError` だけ立てる)。オフラインで一覧を誤って空にしないため。
    func resolveCallGuideFilter(_ enabled: Bool) async {
        let resolveId = UUID()
        currentCallGuideResolveId = resolveId
        guard enabled else {
            callGuideSongIds = nil
            callGuideFilterError = false
            return
        }
        do {
            let ids = try await annotations.songIds(.calls)
            // 取得中にトグルが OFF に戻って (or 押し直されて) いたら、この結果は stale。
            guard currentCallGuideResolveId == resolveId else { return }
            callGuideSongIds = ids
            callGuideFilterError = false
        } catch {
            guard currentCallGuideResolveId == resolveId else { return }
            callGuideFilterError = true
        }
    }

    /// 「歌詞のタイミングがある曲のみ」の song_id 集合を解決する。規約は `resolveCallGuideFilter` と同じ。
    func resolveLyricTimingFilter(_ enabled: Bool) async {
        let resolveId = UUID()
        currentLyricTimingResolveId = resolveId
        guard enabled else {
            lyricTimingSongIds = nil
            lyricTimingFilterError = false
            return
        }
        do {
            let ids = try await annotations.songIds(.timings)
            guard currentLyricTimingResolveId == resolveId else { return }
            lyricTimingSongIds = ids
            lyricTimingFilterError = false
        } catch {
            guard currentLyricTimingResolveId == resolveId else { return }
            lyricTimingFilterError = true
        }
    }
    /// 「パート分けがある曲のみ」の song_id 集合を解決する。規約は `resolveCallGuideFilter` と同じ。
    func resolvePartFilter(_ enabled: Bool) async {
        let resolveId = UUID()
        currentPartResolveId = resolveId
        guard enabled else {
            partSongIds = nil
            partFilterError = false
            return
        }
        do {
            let ids = try await annotations.songIds(.parts)
            guard currentPartResolveId == resolveId else { return }
            partSongIds = ids
            partFilterError = false
        } catch {
            guard currentPartResolveId == resolveId else { return }
            partFilterError = true
        }
    }

    /// 「歌詞がある曲のみ」の song_id 集合を解決する (`GET /lyrics/published`)。規約は `resolveCallGuideFilter` と同じ。
    func resolveLyricsFilter(_ enabled: Bool) async {
        let resolveId = UUID()
        currentLyricsResolveId = resolveId
        guard enabled else {
            lyricsSongIds = nil
            lyricsFilterError = false
            return
        }
        do {
            let ids = try await lyricsReading.publishedSongIds()
            guard currentLyricsResolveId == resolveId else { return }
            lyricsSongIds = Set(ids)
            lyricsFilterError = false
        } catch {
            guard currentLyricsResolveId == resolveId else { return }
            lyricsFilterError = true
        }
    }

}

/// SongListView の現在の UI 状態を、データ取得に必要な純粋値へまとめたリクエスト。
struct SongListRequest: Equatable {
    /// 一覧を引く条件。絞り込みシート・検索欄の文・端末 AI の答え・画面の軸 (ブランド・マイマーク・
    /// タグ・コール等・KAMISABI・並び) を合わせたもの。端末の集合の解決は VM が持つ。
    var query: SongSearchQuery
    /// 検索欄の文と外した札 (0 曲のとき、文だけなら何曲かを数えるため)。
    var text: String = ""
    var dismissed: [String] = []
}

extension SongSortOrder {
    /// 楽曲一覧を開いた時の並び。新しい曲から見たい使い方が主なのでリリース日順
    /// (降順 = 新しい順)。解除ボタンもここへ戻す。
    static let listDefault: SongSortOrder = .releaseDate
}
