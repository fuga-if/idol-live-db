import Foundation

/// 楽曲マスタの読み取りポート (driven port)。
///
/// Presentation はこのポートに依存し、永続化の具象 (`AppDatabase` / GRDB) を知らない。
/// 実装は `Adapters/Persistence/CoreSongRepository` (共有コアのスナップショット)。
///
/// ⚠️ Domain 規約: このファイルは `SwiftUI` / `GRDB` / `CloudKit` を import しない。
protocol SongReading: Sendable {
    /// フィルタ + ソート済みの一覧 (アーティスト名つき)。
    func songs(filter: SongSearchFilter, sortOrder: SongSortOrder, ascending: Bool?) async throws -> [SongWithArtists]
    /// 習熟度の分母にする曲 (曲名かな順)。どの曲を数えるか (リミックス・別バージョン・
    /// other ブランド・ライブ履歴しか無い曲を除く) はコア (`mastery_song_filter`)。
    func masterySongs() async throws -> [Song]
    /// 単一楽曲。
    func song(id: String) async throws -> Song?
    /// id 集合に該当する楽曲。
    func songs(ids: [String]) async throws -> [Song]
    /// 指定アイドル集合のいずれかが歌唱に関わる曲 id 集合 (担当絞り込み用)。
    func songIdsWithAnyArtist(idolIds: Set<String>) async throws -> Set<String>
    /// 一覧行アイコン用の出演アイドル一括解決 (song_id → idols)。
    func songPerformerIdolsMap(songIds: [String]) async throws -> [String: [Idol]]
    /// song_id → 回収数。
    func songCollectedCounts() async throws -> [String: Int]
    /// song_id → 全公演での披露回数。
    ///
    /// 「披露回数順 / 回収率順」で並べたときに、その順の**根拠**を行にも出すために使う。
    /// 並べ替え自体は `songs(filter:sortOrder:ascending:)` の中で完結しているが、
    /// 数値を捨てているので順番だけ見せられて理由が見えない状態だった。
    func songPerformanceCounts() async throws -> [String: Int]
    /// ライブ名/曲名検索。
    func searchSongs(query: String, limit: Int) async throws -> [Song]

    // MARK: - 楽曲詳細

    /// 披露履歴 (どの公演で披露されたか)。
    func songPerformanceHistory(songId: String) async throws -> [PerformanceHistoryRow]
    /// 曲詳細の日付の行 (初出・CD 発売日・配信開始日)。どれをどの順で出すかはコア
    /// (`song_dates`) が決める。初出にはライブでの初披露も含む (セトリから出す)。
    func songDateRows(songId: String) async throws -> [SongDateRow]
    /// 曲詳細の「サブスク」の行の下に並べるリンク (未解禁で買える曲の「iTunes Store で買う」)。
    /// 出すかどうかはコア (`song_streams`) が決める。
    func songStreamLinks(songId: String) async throws -> [SongStreamLink]
    /// 歌唱アーティスト (role 指定: "original" / "performer" 等)。
    func songArtists(songId: String, role: String?) async throws -> [Idol]
    /// 原唱者がその曲を歌うときの色 (idol id → `#RRGGBB`)。ユニットごとに色が変わる曲
    /// (PJ: REFRAC7IONS) はそのユニットでの色、他はイメージカラー。決め方はコア。
    func songSingerColors(songId: String) async throws -> [String: String]
    /// 関連曲 (同シリーズ/同ユニット等)。
    func relatedSongs(to song: Song, limit: Int) async throws -> [Song]
    /// 一覧に出す資格のある曲だけを id で引く (派生曲・その他ブランドを落とす)。
    /// 歌詞検索のようにサーバから id だけ返る経路で、一覧と同じ見え方に揃えるために使う。
    func listableSongs(ids: [String]) async throws -> [Song]
    /// 同じ曲の別バージョン (ソロ Ver. / Remix 等) を、自分を除いて返す。
    /// 一覧は派生曲を隠すので、ここが唯一の到達手段になる。
    func variantSongs(of song: Song) async throws -> [Song]
    /// この曲を回収した公演 (イベント名つき)。
    func collectedShows(for songId: String) async throws -> [ShowWithEventName]
    /// フィルタ条件 (ブランド/シリーズ/曲ID集合等) で絞った楽曲。
    func songs(criterion: SongFilterCriterion) async throws -> [SongWithArtists]
    /// 作詞/作曲/編曲者名で引いた楽曲 (担当ロールつき)。
    func songsByCreator(_ name: String) async throws -> [SongWithRoles]
    /// ピッカー用の全楽曲 (軽量表現)。
    func allSongsForPicker() async throws -> [PickedSong]

    // MARK: - カタログ (アルバム/シリーズ)

    /// アルバム一覧 (CDシリーズ単位の集計)。
    func albums(brandIds: Set<String>, query: String?) async throws -> [AlbumSummary]
    /// シリーズ一覧。
    func series(brandIds: Set<String>, query: String?) async throws -> [SeriesSummary]
    /// CDシリーズ名の一覧 (フィルタ用)。
    func cdSeriesList() async throws -> [String]
    /// シリーズグループ名の一覧 (フィルタ用)。
    func seriesGroups(brandIds: Set<String>) async throws -> [String]
    /// ブランドの曲 id 一覧。
    func songIds(brandId: String, includeCovers: Bool, excludeRemixes: Bool) async throws -> [String]
    /// 指定公演のキャストが原曲を歌う曲 id 集合。
    func originalSongIds(forShowCastOf showId: String) async throws -> Set<String>
    /// ブランド公式曲の id 集合。
    func brandedSongIds() async throws -> Set<String>

    // MARK: - KAMISABI (音楽カードゲーム)

    /// 所持コンプ。**分母の規則はコア一本** (KAMISABI はブランドごとの別商品なので、
    /// `brandId` が nil のときの合算は「商品の分母」ではないことに注意 — 呼び出し側の
    /// `KamisabiCompletion` の使い方はコアのドキュメントコメントに従うこと)。
    /// `ownedSongIds` は `user_marks` がスナップショットに無いための持ち込み引数。
    func kamisabiCompletion(brandId: String?, ownedSongIds: [String]) async throws -> KamisabiCompletion

    // MARK: - コミュニティ構造化 (参考動画。CloudKit 同期のローカルミラー)

    /// この曲の参考動画。
    func songVideos(songId: String) async throws -> [SongVideo]
}
