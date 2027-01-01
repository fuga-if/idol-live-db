import Foundation
import GRDB

/// `CalendarReading` ポートの共有コア (imas-core インメモリスナップショット) アダプタ。
///
/// スナップショットがまだなら、ロードを待ってから答える (`CoreSnapshotManager.withStore`)。
///
/// core が担うのは「表示範囲の絞り込み + 誕生日/記念日の年展開 + 並び替え」まで。
/// 返るのは公演やチケットの素の値と、曲/アイドル/スタッフ/記念日の **id** だけなので、
/// 実体化はここで行う (プラットフォーム側の規約)。
/// - 曲とアイドルはスナップショットから引く。
/// - スタッフと記念日はスナップショットが持たない (core にレコード取得 API が無い) ため
///   GRDB から引く。どちらも数十件の小さなマスタなので全件読みで足りる。
struct CoreCalendarRepository: CalendarReading {
    let snapshot: CoreSnapshotManager
    /// スタッフと記念日の引き先 (スナップショットに載らない小さなマスタ)。
    let database: AppDatabase

    func calendarEntries(in interval: DateInterval) async throws -> [CalendarEntry] {
        try await snapshot.withStore { store in
            let records = try store.calendarEntries(
                startDay: Self.dayFormatter.string(from: interval.start),
                endDay: Self.dayFormatter.string(from: interval.end)
            )
            guard !records.isEmpty else { return [] }

            let songs = try songsById(store: store, records: records)
            let idols = try idolsById(store: store, records: records)
            let staff = try await staffById(records: records)
            let anniversaries = try await anniversariesById(records: records)

            // core が返す並び (ソート日付, カテゴリ順位) が表示順なので、そのまま保って実体化する。
            // 実体が引けなかった行は落とす (id だけ残ったマスタ不整合の行を出さない)。
            return records.compactMap { record in
                entry(from: record, songs: songs, idols: idols, staff: staff, anniversaries: anniversaries)
            }
        }
    }

    func agenda(_ query: CalendarAgendaQuery, nowEpochSeconds: Int64) async throws -> CalendarAgendaDigest {
        try await snapshot.withStore { store in
            let days = try store.calendarAgenda(query: query, nowEpochSeconds: nowEpochSeconds)
            var songIds: [String] = [], idolIds: [String] = [], eventIds: Set<String> = [], showIds: [String] = []
            var needsStaff = false, needsAnniversaries = false
            for row in days.flatMap(\.rows) {
                switch row {
                case let .show(eventId, _, _, _, shows, _, _):
                    eventIds.insert(eventId)
                    showIds += shows.map(\.showId)
                case .ticket: break
                case let .release(ids): songIds += ids
                case .anniversary: needsAnniversaries = true
                case let .birthdays(ids, staffIds):
                    idolIds += ids
                    needsStaff = needsStaff || !staffIds.isEmpty
                }
            }
            var digest = CalendarAgendaDigest(days: days)
            digest.songs = Self.byId(try CoreRecordMapping.songs(store: store, orderedIds: songIds), \.id)
            digest.idols = Self.byId(try CoreRecordMapping.idols(store: store, orderedIds: idolIds), \.id)
            digest.events = Self.byId(
                try eventIds.compactMap { try store.eventRecord(id: $0).map(CoreRecordMapping.event(from:)) }, \.id)
            digest.shows = Self.byId(
                try showIds.compactMap { try store.showRecord(id: $0).map(CoreRecordMapping.show(from:)) }, \.id)
            if needsStaff { digest.staff = try await allStaff() }
            if needsAnniversaries { digest.anniversaries = try await allAnniversaries() }
            return digest
        }
    }

    func dayMarks(_ query: CalendarAgendaQuery, nowEpochSeconds: Int64) async throws -> [CalendarDayMark] {
        try await snapshot.withStore { store in
            try store.calendarDayMarks(query: query, nowEpochSeconds: nowEpochSeconds)
        }
    }

    private static func byId<Item>(_ items: [Item], _ id: KeyPath<Item, String>) -> [String: Item] {
        Dictionary(items.map { ($0[keyPath: id], $0) }, uniquingKeysWith: { first, _ in first })
    }

    func onThisDay(_ date: Date) async throws -> OnThisDayDigest {
        try await snapshot.withStore { store in
            let day = try store.onThisDay(day: Self.dayFormatter.string(from: date))
            let songIds = day.releases.flatMap(\.songIds)
            let idolIds = day.birthdays.map(\.idolId)
            let songs = songIds.isEmpty ? [] : try CoreRecordMapping.songs(store: store, orderedIds: songIds)
            let idols = idolIds.isEmpty ? [] : try CoreRecordMapping.idols(store: store, orderedIds: idolIds)
            return OnThisDayDigest(
                day: day,
                songs: Dictionary(songs.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first }),
                idols: Dictionary(idols.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            )
        }
    }

    // MARK: - 1 レコードの実体化

    private func entry(
        from record: CalendarEntryRecord,
        songs: [String: Song],
        idols: [String: Idol],
        staff: [String: Staff],
        anniversaries: [String: Anniversary]
    ) -> CalendarEntry? {
        switch record {
        case let .show(showId, eventId, name, date, venue, venueCity, startTime, sortOrder, performerType,
                       eventName, brandId, brandColor, eventKind):
            return .show(CalendarShowRow(
                // SQL 時代と同じく、カレンダー行の Show は表示に要る列だけを持つ
                // (venue_id / hall / 配信フラグは引いていない)。
                show: Show(
                    id: showId,
                    eventId: eventId,
                    name: name,
                    date: date,
                    venue: venue,
                    venueCity: venueCity,
                    startTime: startTime,
                    sortOrder: Int(sortOrder),
                    performerType: performerType
                ),
                eventName: eventName,
                brandId: brandId,
                brandColor: brandColor,
                eventKind: eventKind
            ))

        case let .release(date, songIds):
            let resolved = songIds.compactMap { songs[$0] }
            // 曲が 1 曲も引けない日は行ごと出さない (空のリリース行は意味がない)。
            return resolved.isEmpty ? nil : .release(date: date, songs: resolved)

        case let .birthday(idolId, occursOn):
            // 表示範囲の中の実際の日 (非閏年の 2/29 は 2/28) はコアが決めている。並びも core のまま。
            return idols[idolId].map { .birthday($0, occursOn: occursOn) }

        case let .staffBirthday(staffId, occursOn):
            return staff[staffId].map { .staffBirthday($0, occursOn: occursOn) }

        case let .anniversary(anniversaryId, occursOn):
            return anniversaries[anniversaryId].map { .anniversary($0, occursOn: occursOn) }

        case let .ticket(eventId, eventName, brandColor, date, kind, url, saleId, saleName, saleKind, label):
            return .ticket(TicketCalendarRow(
                eventId: eventId,
                eventName: eventName,
                brandColor: brandColor,
                date: date,
                kind: Self.ticketKind(from: kind),
                url: url,
                saleId: saleId,
                saleName: saleName,
                saleKind: ticketSaleKindRaw(kind: saleKind),
                label: label
            ))

        case let .archiveEnd(eventId, eventName, brandColor, date, _, showLabels, label):
            // 配信のアーカイブを見られる最後の日。カレンダーには単日点として出し、
            // 受付の期間そのものと同じく「チケット日程」の一種として実体化する
            // (受付期間の帯はもう無いので、showIds は持たない)。
            return .ticket(TicketCalendarRow(
                eventId: eventId,
                eventName: eventName,
                brandColor: brandColor,
                date: date,
                kind: .archiveEnd,
                url: nil,
                saleId: "archive_\(eventId)_\(date)",
                saleName: showLabels.joined(separator: "・"),
                saleKind: "",
                label: label
            ))
        }
    }

    private static func ticketKind(from kind: CalendarTicketKind) -> TicketDateKind {
        switch kind {
        case .deadline: return .deadline
        case .lottery: return .lottery
        }
    }

    // MARK: - id → 実体の一括解決

    private func songsById(store: SnapshotStore, records: [CalendarEntryRecord]) throws -> [String: Song] {
        var ids: [String] = []
        for record in records {
            if case let .release(_, songIds) = record { ids.append(contentsOf: songIds) }
        }
        guard !ids.isEmpty else { return [:] }
        let songs = try CoreRecordMapping.songs(store: store, orderedIds: ids)
        return Dictionary(songs.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    private func idolsById(store: SnapshotStore, records: [CalendarEntryRecord]) throws -> [String: Idol] {
        var ids: [String] = []
        for record in records {
            if case let .birthday(idolId, _) = record { ids.append(idolId) }
        }
        guard !ids.isEmpty else { return [:] }
        let idols = try CoreRecordMapping.idols(store: store, orderedIds: ids)
        return Dictionary(idols.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// スタッフはスナップショット対象外なので GRDB から引く。数十件なので全件読みで足りる。
    /// 表示範囲にスタッフ誕生日が 1 件も無い月が大半なので、その場合は DB を触らない。
    private func staffById(records: [CalendarEntryRecord]) async throws -> [String: Staff] {
        guard records.contains(where: { if case .staffBirthday = $0 { return true } else { return false } }) else { return [:] }
        return try await allStaff()
    }

    private func allStaff() async throws -> [String: Staff] {
        Self.byId(try await database.dbQueue.read { db in try Staff.fetchAll(db) }.withDisplayNames(), \.id)
    }

    /// 記念日も同様にスナップショット対象外。該当が無ければ DB を触らない。
    private func anniversariesById(records: [CalendarEntryRecord]) async throws -> [String: Anniversary] {
        guard records.contains(where: { if case .anniversary = $0 { return true } else { return false } }) else { return [:] }
        return try await allAnniversaries()
    }

    private func allAnniversaries() async throws -> [String: Anniversary] {
        Self.byId(try await database.dbQueue.read { db in try Anniversary.fetchAll(db) }.withDisplayNames(), \.id)
    }

    /// core に渡す表示範囲の日付文字列。JST 固定なのは海外渡航中に日付がずれないため
    /// (`AppDatabase` の同名フォーマッタと同じ規則。原本が private なのでここに複製している。
    /// 変更時は両方を揃えること)。
    private static let dayFormatter: DateFormatter = {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        return fmt
    }()
}
