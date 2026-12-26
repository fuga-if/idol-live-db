import Foundation
import os

/// EventListView のデータ取得・絞り込み/グルーピング担当。
///
/// 役割分担:
/// - **VM (ここ)**: ポート越しのイベント/ブランド取得 (`eventReading`/`brandReading`) と、
///   純粋 UseCase (`filterEvents` + `groupEventsByYear`) による絞り込み・年グルーピング結果の保持。
/// - **View 側**: `@AppStorage` の設定値・選択状態 (ブランド/除外kind/参加/必須マーク/時系列タブ) を保持し、
///   `EventListQuery` (= 解決済み `EventFilterContext` + 今後/開催済み + 端末today) にまとめて渡す。
///
/// マーク集合の解決は View 文脈 (`UserMarkService` の `@Observable` 観測を壊さないため)。
@MainActor
@Observable
final class EventListViewModel {
    private(set) var eventsWithDate: [EventWithDate] = []
    private(set) var brands: [Brand] = []
    /// 初回ロード中 (スケルトン表示用)。初回完了で false。
    private(set) var isLoading = true

    // 絞り込み + 年グルーピング済みの派生結果
    private(set) var filteredCount: Int = 0
    private(set) var groupedByYear: [YearGroup] = []
    /// いま受付中の受付のうち、絞り込み (ブランド・種別・検索など。今後/開催済みは問わない) に
    /// 残ったライブのもの。締切の近い順。配信チケットのように開催後も受け付けるものがあるので
    /// 時系列のタブでは切らない。
    private(set) var openSales: [OpenTicketSale] = []
    private var allOpenSales: [OpenTicketSale] = []
    /// いま見られる配信のアーカイブのうち、絞り込みに残ったライブのもの。終わりの近い順。
    /// アーカイブは開催後のものなので、受付と同じく時系列のタブでは切らない。
    private(set) var openArchives: [OpenArchive] = []
    private var allOpenArchives: [OpenArchive] = []

    private let eventReading: any EventReading
    private let brandReading: any BrandReading
    private let showReading: any ShowReading

    nonisolated init(
        eventReading: any EventReading = AppContainer.shared.eventReading,
        brandReading: any BrandReading = AppContainer.shared.brandReading,
        showReading: any ShowReading = AppContainer.shared.showReading
    ) {
        self.eventReading = eventReading
        self.brandReading = brandReading
        self.showReading = showReading
    }

    func loadData(includeEmpty: Bool, query: EventListQuery) async {
        defer { isLoading = false }
        do {
            // 全 kind (語彙の 6 種。最後が「その他」) を取ってきて、表示時に excludedKinds で絞る。
            // 知らない種別はコアが「その他」に寄せて返す (Q-08l)。
            eventsWithDate = try await eventReading.eventsWithFirstDate(
                brandId: nil,
                includeEmpty: includeEmpty,
                liveOnly: false,
                kinds: Vocab.table.eventKinds.compactMap { EventKind(rawValue: $0.value) }
            )
            brands = try await brandReading.brands()
            allOpenSales = try await eventReading.openTicketSales()
            allOpenArchives = try await eventReading.openArchives()
            await rebuild(query: query)
        } catch {
            Logger.database.error("load_failed events: \(error.localizedDescription)")
        }
    }

    func rebuild(query: EventListQuery) async {
        var filter = query.filter
        // 参加記録は show 単位でしか保存されない (UserMarkService.setAttendance は entity: .show)。
        // event 単位の参加フィルタは、参加済み show の event_id を逆引きして構築する。
        if filter.attendanceFilter != "all" {
            filter.attendedEventIds = await resolveAttendedEventIds()
        }
        // 会場は show 単位なので、event 単位の絞り込みに使うため id 集合へ逆引きする。
        if !filter.venue.isEmpty {
            filter.venueEventIds = (try? await showReading.eventIdsAtVenue(filter.venue)) ?? []
        }
        // 検索欄の語は、名前に加えて読み・会場・ブランドの略称・年でも当てる (空白区切りは全部)。
        // 当たり方はコア (`event_ids_matching_search`)。
        if !filter.searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            filter.searchEventIds = try? await AppContainer.shared.songSearchReading
                .eventIdsMatchingSearch(text: filter.searchText)
        }
        let filtered = filterEvents(eventsWithDate, filter)
        let filteredIds = Set(filtered.map(\.event.id))
        openSales = allOpenSales.filter { filteredIds.contains($0.sale.eventId) }
        openArchives = allOpenArchives.filter { filteredIds.contains($0.eventId) }
        let groups = groupEventsByYear(filtered, upcoming: query.upcoming, todayKey: query.todayKey)
        filteredCount = groups.reduce(0) { $0 + $1.events.count }
        groupedByYear = groups
    }

    /// 参加済み (show 単位) マークから、該当する event_id の集合を解決する。
    ///
    /// 以前は show ごとに `show(id:)` を並行 fetch していたが、参加記録が多いほど
    /// 往復が増えて絞り込みのたびに詰まる (FFI/DB とも「1 操作 = 1 呼び出し」が規約)。
    /// 一括版 `eventIds(forShows:)` に置き換えて 1 回で解決する。
    private func resolveAttendedEventIds() async -> Set<String> {
        let attendedShowIds = UserMarkService.shared.allMarked(kind: .attended, entity: .show)
        guard !attendedShowIds.isEmpty else { return [] }
        return (try? await showReading.eventIds(forShows: Array(attendedShowIds))) ?? []
    }
}

/// EventListView の現在の絞り込み・時系列状態をまとめた問い合わせ条件。
struct EventListQuery {
    /// マーク集合まで解決済みの絞り込み条件。
    var filter: EventFilterContext
    /// true = 今後の予定 / false = 開催済み。
    var upcoming: Bool
    /// 端末ローカルの今日 (YYYY-MM-DD)。今後/開催済みの境界。
    var todayKey: String
}
