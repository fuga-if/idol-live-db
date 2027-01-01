import Foundation
import os

/// SongSheetContent (楽曲詳細シート) のデータ取得・整形担当。
///
/// 役割分担 (IdolDetailViewModel / UnitDetailViewModel と同型):
/// - **VM (ここ)**: 5系統のデータ取得 — 楽曲メタ/歌唱者/披露履歴/回収公演/関連曲 (`songReading`)、
///   ブランド (`brandReading`)、ジャケ情報 (MusicKit)、コミュニティ (タグ/動画/ペンライト/
///   類似曲, `CommunityAPI`) — と、楽曲情報行 (`infoRows`) / クレジット分割 (`splitCredits`) の整形。
/// - **View 側**: セグメント・各種シート等の UI 状態、お気に入りトグル (UserMarkService) と
///   再生制御 (MusicKitService) の `@Observable` 観測、`songSeed` 由来の配色。
///
/// ⚠️ ポート未整備の依存 (`CommunityAPI` / `MusicKitService.fetchSongInfo`) は現行の到達方法を
/// この VM 内に閉じ込める。新規ポート化は Tags 担当が別途進めるため、ここでは切らない。
@MainActor
@Observable
final class DetailSheetViewModel {
    // MARK: - 楽曲メタ / 歌唱 / 履歴 (SongReading + BrandReading + MusicKit)
    private(set) var history: [PerformanceHistoryRow] = []
    /// 日付の行 (初出・CD 発売日・配信開始日)。読むまでは nil で、その間は初出 (release_date) だけ出す。
    private(set) var dateRows: [SongDateRow]?
    /// 「サブスク」の行の下に並べるリンク (未解禁で買える曲の「iTunes Store で買う」)。出すかはコアが決める。
    private(set) var streamLinks: [SongStreamLink] = []
    private(set) var originalArtists: [Idol] = []
    /// 原唱者がこの曲を歌うときの色 (idol id → `#RRGGBB`)。パート分けとペンライトの「アイドルの色」に使う。
    private(set) var singerColors: [String: String] = [:]
    private(set) var performerArtists: [Idol] = []
    private(set) var artworkInfo: MusicKitSongInfo?
    private(set) var brand: Brand?
    private(set) var collectedShows: [ShowWithEventName] = []
    /// 関連楽曲 (同シリーズ/同ユニット/歌唱共有, ローカル算出)。
    private(set) var relatedSongs: [Song] = []
    /// 同じ曲の別バージョン (ソロ Ver. / Remix 等)。一覧からは隠れているので、
    /// ここが唯一の到達手段になる。
    private(set) var variantSongs: [Song] = []
    /// 披露実績から出した共起曲と歌唱者 (共有コアのスナップショット走査。未ロード時は
    /// 同じ数え方の SQL 経路)。`.empty` になるのは披露 0 回の曲だけで、そのとき画面は
    /// 節を出さない。単位が 2 つある点は `SongPerformanceEvidence` の注記を参照。
    private(set) var performanceEvidence: SongPerformanceEvidence = .empty

    /// 「披露履歴」のライブの並び (歌唱者が全員出るこれからの公演と、披露した公演)。組み方はコア。
    private(set) var liveBoard: SongLiveBoard?

    // MARK: - コミュニティ (CommunityAPI + SongReading ミラー)
    private(set) var songVideos: [SongVideo] = []
    private(set) var penlightVotes: PenlightVoteResult?
    /// お気に入り・試聴・フル再生の数 (束ねに入っている。出せなかったときは nil)。
    private(set) var counts: SongDetailCounts?
    /// `counts` を読んだ時点でお気に入りが付いていたか。サーバの数はこの印を含んでいる。
    private var favoriteAtLoad = false
    private(set) var songTagData: SongTagListResponse?
    /// タグが似ている楽曲 (この曲が好きな人にはこれもおすすめ, サーバ算出)。
    private(set) var similarTagSongs: [Song] = []
    /// similarTagSongs の song.id → 共有タグ数。
    private(set) var similarSharedTags: [String: Int] = [:]

    // MARK: - 歌詞 (メモリのみ。束ね取得に同梱される)
    /// ⚠️ JASRAC 許諾の条件により、ここに載った歌詞をディスクへ書き出す経路を作らないこと
    /// (バックアップ・共有画像・ウィジェットブリッジ含む)。`Models/Lyrics.swift` の注記を参照。
    private(set) var lyrics: Lyrics?

    /// サーバ側データ (タグ / 類似曲 / ペンライト / 歌詞) の取得状態。
    /// 束ね 1 本で取るので状態も 1 つ。歌詞タブがローディング / 失敗の出し分けに使う。
    enum ServerDataState: Equatable {
        case loading
        case loaded
        case failed(String)
    }
    private(set) var serverDataState: ServerDataState = .loading

    private let songReading: any SongReading
    private let brandReading: any BrandReading
    private let unitReading: any UnitReading
    private let showReading: any ShowReading
    private let songDetailReading: any SongDetailReading
    private let performanceEvidenceReading: any PerformanceEvidenceReading
    /// 今この曲にお気に入りが付いているか (端末の印)。数を読んだ時点の印を覚えるのに使う。
    private let isFavoriteNow: @MainActor @Sendable (String) -> Bool
    /// 参加・視聴・申込の印 (端末)。披露履歴の「見た公演」と「参加予定」に使う。
    private let liveMarksNow: @MainActor @Sendable () -> LiveMarks

    nonisolated init(
        songReading: any SongReading = AppContainer.shared.songReading,
        brandReading: any BrandReading = AppContainer.shared.brandReading,
        unitReading: any UnitReading = AppContainer.shared.unitReading,
        showReading: any ShowReading = AppContainer.shared.showReading,
        songDetailReading: any SongDetailReading = AppContainer.shared.songDetailReading,
        performanceEvidenceReading: any PerformanceEvidenceReading = AppContainer.shared.performanceEvidenceReading,
        isFavoriteNow: @escaping @MainActor @Sendable (String) -> Bool = {
            UserMarkService.shared.bool(.favorite, entity: .song, id: $0)
        },
        liveMarksNow: @escaping @MainActor @Sendable () -> LiveMarks = { UserMarkService.shared.liveMarks() }
    ) {
        self.songReading = songReading
        self.brandReading = brandReading
        self.unitReading = unitReading
        self.showReading = showReading
        self.songDetailReading = songDetailReading
        self.performanceEvidenceReading = performanceEvidenceReading
        self.isFavoriteNow = isFavoriteNow
        self.liveMarksNow = liveMarksNow
    }

    /// 披露実績から出す共起曲の表示件数。関連楽曲 (8 件) と同じ長さに揃える。
    private static let coOccurringDisplayCount = 8
    /// 歌唱者の表示件数。全体曲は 50 人以上が歌っているので、上位だけ出して節を膨らませない。
    private static let singerDisplayCount = 10

    // MARK: - Loads (5系統)

    /// 楽曲メタ/歌唱者/披露履歴/回収公演/関連曲 + ブランド + ジャケ情報を取得し、
    /// 続けてコミュニティ系 (ペンライト/タグ/類似曲) も読む。
    func loadData(song: Song) async {
        // 読んだ値はまとめて入れる (1 つずつ入れると、そのたびに画面を組み直して重い)。
        do {
            let history = try await songReading.songPerformanceHistory(songId: song.id)
            let dateRows = try await songReading.songDateRows(songId: song.id)
            let streamLinks = (try? await songReading.songStreamLinks(songId: song.id)) ?? []
            let originalArtists = try await songReading.songArtists(songId: song.id, role: "original")
            let singerColors = try await songReading.songSingerColors(songId: song.id)
            let performerArtists = try await songReading.songArtists(songId: song.id, role: "performer")
            var brand: Brand?
            if let brandId = song.brandId {
                brand = try await brandReading.songBrands().first { $0.id == brandId }
            }
            let songVideos = try await songReading.songVideos(songId: song.id)
            let collectedShows = try await songReading.collectedShows(for: song.id)
            let relatedSongs = try await songReading.relatedSongs(to: song, limit: 8)
            let variantSongs = try await songReading.variantSongs(of: song)
            self.history = history
            self.dateRows = dateRows
            self.streamLinks = streamLinks
            self.originalArtists = originalArtists
            self.singerColors = singerColors
            self.performerArtists = performerArtists
            if brand != nil { self.brand = brand }
            self.songVideos = songVideos
            self.collectedShows = collectedShows
            self.relatedSongs = relatedSongs
            self.variantSongs = variantSongs
        } catch {
            Logger.database.error("load_failed song_details: \(error.localizedDescription)")
        }
        // 上の do とは別に取る。ここが throw しても曲名・履歴・歌唱者まで巻き添えで消えては
        // 困る (実績の節が 1 つ出ないだけで済ませたい) ので、失敗は .empty に倒す。
        // スナップショット未ロードは失敗ではない (アダプタが SQL 経路へ落ちる)。
        performanceEvidence = (try? await performanceEvidenceReading.songPerformanceEvidence(
            songId: song.id,
            coLimit: Self.coOccurringDisplayCount,
            singerLimit: Self.singerDisplayCount
        )) ?? .empty
        await loadLiveBoard(songId: song.id)
        artworkInfo = await MusicKitService.shared.fetchSongInfo(appleMusicId: song.appleMusicId)
        await loadServerData(song: song)
    }

    /// 披露履歴のライブの並びを組み直す (公演の画面で参加を付けて戻ってきたときにも呼ぶ)。
    func loadLiveBoard(songId: String) async {
        do {
            liveBoard = try await performanceEvidenceReading.songLiveBoard(
                songId: songId, marks: liveMarksNow(), nowEpochSeconds: JSTDay.nowEpochSeconds())
        } catch {
            Logger.database.error("load_failed song_live_board: \(error.localizedDescription)")
        }
    }

    /// 曲詳細で要るサーバ側データを **1 リクエスト**で取る (`GET /songs/{id}/detail`)。
    ///
    /// 以前はタグ / 類似曲 / ペンライトで 3 本叩いていた。曲詳細は最も開かれる画面なので、
    /// Worker 無料枠 (10万リクエスト/日) をここだけで食い潰さないよう束ねに置き換えた。
    /// 歌詞も同梱されるため、歌詞タブを常時読み込みにしてもリクエストは増えない。
    ///
    /// 個々の要素の nil は**エラーではなく「今は無い」**。空状態を出せばよい。
    /// `.failed` は通信そのものが失敗した時だけ。
    ///
    /// 束ねの結果は TTL キャッシュしない (曲を開くたびに 1 リクエスト)。束ねには
    /// my_vote / my_tag_ids といった自分の状態が入っており、投票やタグ付けのたびに
    /// 曲単位で無効化しないと開き直した時に古い自分の票が出る。1 オープン 1
    /// リクエストという単純な上限のほうが、無効化漏れで嘘を表示するより安全。
    /// ★ の横に出すお気に入りの数。読んだ時点から印が変わった分だけその場で足し引きする
    /// (送信は `PendingCommunityActions` が後から確実に届けるので、通信を待たずに動かす)。
    /// 数を読めていなければ nil。
    func favoriteCount(isFavorite: Bool) -> Int? {
        guard let counts else { return nil }
        let delta = (isFavorite ? 1 : 0) - (favoriteAtLoad ? 1 : 0)
        return max(0, counts.favorites + delta)
    }

    func loadServerData(song: Song) async {
        serverDataState = .loading
        do {
            let bundle = try await songDetailReading.songDetail(songId: song.id)
            songTagData = bundle.tags
            penlightVotes = bundle.penlight
            counts = bundle.counts
            favoriteAtLoad = isFavoriteNow(song.id)
            lyrics = bundle.lyrics
            await applySimilarSongs(bundle.similar)
            serverDataState = .loaded
        } catch {
            Logger.database.error("load_failed song_detail_bundle: \(error.localizedDescription)")
            serverDataState = .failed(
                (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            )
        }
    }

    /// 参考動画をローカル DB から再読込する (投稿/編集成功後の反映)。
    func loadCommunityContent(song: Song) async {
        do {
            songVideos = try await songReading.songVideos(songId: song.id)
        } catch {
            Logger.database.error("load_failed song_community: \(error.localizedDescription)")
        }
    }

    /// 束ねに入っていたタグ類似のおすすめ楽曲を、ローカル DB で Song に解決する。
    ///
    /// サーバは候補を近い順に多め (30 件) 返すので、そこから表示分を**毎回抽選**する。
    /// 近さを重みにした重み付き抽選なので、似ている曲が中心に出つつ、
    /// 少しだけタグが被っている曲もときどき混ざる。曲を開き直すと顔ぶれが変わる。
    private func applySimilarSongs(_ response: SimilarSongsResponse?) async {
        guard let response else { return }
        let picked = WeightedSampling.pick(
            response.songs, count: Self.similarSongsDisplayCount, weight: \.pickWeight)
        let ids = picked.map(\.songId)
        guard !ids.isEmpty,
              let resolved = try? await songReading.songs(criterion: .songIds(ids, title: "")) else { return }
        let byId = Dictionary(resolved.map { ($0.song.id, $0.song) }) { a, _ in a }
        similarSharedTags = Dictionary(picked.map { ($0.songId, $0.sharedTags) }) { a, _ in a }
        // 抽選順 (重み付きのランダム順) を維持する。
        similarTagSongs = ids.compactMap { byId[$0] }
    }

    /// おすすめとして画面に出す件数。候補はサーバから多めに取り、ここまで絞る。
    private static let similarSongsDisplayCount = 6

    // MARK: - 変更後の再取得 (あえて個別エンドポイントを使う)
    //
    // 投票 / タグ付けの直後に更新が要るのは**その 1 系統だけ**。ここで束ね
    // (`/songs/{id}/detail`) を叩き直すと、変わっていない類似曲や歌詞まで丸ごと取り直す
    // ことになり、束ねでリクエストを減らした意味が薄れる (しかも歌詞は重い)。
    // 初回ロードは束ね 1 本、以後の部分更新は個別 1 本、が最小になる。
    // サーバ側の個別エンドポイントは残るので、この経路は今後も有効。

    /// ペンライト投票の集計を取り直す (投票 / 取消の直後)。
    func loadPenlightVotes(song: Song) async {
        penlightVotes = try? await CommunityAPI.shared.penlightVotes(songId: song.id)
    }

    /// 曲タグ一覧を取り直す (タグ付け / 取り外しの直後)。
    ///
    /// 類似曲もタグ分布に依存するが、1 人のタグ付けで並びが変わるほどではないので
    /// ここでは取り直さない (次に曲を開いた時の束ねで反映される)。
    func loadSongTags(song: Song) async {
        songTagData = try? await CommunityAPI.shared.songTags(songId: song.id)
    }

    /// 自分の付けたタグを外し、タグ一覧を再取得する。
    /// 付いているタグに自分も 1 票入れる (札を押したとき)。
    func voteSongTag(song: Song, tagId: String) async {
        try? await CommunityAPI.shared.applySongTags(songId: song.id, tagIds: [tagId])
        await loadSongTags(song: song)
    }

    func removeSongTag(song: Song, tagId: String) async {
        try? await CommunityAPI.shared.removeSongTag(songId: song.id, tagId: tagId)
        await loadSongTags(song: song)
    }

    // MARK: - 非同期遷移解決

    /// ユニット行タップ時に unitId から Unit を解決する。
    func resolveUnit(id: String) async -> Unit? {
        try? await unitReading.unit(id: id)
    }

    /// 披露履歴/回収公演の行タップ時に showId から Show を解決する。
    func resolveShow(id: String) async -> Show? {
        try? await showReading.show(id: id)
    }

    // MARK: - 整形 (楽曲情報行 / クレジット)

    /// アーティスト = 歌唱アイドル名連結 (なければ singerLabel / unitName)。
    /// 全体曲 (6 人以上) は名義 (`765 MILLION ALLSTARS` など) に畳む。規則はコア (`songArtistLine`)。
    func artistLine(for song: Song) -> String? {
        artistLineInfo(for: song)?.text
    }

    /// 畳む前の全員ぶん。「歌唱者をコピー」はこちらを使う。
    func fullArtistLine(for song: Song) -> String? {
        artistLineInfo(for: song)?.fullText
    }

    /// 歌唱者行の中身 (表示・全員ぶん・畳んだか)。
    func artistLineInfo(for song: Song) -> SongArtistLine? {
        songArtistLine(unitName: song.unitName, singerLabel: song.singerLabel,
                       artistNames: originalArtists.map(\.name))
    }

    /// 「楽曲情報」セクションの行を宣言的モデルとして組み立てる。
    /// 描画 (ImasLabeledRow 等) と divider は View 側がインデックスから行う。
    func infoRows(for song: Song) -> [SongInfoRow] {
        var rows: [SongInfoRow] = []

        // 「よみ」は検索で使う値。画面に出しておかないと、間違っていても
        // 「この曲が出てこない」としか思われず直しようがない (機械生成ぶんが混ざっている)。
        // 曲名のすぐ下に置いて、誤りに気づけるようにする。
        if let kana = song.titleKana, !kana.isEmpty {
            rows.append(SongInfoRow(key: String(localized: L10n.Songs.infoKana), kind: .plain(value: kana, mono: false)))
        }
        if let artistLine = artistLine(for: song) {
            rows.append(SongInfoRow(key: String(localized: L10n.Songs.infoArtist), kind: .plain(value: artistLine, mono: false)))
        }
        if let brand {
            rows.append(SongInfoRow(key: String(localized: L10n.Events.infoBrand),
                                    kind: .navigate(value: brand.shortName,
                                                    destination: .filteredSongs(.brand(id: brand.id, label: brand.shortName)))))
        }
        if !song.songType.isEmpty, song.songType != "unknown" {
            rows.append(SongInfoRow(key: String(localized: L10n.Songs.infoType),
                                    kind: .navigate(value: song.songTypeLabel,
                                                    destination: .filteredSongs(.songType(song.songType))),
                                    field: .songType))
        }
        if let composer = song.composer {
            rows.append(SongInfoRow(key: composer == song.arranger ? String(localized: L10n.Songs.infoComposerArranger) : String(localized: L10n.Songs.composer),
                                    kind: .credit(names: splitCredits(composer))))
        }
        if let arranger = song.arranger, arranger != song.composer {
            rows.append(SongInfoRow(key: String(localized: L10n.Songs.arranger), kind: .credit(names: splitCredits(arranger))))
        }
        if let lyricist = song.lyricist {
            rows.append(SongInfoRow(key: String(localized: L10n.Songs.lyricist), kind: .credit(names: splitCredits(lyricist))))
        }
        if let cdSeries = song.cdSeries {
            rows.append(SongInfoRow(key: String(localized: L10n.Songs.filterCdSeries),
                                    kind: .navigate(value: cdSeries, destination: .filteredSongs(.cdSeries(cdSeries)))))
        }
        for dateRow in dateRows(for: song) {
            let year = String(dateRow.date.prefix(4))
            // 「その年の曲」の一覧は release_date で引くので、飛べるのはその日付の初出の行だけ。
            if dateRow.kind == .firstAppearance, year.count == 4, Int(year) != nil {
                rows.append(SongInfoRow(key: dateRow.label,
                                        kind: .navigate(value: dateRow.display,
                                                        destination: .filteredSongs(.releaseYear(year)))))
            } else {
                rows.append(SongInfoRow(key: dateRow.label, kind: .plain(value: dateRow.display, mono: false)))
            }
            // 「サブスク」の行のすぐ下に、未解禁で買える曲の購入の行 (iTunes Store で開く)。
            if dateRow.kind == .streaming {
                for link in streamLinks {
                    guard let url = Self.storeURL(link) else { continue }
                    rows.append(SongInfoRow(key: link.label, kind: .external(url: url)))
                }
            }
        }
        if let dur = durationValue(for: song) {
            rows.append(SongInfoRow(key: String(localized: L10n.Songs.infoDuration), kind: .plain(value: dur, mono: true), field: .duration))
        }
        if let tempo = songTempoLabel(bpm: song.bpm) {
            rows.append(SongInfoRow(key: String(localized: L10n.Songs.infoBpm), kind: .plain(value: tempo, mono: true)))
        }
        if let unitId = song.unitId, let unitName = song.unitName {
            rows.append(SongInfoRow(key: String(localized: L10n.Idols.listTabUnits), kind: .unit(value: unitName, unitId: unitId)))
        }
        return rows
    }

    /// コアから読んだ日付の行。読む前は release_date だけの初出の行で埋める (行が後から増えるだけで、
    /// 初出の行が一瞬消えることはない)。
    private func dateRows(for song: Song) -> [SongDateRow] {
        if let dateRows { return dateRows }
        guard let date = song.releaseDate, !date.isEmpty else { return [] }
        return [SongDateRow(kind: .firstAppearance, label: String(localized: L10n.Songs.editFirstAppearance), date: date, detail: nil, display: date)]
    }

    /// 購入の行の開き先。iTunes Store の曲は `itms://` で iTunes Store アプリを開く
    /// (`https://music.apple.com/...` のままだと Apple Music アプリが開く)。
    static func storeURL(_ link: SongStreamLink) -> URL? {
        if link.service == "itunes", let comps = URLComponents(string: link.url) {
            var c = comps
            c.scheme = "itms"
            c.host = "itunes.apple.com"
            if let url = c.url { return url }
        }
        return URL(string: link.url)
    }

    /// クレジット文字列を区切り文字で複数名に分割する。
    /// クレジット欄を人ごとに割る。
    ///
    /// 規則はコア (imas-core `domain/credit_names.rs`) が持つ。区切り文字で素朴に割ると
    /// 括弧の内側で壊れる (「佐高陵平(Hifumi,Inc.)」が「佐高陵平(Hifumi」と「Inc.)」になる)。
    /// ここに書き直すと `creators` の表記とずれ、同じ人が二通りに分かれる。
    func splitCredits(_ s: String) -> [String] {
        splitCreditNames(text: s)
    }

    private func durationValue(for song: Song) -> String? {
        guard let sec = song.durationSec, sec > 0 else { return nil }
        return String(format: "%d:%02d", sec / 60, sec % 60)
    }
}

/// 「楽曲情報」行の宣言的モデル。View はこの kind に応じて行を描画する。
struct SongInfoRow: Identifiable {
    let id = UUID()
    /// 画面に出す行の見出し (言語で変わる)。行を探すときは `field` を見る。
    let key: String
    let kind: Kind
    /// 詳細の頭が拾う行の印。
    var field: Field?

    enum Field {
        case songType, duration
    }

    enum Kind {
        /// タップ不可の値表示 (mono=等幅)。
        case plain(value: String, mono: Bool)
        /// 値タップで destination へ遷移。
        case navigate(value: String, destination: DetailDestination)
        /// クレジット (作曲/作詞/編曲): 名前ごとに creator 絞り込みへ。
        case credit(names: [String])
        /// ユニット: タップ時に unitId から Unit を非同期解決して遷移。
        case unit(value: String, unitId: String)
        /// アプリの外 (iTunes Store など) へ開く行。`key` が行の文言。
        case external(url: URL)
    }

    /// 行が持つ値だけを文字列で (遷移・等幅などの飾りを落とした生の表示値)。
    /// 詳細の頭の印字 (タイプ・配信日・再生時間) は、ここから拾って「出すかどうか」の
    /// 判断を `infoRows` 側 1 箇所だけに保つ (同じ条件を画面側で書き直さない)。
    var displayValue: String {
        switch kind {
        case .plain(let value, _): return value
        case .navigate(let value, _): return value
        case .credit(let names): return displayNames(kind: .creator, names: names).joined(separator: "、")
        case .unit(let value, _): return value
        case .external: return key
        }
    }
}
