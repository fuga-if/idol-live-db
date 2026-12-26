import GRDB
import XCTest
@testable import ImasLiveDB

/// プレイリスト (`AppDatabase+Playlists.swift`) の端末 DB への書き込みのテスト。
///
/// プレイリストはクラウドにもサーバにも無い端末唯一データ (v37 の移行のコメント)。
/// 曲の並びの書き直し・削除・バックアップからの復元のどれかで行を取り違えると、戻す手段が無い。
final class PlaylistStoreTests: XCTestCase {

    private func makeDatabase() throws -> AppDatabase {
        try AppDatabase(dbQueue: makeMigratedDatabase())
    }

    private func playlist(_ id: String, name: String = "リスト", updatedAt: String = "2026-09-01T00:00:00Z") -> Playlist {
        Playlist(id: id, name: name, createdAt: "2026-09-01T00:00:00Z", updatedAt: updatedAt)
    }

    private func itemCount(_ db: AppDatabase, playlistId: String) throws -> Int {
        try db.dbQueue.read {
            try Int.fetchOne($0, sql: "SELECT COUNT(*) FROM playlist_items WHERE playlist_id = ?",
                             arguments: [playlistId]) ?? 0
        }
    }

    // MARK: - 作成・名前の変更

    func testCreatedPlaylistIsEmptyAndListed() async throws {
        let db = try makeDatabase()
        let created = try db.createPlaylist(name: "通勤用")

        XCTAssertFalse(created.id.isEmpty)
        XCTAssertEqual(created.createdAt, created.updatedAt)
        XCTAssertNil(created.publishedId)

        let summaries = try await db.playlistSummariesAsync()
        XCTAssertEqual(summaries.map(\.playlist.name), ["通勤用"])
        XCTAssertEqual(summaries.first?.songCount, 0)
        XCTAssertNil(summaries.first?.firstSongId)
    }

    func testSameNameMakesSeparatePlaylists() throws {
        let db = try makeDatabase()
        let a = try db.createPlaylist(name: "同じ名前")
        let b = try db.createPlaylist(name: "同じ名前")
        XCTAssertNotEqual(a.id, b.id, "名前で同一視して上書きしない")
        XCTAssertEqual(try db.allPlaylistsForBackup().count, 2)
    }

    func testRenameKeepsSongs() throws {
        let db = try makeDatabase()
        let p = try db.createPlaylist(name: "旧名")
        try db.setPlaylistSongIds(playlistId: p.id, songIds: ["s1", "s2"])

        try db.renamePlaylist(id: p.id, name: "新名")

        let all = try db.allPlaylistsForBackup()
        XCTAssertEqual(all.map(\.playlist.name), ["新名"])
        XCTAssertEqual(all.first?.songIds, ["s1", "s2"])
    }

    // MARK: - 曲の並び

    func testSongIdsKeepTheGivenOrder() async throws {
        let db = try makeDatabase()
        let p = try db.createPlaylist(name: "並び")
        try db.setPlaylistSongIds(playlistId: p.id, songIds: ["s3", "s1", "s2"])

        let ids = try await db.playlistSongIdsAsync(playlistId: p.id)
        XCTAssertEqual(ids, ["s3", "s1", "s2"])

        let summaries = try await db.playlistSummariesAsync()
        let summary = try XCTUnwrap(summaries.first)
        XCTAssertEqual(summary.songCount, 3)
        XCTAssertEqual(summary.firstSongId, "s3", "ジャケは並びの先頭の曲")
    }

    func testRewritingSongIdsReplacesTheWholeList() async throws {
        let db = try makeDatabase()
        let p = try db.createPlaylist(name: "書き直し")
        try db.setPlaylistSongIds(playlistId: p.id, songIds: ["s1", "s2", "s3"])

        // 外す + 並べ替え + 足す を 1 回の書き直しで。
        try db.setPlaylistSongIds(playlistId: p.id, songIds: ["s3", "s4", "s1"])
        let ids = try await db.playlistSongIdsAsync(playlistId: p.id)
        XCTAssertEqual(ids, ["s3", "s4", "s1"])
        XCTAssertEqual(try itemCount(db, playlistId: p.id), 3, "外した曲の行が残っている")

        // 空にもできる。
        try db.setPlaylistSongIds(playlistId: p.id, songIds: [])
        let emptied = try await db.playlistSongIdsAsync(playlistId: p.id)
        XCTAssertEqual(emptied, [])
    }

    /// 同じ曲は 1 回だけ (playlist_items の主キーが playlist_id + song_id)。最初に出た位置に残る。
    func testDuplicateSongIsStoredOnceAtItsFirstPosition() async throws {
        let db = try makeDatabase()
        let p = try db.createPlaylist(name: "重複")
        try db.setPlaylistSongIds(playlistId: p.id, songIds: ["s1", "s2", "s1", "s3"])

        let ids = try await db.playlistSongIdsAsync(playlistId: p.id)
        XCTAssertEqual(ids, ["s1", "s2", "s3"])
    }

    func testRewritingOnePlaylistLeavesOthersAlone() async throws {
        let db = try makeDatabase()
        let a = try db.createPlaylist(name: "A")
        let b = try db.createPlaylist(name: "B")
        try db.setPlaylistSongIds(playlistId: a.id, songIds: ["s1", "s2"])
        try db.setPlaylistSongIds(playlistId: b.id, songIds: ["s1", "s9"])

        try db.setPlaylistSongIds(playlistId: a.id, songIds: [])

        let bSongs = try await db.playlistSongIdsAsync(playlistId: b.id)
        XCTAssertEqual(bSongs, ["s1", "s9"], "同じ曲が入った別のリストまで消えている")
    }

    func testRewritingSongIdsBumpsUpdatedAt() throws {
        let db = try makeDatabase()
        try db.restorePlaylistsIfAbsent([(playlist: playlist("p1", updatedAt: "2000-01-01T00:00:00Z"), songIds: [])])

        try db.setPlaylistSongIds(playlistId: "p1", songIds: ["s1"])

        let updated = try XCTUnwrap(try db.allPlaylistsForBackup().first?.playlist)
        XCTAssertGreaterThan(updated.updatedAt, "2000-01-01T00:00:00Z")
        XCTAssertEqual(updated.createdAt, "2026-09-01T00:00:00Z", "作成日時は書き直さない")
    }

    func testSummariesAreNewestFirst() async throws {
        let db = try makeDatabase()
        try db.restorePlaylistsIfAbsent([
            (playlist: playlist("old", name: "古い", updatedAt: "2026-01-01T00:00:00Z"), songIds: []),
            (playlist: playlist("new", name: "新しい", updatedAt: "2026-06-01T00:00:00Z"), songIds: []),
            (playlist: playlist("mid", name: "中", updatedAt: "2026-03-01T00:00:00Z"), songIds: []),
        ])
        let names = try await db.playlistSummariesAsync().map(\.playlist.name)
        XCTAssertEqual(names, ["新しい", "中", "古い"])
    }

    // MARK: - 公開の紐づけ

    func testPublishedIdCanBeSetAndCleared() throws {
        let db = try makeDatabase()
        let p = try db.createPlaylist(name: "公開")
        try db.setPlaylistSongIds(playlistId: p.id, songIds: ["s1"])

        try db.setPlaylistPublishedId(id: p.id, publishedId: "cp_123")
        XCTAssertEqual(try db.allPlaylistsForBackup().first?.playlist.publishedId, "cp_123")

        try db.setPlaylistPublishedId(id: p.id, publishedId: nil)
        let row = try XCTUnwrap(try db.allPlaylistsForBackup().first)
        XCTAssertNil(row.playlist.publishedId)
        XCTAssertEqual(row.songIds, ["s1"], "公開の付け外しで曲が消えない")
    }

    // MARK: - 削除

    func testDeleteRemovesPlaylistAndItsSongsOnly() async throws {
        let db = try makeDatabase()
        let a = try db.createPlaylist(name: "消す")
        let b = try db.createPlaylist(name: "残す")
        try db.setPlaylistSongIds(playlistId: a.id, songIds: ["s1", "s2"])
        try db.setPlaylistSongIds(playlistId: b.id, songIds: ["s1"])

        try db.deletePlaylist(id: a.id)

        XCTAssertEqual(try db.allPlaylistsForBackup().map(\.playlist.id), [b.id])
        XCTAssertEqual(try itemCount(db, playlistId: a.id), 0, "消したリストの曲の行が残っている")
        let bSongs = try await db.playlistSongIdsAsync(playlistId: b.id)
        XCTAssertEqual(bSongs, ["s1"])
    }

    func testDeletingUnknownPlaylistIsHarmless() throws {
        let db = try makeDatabase()
        let p = try db.createPlaylist(name: "残る")
        try db.deletePlaylist(id: "no-such-id")
        XCTAssertEqual(try db.allPlaylistsForBackup().map(\.playlist.id), [p.id])
    }

    // MARK: - バックアップからの復元 (非破壊)

    func testRestoreAddsOnlyMissingPlaylists() throws {
        let db = try makeDatabase()
        try db.restorePlaylistsIfAbsent([(playlist: playlist("p1", name: "手元"), songIds: ["s1", "s2"])])

        let added = try db.restorePlaylistsIfAbsent([
            (playlist: playlist("p1", name: "バックアップ側"), songIds: ["s9"]),  // 既にある: 触らない
            (playlist: playlist("p2", name: "新しい"), songIds: ["s3", "s1"]),    // 無い: 足す
        ])

        XCTAssertEqual(added, 1)
        let byId = Dictionary(uniqueKeysWithValues: try db.allPlaylistsForBackup().map { ($0.playlist.id, $0) })
        XCTAssertEqual(byId["p1"]?.playlist.name, "手元", "既にあるリストの名前を上書きした")
        XCTAssertEqual(byId["p1"]?.songIds, ["s1", "s2"], "既にあるリストの曲を混ぜた・並べ替えた")
        XCTAssertEqual(byId["p2"]?.playlist.name, "新しい")
        XCTAssertEqual(byId["p2"]?.songIds, ["s3", "s1"], "復元した並びが崩れた")
    }

    func testRestoringTheSameIdTwiceInOneBackupAddsItOnce() throws {
        let db = try makeDatabase()
        let added = try db.restorePlaylistsIfAbsent([
            (playlist: playlist("p1", name: "1 つ目"), songIds: ["s1"]),
            (playlist: playlist("p1", name: "2 つ目"), songIds: ["s2"]),
        ])
        XCTAssertEqual(added, 1)
        let all = try db.allPlaylistsForBackup()
        XCTAssertEqual(all.map(\.playlist.name), ["1 つ目"])
        XCTAssertEqual(all.first?.songIds, ["s1"])
    }

    func testRestoreKeepsTimestampsFromTheBackup() throws {
        let db = try makeDatabase()
        try db.restorePlaylistsIfAbsent([
            (playlist: Playlist(id: "p1", name: "n", createdAt: "2025-01-02T03:04:05Z", updatedAt: "2025-06-07T08:09:10Z"),
             songIds: ["s1", "s1", "s2"]),
        ])
        let restored = try XCTUnwrap(try db.allPlaylistsForBackup().first)
        XCTAssertEqual(restored.playlist.createdAt, "2025-01-02T03:04:05Z")
        XCTAssertEqual(restored.playlist.updatedAt, "2025-06-07T08:09:10Z")
        XCTAssertEqual(restored.songIds, ["s1", "s2"], "バックアップに同じ曲が 2 回あっても 1 回だけ")
    }
}
