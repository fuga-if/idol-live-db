import Foundation

/// イベント (ライブ/公演) のマスタ読み取りポート (driven port)。
///
/// Presentation はこのポートに依存し、永続化の具象 (`AppDatabase` / GRDB) を知らない。
/// マスタ読みなので read 専用。実装は `Adapters/Persistence/CoreEventRepository` (共有コアのスナップショット)。
///
/// ⚠️ Domain 規約: このファイルは `SwiftUI` / `GRDB` / `CloudKit` を import しない。
protocol EventReading: Sendable {
    /// ブランド絞り込み (nil で全件) のイベント一覧。
    func events(brandId: String?) async throws -> [Event]
    /// 単一イベント。
    func event(id: String) async throws -> Event?
    /// 最初の公演日付つきイベント一覧 (一覧表示・グルーピング用)。
    func eventsWithFirstDate(brandId: String?, includeEmpty: Bool, liveOnly: Bool, kinds: [EventKind]?) async throws -> [EventWithDate]
    /// ライブ名 / 会場での検索。
    func searchEventsByNameOrVenue(query: String, limit: Int) async throws -> [Event]

    // MARK: - イベント詳細

    /// 公演数・曲数・キャスト数などの集計。
    func eventStats(eventId: String) async throws -> EventStats
    /// 参加状況 (現地/配信などの集計)。
    func eventAttendance(eventId: String) async throws -> EventAttendance?
    /// イベント詳細のヒーロー (開催期間・会場・今後か・参加の札)。組み方はコア (`event_hero`)。
    /// 参加マークは OS が持つので、公演単位の参加 id とイベント単位のマークの有無を渡す。
    func eventHero(eventId: String, attendedShowIds: [String], eventMarked: Bool, today: String) async throws -> EventHeroRecord?
    /// フィルタ条件で絞った、日付つきイベント。
    func eventsWithDate(criterion: EventFilterCriterion, includeEmpty: Bool) async throws -> [EventWithDate]
    /// イベント名の一覧 (フィルタ補完用)。
    func eventNames() async throws -> [String]
    /// 参加マーク済みイベント (日付つき)。
    func attendedEventsWithDate() async throws -> [EventWithDate]
    /// 視聴済みの公演があるイベント (日付つき)。参加とは別の記録。
    func watchedEventsWithDate() async throws -> [EventWithDate]
    /// 円盤を持っている印のイベント (日付つき)。
    func discOwnedEventsWithDate() async throws -> [EventWithDate]
    /// 参加イベントを現地/配信/LVの3集合に分類 (混在は複数に含む)。
    func attendedEventTypeSets() async throws -> (live: Set<String>, stream: Set<String>, liveViewing: Set<String>)
    /// 指定 id 群のイベント (日付つき・お気に入り一覧用)。
    func eventsByIds(_ ids: [String]) async throws -> [EventWithDate]
    /// イベントの映像円盤 (Blu-ray / DVD) 一覧。
    func eventReleases(eventId: String) async throws -> [EventRelease]
    /// チケット受付の一覧 (段階・並び・表示文字列は共有コアが決め切って返す)。
    func ticketSales(eventId: String) async throws -> [TicketSale]
    /// 全ライブ横断の「いま受付中」の受付 (締切の近い順・残り日数の文字列は共有コア)。
    func openTicketSales(nowEpochSeconds: Int64) async throws -> [OpenTicketSale]
    /// 全ライブ横断の「いま見られるアーカイブ」(終わりの近い順・残り日数の文字列は共有コア)。
    func openArchives(nowEpochSeconds: Int64) async throws -> [OpenArchive]
    /// ライブの一覧を 本日開催・今後の予定・開催済み に分けたもの (レグの分け方・境目・状態の文は共有コア)。
    func liveLists(_ query: LiveListQuery, nowEpochSeconds: Int64) async throws -> LiveLists
    /// チケットの画面 (受付中・これから受付・結果待ち・見られるアーカイブ) の一式。
    /// 受付の期間はカレンダーに帯で引かず、ここにまとめる。
    func ticketBoard() async throws -> TicketBoard
    /// 「今いちばん近い」注目受付 1 件 (選び方は共有コア)。
    func ticketSaleSpotlight(eventId: String) async throws -> TicketSale?
}
