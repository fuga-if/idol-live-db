import Foundation

/// `SongSearchReading` の共有コア (imas-core インメモリスナップショット) アダプタ。
struct CoreSongSearchRepository: SongSearchReading {
    let snapshot: CoreSnapshotManager
    /// 回収数・回収率の並びに使う参加マーク (`user_marks`) の引き先。
    let database: AppDatabase

    func view(text: String, dismissed: [String], sheet: SongSearchQuery, ai: SongSearchAiShape?) async throws -> SongSearchView {
        try await snapshot.withStore { store in
            try store.songSearchView(text: text, dismissed: dismissed, sheet: sheet, ai: ai, today: JSTDay.today())
        }
    }

    func suggest(text: String) async throws -> [SongSearchSuggestion] {
        try await snapshot.withStore { try $0.songSearchSuggest(text: text, today: JSTDay.today()) }
    }

    func aiPrompt(text: String, dismissed: [String]) async throws -> String {
        try await snapshot.withStore { try $0.songSearchAiPrompt(text: text, dismissed: dismissed, today: JSTDay.today()) }
    }

    func countTextOnly(text: String, dismissed: [String], context: SongSearchContext) async throws -> Int {
        try await snapshot.withStore {
            Int(try $0.songSearchCountTextOnly(text: text, dismissed: dismissed, context: context, today: JSTDay.today()))
        }
    }

    func neededTags(query: SongSearchQuery) -> [String] {
        songSearchNeededTags(query: query)
    }

    func search(query: SongSearchQuery, context: SongSearchContext) async throws -> SongSearchListing {
        var context = context
        // 回収系の並びだけ参加マークが要る (user_marks はスナップショットに無い)。
        if query.sort.key == "collected" || query.sort.key == "collected_rate" {
            context.attendedShowIds = try await database.fetchMarkedEntityIdsAsync(entity: .show, kind: .attended)
            context.attendedEventIds = try await database.fetchMarkedEntityIdsAsync(entity: .event, kind: .attended)
        }
        let ctx = context
        return try await snapshot.withStore { store in
            let result = try store.songSearch(query: query, context: ctx)
            let ids = result.rows.map(\.songId)
            let songs = try store.songRecordsByIds(songIds: ids).map { record in
                let song = CoreRecordMapping.song(from: record)
                return SongWithArtists(song: song, artistNames: song.singerLabel ?? "")
            }
            // songRecordsByIds は渡した順を保つとは限らないので、コアの並びに揃える。
            let byId = Dictionary(songs.map { ($0.song.id, $0) }, uniquingKeysWith: { a, _ in a })
            var notes: [String: String] = [:]
            var counts: [String: Int] = [:]
            for row in result.rows {
                if let count = row.count { counts[row.songId] = Int(count) } else if let note = row.note { notes[row.songId] = note }
            }
            return SongSearchListing(
                songs: ids.compactMap { byId[$0] },
                notes: notes,
                counts: counts,
                firstNearId: result.rows.first(where: \.near)?.songId,
                sortKey: result.sortKey,
                sortLabel: result.sortLabel,
                ascending: result.ascending)
        }
    }

    func cdPicker(brandIds: [String], query: String) async throws -> [CdPickerSection] {
        try await snapshot.withStore { try $0.cdPicker(brandIds: brandIds, query: query) }
    }

    func cdPickerGroup(brandIds: [String], kind: CdPickerRowKind, value: String) async throws -> CdPickerGroup {
        try await snapshot.withStore { try $0.cdPickerGroup(brandIds: brandIds, kind: kind, value: value) }
    }

    func livePicker(brandIds: [String], query: String) async throws -> [LivePickerSection] {
        try await snapshot.withStore { try $0.livePicker(brandIds: brandIds, query: query) }
    }

    func eventIdsMatchingSearch(text: String) async throws -> Set<String> {
        try await snapshot.withStore { Set(try $0.eventIdsMatchingSearch(text: text)) }
    }
}
