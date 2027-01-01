import Foundation
import Observation
import os

/// ライブ中のセトリのメモの状態。押すたびに端末に保存し (`LiveMemoStore`)、行・候補をコアに組み直してもらう。
///
/// 規則 (番号・区切りの言葉・候補・探す対象・確認の下書き) はコア (`domain/setlist_live_memo.rs`)。
/// ここはメモの並びを持ち、保存して、答えを受け取るだけ。
@MainActor
@Observable
final class LiveMemoModel {
    let showId: String
    private(set) var entries: [LiveMemoEntry]
    private(set) var rows: [LiveMemoRow] = []
    private(set) var candidates = LiveMemoCandidates(heading: "", songs: [])
    private(set) var searchResults: [LiveMemoSong] = []
    /// 歌った人をまとめて選ぶユニット (出演しているユニットが先)。
    private(set) var units: [LiveMemoUnit] = []
    /// 最後の書き込みが端末に残ったか (「保存済み」を出す)。
    private(set) var isSaved = true
    var saveError: String?
    var query = "" {
        didSet { if query != oldValue { updateSearch() } }
    }

    static var texts: LiveMemoTexts { textsByLanguage.value }
    private static let textsByLanguage = PerLanguage { liveMemoTexts() }
    /// 探した曲を何曲まで出すか (下の面に収まる数)。
    private static let searchLimit = 4

    private var pool: [LiveMemoSong] = []
    private var catalog: TextSearchCatalog?
    private let snapshot: CoreSnapshotManager

    init(showId: String, snapshot: CoreSnapshotManager = AppContainer.shared.coreSnapshot) {
        self.showId = showId
        self.snapshot = snapshot
        self.entries = LiveMemoStore.load(showId: showId)
    }

    var songCount: Int { entries.filter { $0.kind == .song }.count }

    // MARK: - 読み込み

    func load() async {
        do {
            let showId = showId
            pool = try await snapshot.withStore { @Sendable store in try store.liveMemoSongPool(showId: showId) }
            units = try await snapshot.withStore { @Sendable store in try store.liveMemoUnits(showId: showId) }
            catalog = TextSearchCatalog(fieldsPerItem: pool.map { [$0.title, $0.titleKana] })
        } catch {
            Logger.database.error("live_memo_pool_failed: \(error.localizedDescription)")
        }
        await refresh()
    }

    /// 行と候補をコアに組み直してもらう。
    func refresh() async {
        let showId = showId
        let entries = entries
        do {
            let (rows, candidates) = try await snapshot.withStore { @Sendable store in
                (try store.liveMemoRows(showId: showId, entries: entries), try store.liveMemoCandidates(showId: showId, entries: entries))
            }
            // 待っている間に次の操作が来ていたら、古い答えで上書きしない。
            guard entries == self.entries else { return }
            self.rows = rows
            self.candidates = candidates
        } catch {
            Logger.database.error("live_memo_refresh_failed: \(error.localizedDescription)")
        }
    }

    // MARK: - 操作 (どれも保存してから組み直す)

    func add(_ song: LiveMemoSong) {
        AppAnalytics.tap("live_memo.add")
        query = ""
        change { $0.append(LiveMemoEntry(kind: .song, songId: song.songId, note: nil, singerIds: nil)) }
    }

    func addDivider(_ kind: LiveMemoEntryKind) {
        AppAnalytics.tap("live_memo.divider")
        change { $0.append(LiveMemoEntry(kind: kind, songId: nil, note: nil, singerIds: nil)) }
    }

    /// 行の補足と歌った人を書き換える (`singerIds` が nil なら元の歌唱メンバーに戻す)。
    func update(at index: Int, note: String?, singerIds: [String]?) {
        guard entries.indices.contains(index), entries[index].kind == .song else { return }
        AppAnalytics.tap("live_memo.edit_row")
        change {
            $0[index].note = note
            $0[index].singerIds = singerIds
        }
    }

    func undo() {
        guard !entries.isEmpty else { return }
        AppAnalytics.tap("live_memo.undo")
        change { $0.removeLast() }
    }

    func move(from source: IndexSet, to destination: Int) {
        AppAnalytics.tap("live_memo.move")
        change { $0.move(fromOffsets: source, toOffset: destination) }
    }

    func delete(at offsets: IndexSet) {
        change { $0.remove(atOffsets: offsets) }
    }

    /// 反映できたあとに呼ぶ (端末のメモを消す)。
    func discard() {
        LiveMemoStore.delete(showId: showId)
        entries = []
    }

    private func change(_ edit: (inout [LiveMemoEntry]) -> Void) {
        edit(&entries)
        do {
            try LiveMemoStore.save(showId: showId, entries: entries)
            isSaved = true
            saveError = nil
        } catch {
            Logger.database.error("live_memo_save_failed: \(error.localizedDescription)")
            isSaved = false
            saveError = String(localized: L10n.Events.liveMemoSaveFailed)
        }
        Task { await refresh() }
    }

    private func updateSearch() {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty, let catalog else {
            searchResults = []
            return
        }
        // 探した曲はメモ済みでも出す (同じ曲を 2 回歌う公演もある)。
        searchResults = Array(catalog.filter(pool, needle: needle).prefix(Self.searchLimit))
    }
}
