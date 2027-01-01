import Foundation

/// アイドル(キャスト)マスタの読み取りポート (driven port)。
///
/// Presentation はこのポートに依存し、永続化の具象 (`AppDatabase` / GRDB) を知らない。
/// 実装は `Adapters/Persistence/CoreIdolRepository` (共有コアのスナップショット)。
///
/// ⚠️ Domain 規約: このファイルは `SwiftUI` / `GRDB` / `CloudKit` を import しない。
protocol IdolReading: Sendable {
    /// ブランド絞り込み (nil で全件) のアイドル一覧。
    func idols(brandId: String?) async throws -> [Idol]
    /// 複数ブランドのアイドル一覧 (空で全件)。両方のブランドに居る人は 1 回だけ (コア `idol_list_in_brands`)。
    func idols(brandIds: Set<String>) async throws -> [Idol]
    /// 単一アイドル。
    func idol(id: String) async throws -> Idol?
    /// id 集合に該当するアイドル。
    func idols(ids: [String]) async throws -> [Idol]
    /// タグが似ているアイドルの候補 (サーバの並び) から、手元に居て外部ゲストでない人を
    /// 表示する数だけ選ぶ。選び方はコア (`pick_similar_idols`)。並びはサーバの並びのまま。
    func similarIdols(from candidates: [SimilarIdolCandidate]) async throws -> [Idol]
    /// フィルタ条件で絞ったアイドル。
    func idols(criterion: IdolFilterCriterion) async throws -> [Idol]
    /// idol_id → キャスト(声優)名。
    func idolCastNames() async throws -> [String: String]
    /// 声優名でアイドルを引く。
    func idolsByVoiceActor(name: String) async throws -> [Idol]
    /// 名前 / かな / ローマ字での部分一致検索。
    func searchIdols(query: String, limit: Int) async throws -> [Idol]

    // MARK: - アイドル詳細

    /// アイドルが歌唱に関わる曲 (role 指定で絞り込み: "original" 等)。
    func idolSongs(idolId: String, role: String?) async throws -> [Song]
    /// アイドルの原曲を「ソロ曲/ユニット曲/全体曲/その他」に節分けしたもの。0 件の節は含まない。
    /// 節分け・見出し・順序は共有コアが決める (`idol_original_song_sections`)。
    func idolOriginalSongSections(idolId: String) async throws -> [IdolSongSection]
    /// アイドルがライブで披露した曲 (披露履歴つき)。
    func idolPerformedSongs(idolId: String) async throws -> [IdolPerformedSong]
    /// 所属ユニット。
    func idolUnits(idolId: String) async throws -> [Unit]
    /// 出演公演一覧。
    func idolShows(idolId: String) async throws -> [CastShowRow]

    /// アイドルの「ライブ」タブの並び。次の出演・そのあとの出演・出演したライブを、
    /// 会場ごとの日程 (レグ) にまとめて返す。分け方・まとめ方・状態の文はコアが決める。
    func idolLiveBoard(idolId: String, marks: LiveMarks, nowEpochSeconds: Int64) async throws -> IdolLiveBoard

    /// いつものユニットの id (1 つに決まる人だけ)。
    func idolHomeUnitId(idolId: String) async throws -> String?
    /// ピッカー用の全アイドル。
    func allIdolsForPicker() async throws -> [Idol]
    /// あるアイドルが特定曲を披露した公演履歴。
    func idolSongHistory(idolId: String, songId: String) async throws -> [CastShowRow]
    /// プロフィールの見た目・話し方・呼び方 (区画の先頭の数行と人数)。組み立てはコア (`idol_profile_extras`)。
    func profileExtras(idolId: String) async throws -> IdolProfileExtras
    /// 呼び方の全員。見出しのまとめ・検索の照合・向きの絞り込みはコア (`idol_call_groups`)。
    func callGroups(idolId: String, query: String, direction: CallDirection) async throws -> [IdolCallGroup]
}
