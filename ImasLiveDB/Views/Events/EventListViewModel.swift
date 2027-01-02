import Foundation
import os

/// EventListView のデータ取得・絞り込み担当。
///
/// 役割分担:
/// - **VM (ここ)**: ポート越しのイベント/ブランド取得と、純粋 UseCase (`filterEvents`) による絞り込み、
///   絞り込んだライブをコア (`liveLists`) に渡して 3 つのタブに分けた結果の保持。
/// - **コア**: レグへの分け方・本日開催/今後の予定/開催済みの境目・行の状態の 1 行・本日開催の中身。
/// - **View 側**: `@AppStorage` の設定値・選択状態と、端末の印 (`UserMarkService` の `@Observable` 観測を
///   壊さないため) を `EventListQuery` にまとめて渡す。
@MainActor
@Observable
final class EventListViewModel {
    private(set) var eventsWithDate: [EventWithDate] = []
    private(set) var brands: [Brand] = []
    /// 初回ロード中 (スケルトン表示用)。初回完了で false。
    private(set) var isLoading = true

    /// 絞り込んだライブを 3 つのタブに分けたもの。
    private(set) var lists = LiveLists(liveDay: "", hasToday: false, today: [], nextPlanned: nil, upcoming: [], past: [])
    /// 絞り込みによらず、今日の公演があるか (本日開催のタブを出すか)。
    var hasToday: Bool { lists.hasToday }
    /// 本日開催に出ている公演の実体 (記録・遷移に使う)。
    private(set) var showsById: [String: Show] = [:]
    /// いま受付中の受付のうち、絞り込み (ブランド・種別・検索など) に残ったライブのもの。締切の近い順。
    /// 配信チケットのように開催後も受け付けるものがあるので時系列のタブでは切らない。
    private(set) var openSales: [OpenTicketSale] = []
    private var allOpenSales: [OpenTicketSale] = []
    /// いま見られる配信のアーカイブのうち、絞り込みに残ったライブのもの。終わりの近い順。
    /// アーカイブは開催後のものなので、受付と同じく時系列のタブでは切らない。
    private(set) var openArchives: [OpenArchive] = []
    private var allOpenArchives: [OpenArchive] = []
    /// 組み直しの通し番号。途中で別の組み直しが始まったら、古い方の答えは捨てる。
    @ObservationIgnored private var rebuildGeneration = 0
    @ObservationIgnored private var eventsById: [String: Event] = [:]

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

    func event(id: String) -> Event? { eventsById[id] }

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
            eventsById = Dictionary(eventsWithDate.map { ($0.event.id, $0.event) }, uniquingKeysWith: { a, _ in a })
            brands = try await brandReading.eventBrands()
            await loadSales()
            await rebuild(query: query)
        } catch {
            Logger.database.error("load_failed events: \(error.localizedDescription)")
        }
    }

    /// 受付とアーカイブ。段階は「今」で変わるので、時刻が進んだときにも読み直す。
    private func loadSales() async {
        do {
            allOpenSales = try await eventReading.openTicketSales(nowEpochSeconds: LiveClock.nowEpochSeconds)
            allOpenArchives = try await eventReading.openArchives(nowEpochSeconds: LiveClock.nowEpochSeconds)
        } catch {
            Logger.database.error("load_failed open_sales: \(error.localizedDescription)")
        }
    }

    /// 時刻が進んだ・日時を差し替えたとき。
    func refreshClock(query: EventListQuery) async {
        guard !isLoading else { return }
        await loadSales()
        await rebuild(query: query)
    }

    func rebuild(query: EventListQuery) async {
        // 読み込む前 (絞り込みの初回の通知) は組むものが無い。
        guard !eventsWithDate.isEmpty else { return }
        rebuildGeneration += 1
        let generation = rebuildGeneration
        var filter = query.filter
        // 参加記録は show 単位でしか保存されない (UserMarkService.setAttendance は entity: .show)。
        // event 単位の参加フィルタは、参加済み show の event_id を逆引きして構築する。
        if filter.attendanceFilter != "all" {
            filter.attendedEventIds = await resolveAttendedEventIds(includesWatched: filter.attendanceFilter == "attended")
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
        do {
            let result = try await eventReading.liveLists(
                LiveListQuery(
                    eventIds: filtered.map(\.event.id),
                    candidateEventIds: eventsWithDate.map(\.event.id),
                    marks: query.marks,
                    revealedShowIds: query.revealedShowIds,
                    simulatesClock: LiveClock.isSimulated
                ),
                nowEpochSeconds: LiveClock.nowEpochSeconds)
            for id in result.today.flatMap(\.showIds) where showsById[id] == nil {
                showsById[id] = try await showReading.show(id: id)
            }
            guard !Task.isCancelled, generation == rebuildGeneration else { return }
            openSales = allOpenSales.filter { filteredIds.contains($0.sale.eventId) }
            openArchives = allOpenArchives.filter { filteredIds.contains($0.eventId) }
            lists = result
        } catch {
            Logger.database.error("load_failed live_lists: \(error.localizedDescription)")
        }
    }

    /// 参加済み (show 単位) マークから、該当する event_id の集合を解決する。
    ///
    /// 「見た公演」は視聴済みの公演も見せる (行の ✓ と同じ見方)。「未参加」では参加だけを見る。
    private func resolveAttendedEventIds(includesWatched: Bool) async -> Set<String> {
        var showIds = Set(UserMarkService.shared.allMarked(kind: .attended, entity: .show))
        if includesWatched { showIds.formUnion(UserMarkService.shared.allMarked(kind: .watched, entity: .show)) }
        guard !showIds.isEmpty else { return [] }
        return (try? await showReading.eventIds(forShows: Array(showIds))) ?? []
    }
}

/// EventListView の現在の絞り込みと端末の印をまとめた問い合わせ条件。
struct EventListQuery {
    /// マーク集合まで解決済みの絞り込み条件。
    var filter: EventFilterContext
    /// 参加・視聴済み・申込の記録。
    var marks = LiveMarks(attended: [], watched: [], applications: [])
    /// 本日開催で「曲名を見る」を押した公演。
    var revealedShowIds: [String] = []
}
