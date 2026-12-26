import CryptoKit
import Foundation
import GRDB
import XCTest
@testable import ImasLiveDB

/// バックアップの書き出し → 取り込み (`BackupExportImportService`) を、端末 DB の行の単位で通すテスト。
///
/// 組み立て規則・checksum・重複判定は共有コア (`domain/backup_summary.rs`) のテストが固定している。
/// ここで見るのは OS 側の受け渡し: 端末の行 → コアのレコード → JSON → コアの計画 → 端末の行。
/// この写し替えで列を 1 つ取り違える (showId と eventId を入れ替える、updatedAt を落とす等) と、
/// 機種変のたびに端末唯一データが静かに壊れ、戻す手段が無い。名刺は ProducerCardStoreTests、
/// 担当ブランドは BrandRoleStoreTests が受け持つ。
@MainActor
final class BackupRoundTripTests: XCTestCase {

    private func makeDatabase() throws -> AppDatabase {
        try AppDatabase(dbQueue: makeMigratedDatabase())
    }

    // MARK: - 比べやすい形

    private func markKeys(_ db: AppDatabase) throws -> [String] {
        try db.allUserMarks()
            .map { "\($0.entityType)|\($0.entityId)|\($0.kind)|\($0.boolValue)|\($0.textValue ?? "<nil>")|\($0.updatedAt)" }
            .sorted()
    }

    private func tagKeys(_ db: AppDatabase) throws -> [String] {
        try db.allPersonalTags().map { "\($0.entityType)|\($0.entityId)|\($0.tagName)|\($0.createdAt)" }.sorted()
    }

    private func playlistKeys(_ db: AppDatabase) throws -> [String] {
        try db.allPlaylistsForBackup()
            .map { "\($0.playlist.id)|\($0.playlist.name)|\($0.playlist.createdAt)|\($0.playlist.updatedAt)|\($0.songIds.joined(separator: ","))" }
            .sorted()
    }

    // MARK: - 元の端末

    /// 列ごとに違う値を入れ、写し替えで取り違えたら分かるようにした端末。
    private func makeSourceDevice() throws -> AppDatabase {
        let db = try makeDatabase()
        try db.restoreUserMarksIfAbsent([
            UserMark(entityType: "show", entityId: "sh1", kind: UserMarkKind.attended.rawValue,
                     boolValue: true, textValue: "live,stream", updatedAt: "2026-09-01T10:00:00Z"),
            UserMark(entityType: "song", entityId: "s1", kind: UserMarkKind.favorite.rawValue,
                     boolValue: true, textValue: nil, updatedAt: "2026-09-02T10:00:00Z"),
            // メモは中身を文字で持つ (フラグは立てない)。改行と記号もそのまま戻ること。
            UserMark(entityType: "event", entityId: "ev1", kind: UserMarkKind.note.rawValue,
                     boolValue: false, textValue: "物販で \"並んだ\"\n2 行目", updatedAt: "2026-09-03T10:00:00Z"),
        ])
        try db.restorePersonalTagsIfAbsent([
            PersonalTag(entityType: "song", entityId: "s1", tagName: "聞いた", createdAt: "2026-08-01T00:00:00Z"),
            PersonalTag(entityType: "idol", entityId: "i1", tagName: "推し", createdAt: "2026-08-02T00:00:00Z"),
        ])
        try db.saveExpense(Expense(id: "e1", date: "2026-09-01", category: "ticket", amount: 9_800,
                                   showId: "sh1", eventId: "ev1", note: "1 日目", ticketKind: "live",
                                   updatedAt: "2026-09-01T12:00:00Z"))
        try db.saveExpense(Expense(id: "e2", date: "2026-09-02", category: "goods", amount: 3_000,
                                   showId: nil, eventId: nil, note: nil, ticketKind: nil,
                                   updatedAt: "2026-09-02T12:00:00Z"))
        try db.restorePlaylistsIfAbsent([
            (playlist: Playlist(id: "p1", name: "予習", createdAt: "2026-07-01T00:00:00Z", updatedAt: "2026-07-05T00:00:00Z"),
             songIds: ["s3", "s1", "s2"]),
            (playlist: Playlist(id: "p2", name: "空のリスト", createdAt: "2026-07-02T00:00:00Z", updatedAt: "2026-07-02T00:00:00Z"),
             songIds: []),
        ])
        return db
    }

    // MARK: - 往復

    /// 空の端末に取り込むと、マーク・マイタグ・収支・プレイリストが列の値まで元どおりに戻る。
    func testRoundTripIntoEmptyDeviceRestoresEveryColumn() throws {
        let source = try makeSourceDevice()
        let json = try BackupExportImportService.buildEnvelopeJSON(database: source)

        let target = try makeDatabase()
        let result = try BackupExportImportService.importEnvelopeJSON(json, database: target, restoreDeviceId: false)

        XCTAssertEqual(result.addedMarks, 3)
        XCTAssertEqual(result.addedPersonalTags, 2)
        XCTAssertEqual(result.addedExpenses, 2)
        XCTAssertEqual(result.addedPlaylists, 2)
        XCTAssertEqual(result.skippedMarks, 0)
        XCTAssertFalse(result.deviceIdRestored)

        XCTAssertEqual(try markKeys(target), try markKeys(source))
        XCTAssertEqual(try tagKeys(target), try tagKeys(source))
        XCTAssertEqual(Set(try target.allExpenses()), Set(try source.allExpenses()),
                       "収支の列 (公演・イベント・券の形態・メモ・金額) が入れ替わった・落ちた")
        XCTAssertEqual(try playlistKeys(target), try playlistKeys(source))
    }

    /// 同じファイルを 2 回取り込んでも何も増えない (収支が倍にならない)。
    func testImportingTheSameBackupTwiceAddsNothing() throws {
        let source = try makeSourceDevice()
        let json = try BackupExportImportService.buildEnvelopeJSON(database: source)
        let target = try makeDatabase()
        _ = try BackupExportImportService.importEnvelopeJSON(json, database: target, restoreDeviceId: false)

        let again = try BackupExportImportService.importEnvelopeJSON(json, database: target, restoreDeviceId: false)

        XCTAssertEqual(again.addedMarks, 0)
        XCTAssertEqual(again.addedPersonalTags, 0)
        XCTAssertEqual(again.addedExpenses, 0)
        XCTAssertEqual(again.addedPlaylists, 0)
        XCTAssertEqual(try target.allExpenses().map(\.amount).reduce(0, +), 12_800)
        XCTAssertEqual(try markKeys(target), try markKeys(source))
    }

    /// 取り込み先に既にある行は、バックアップの値で上書きしない (無い行だけ足す)。
    func testImportIntoDeviceWithDataKeepsLocalRows() throws {
        let source = try makeSourceDevice()
        let json = try BackupExportImportService.buildEnvelopeJSON(database: source)

        let target = try makeDatabase()
        // 同じ公演の参加を、新しい端末で先に「現地だけ」と付け直していた。
        try target.restoreUserMarksIfAbsent([
            UserMark(entityType: "show", entityId: "sh1", kind: UserMarkKind.attended.rawValue,
                     boolValue: true, textValue: "live", updatedAt: "2026-10-01T00:00:00Z"),
        ])
        try target.saveExpense(Expense(id: "e1", date: "2026-09-01", category: "ticket", amount: 500,
                                       showId: nil, eventId: nil, note: "手で直した", ticketKind: nil,
                                       updatedAt: "2026-10-01T00:00:00Z"))
        try target.restorePlaylistsIfAbsent([
            (playlist: Playlist(id: "p1", name: "新しい端末で作り直した", createdAt: "2026-10-01T00:00:00Z",
                                updatedAt: "2026-10-01T00:00:00Z"),
             songIds: ["s9"]),
        ])

        let result = try BackupExportImportService.importEnvelopeJSON(json, database: target, restoreDeviceId: false)

        XCTAssertEqual(result.addedMarks, 2)
        XCTAssertEqual(result.addedExpenses, 1)
        XCTAssertEqual(result.addedPlaylists, 1)

        let attended = try XCTUnwrap(target.fetchUserMark(entity: .show, id: "sh1", kind: .attended))
        XCTAssertEqual(attended.textValue, "live", "手元の参加の種別をバックアップで上書きした")
        XCTAssertEqual(attended.updatedAt, "2026-10-01T00:00:00Z")

        let e1 = try XCTUnwrap(target.allExpenses().first { $0.id == "e1" })
        XCTAssertEqual(e1.amount, 500, "手元の収支をバックアップで上書きした")
        XCTAssertEqual(e1.note, "手で直した")
        XCTAssertNotNil(try target.allExpenses().first { $0.id == "e2" })

        let p1 = try XCTUnwrap(target.allPlaylistsForBackup().first { $0.playlist.id == "p1" })
        XCTAssertEqual(p1.playlist.name, "新しい端末で作り直した")
        XCTAssertEqual(p1.songIds, ["s9"], "手元のプレイリストにバックアップの曲を混ぜた")
    }

    /// 取り込みは手元の行を消さない (バックアップに無い行も残る)。
    func testImportNeverDeletesLocalRowsMissingFromTheBackup() throws {
        let emptySource = try makeDatabase()
        let json = try BackupExportImportService.buildEnvelopeJSON(database: emptySource)

        let target = try makeSourceDevice()
        let before = try (markKeys(target), tagKeys(target), playlistKeys(target), Set(target.allExpenses()))

        let result = try BackupExportImportService.importEnvelopeJSON(json, database: target, restoreDeviceId: false)

        XCTAssertEqual(result.addedMarks, 0)
        XCTAssertEqual(result.addedExpenses, 0)
        XCTAssertEqual(try markKeys(target), before.0)
        XCTAssertEqual(try tagKeys(target), before.1)
        XCTAssertEqual(try playlistKeys(target), before.2)
        XCTAssertEqual(Set(try target.allExpenses()), before.3)
    }

    // MARK: - 壊れたファイル

    private func envelopeObject(_ json: String) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    }

    private func envelopeString(_ object: [String: Any]) throws -> String {
        String(decoding: try JSONSerialization.data(withJSONObject: object), as: UTF8.self)
    }

    private func assertNothingWritten(_ db: AppDatabase, file: StaticString = #filePath, line: UInt = #line) throws {
        XCTAssertEqual(try db.allUserMarks().count, 0, file: file, line: line)
        XCTAssertEqual(try db.allPersonalTags().count, 0, file: file, line: line)
        XCTAssertEqual(try db.allExpenses().count, 0, file: file, line: line)
        XCTAssertEqual(try db.allPlaylistsForBackup().count, 0, file: file, line: line)
    }

    /// payload を書き換えたファイルは「データが破損しています」で止まり、1 行も入れない。
    func testTamperedPayloadIsRejectedBeforeAnyWrite() throws {
        let json = try BackupExportImportService.buildEnvelopeJSON(database: try makeSourceDevice())
        var envelope = try envelopeObject(json)
        let payload = try XCTUnwrap(envelope["payload"] as? String)
        XCTAssertTrue(payload.contains("9800"))
        envelope["payload"] = payload.replacingOccurrences(of: "9800", with: "98000")

        let target = try makeDatabase()
        XCTAssertThrowsError(
            try BackupExportImportService.importEnvelopeJSON(try envelopeString(envelope), database: target,
                                                            restoreDeviceId: false)
        ) { error in
            guard case .checksumMismatch = error as? BackupError else {
                return XCTFail("checksumMismatch ではなく \(error)")
            }
            XCTAssertEqual(error.localizedDescription, "データが破損しています")
        }
        try assertNothingWritten(target)
    }

    /// JSON でない・envelope の形でないものは「ファイルの形式が正しくありません」で止まる。
    func testUnreadableFilesAreRejectedAsMalformed() throws {
        let target = try makeDatabase()
        for json in ["", "not json", "[]", "{}", #"{"payload":"{}"}"#, #"{"checksum":"sha256:00","payload":""}"#] {
            XCTAssertThrowsError(
                try BackupExportImportService.importEnvelopeJSON(json, database: target, restoreDeviceId: false),
                "取り込めてしまった: \(json)"
            ) { error in
                guard case .malformedFile = error as? BackupError else {
                    return XCTFail("malformedFile ではなく \(error) (\(json))")
                }
                XCTAssertEqual(error.localizedDescription, "ファイルの形式が正しくありません")
            }
        }
        try assertNothingWritten(target)
    }

    /// 新しい版のアプリで書いたファイル (schemaVersion が今より大きい) は版を示して止まる。
    func testFutureSchemaVersionIsRejectedWithItsNumber() throws {
        let json = try BackupExportImportService.buildEnvelopeJSON(database: try makeSourceDevice())
        var envelope = try envelopeObject(json)
        var payload = try XCTUnwrap(
            JSONSerialization.jsonObject(with: Data(try XCTUnwrap(envelope["payload"] as? String).utf8)) as? [String: Any]
        )
        let future = BackupExportImportService.currentSchemaVersion + 1
        payload["schemaVersion"] = future
        let payloadText = String(decoding: try JSONSerialization.data(withJSONObject: payload), as: UTF8.self)
        let digest = SHA256.hash(data: Data(payloadText.utf8)).map { String(format: "%02x", $0) }.joined()
        envelope["payload"] = payloadText
        envelope["checksum"] = "sha256:\(digest)"

        let target = try makeDatabase()
        XCTAssertThrowsError(
            try BackupExportImportService.importEnvelopeJSON(try envelopeString(envelope), database: target,
                                                            restoreDeviceId: false)
        ) { error in
            guard case .unsupportedSchemaVersion(let found) = error as? BackupError else {
                return XCTFail("unsupportedSchemaVersion ではなく \(error)")
            }
            XCTAssertEqual(found, future)
            XCTAssertTrue(error.localizedDescription.contains("\(future)"))
        }
        try assertNothingWritten(target)
    }

    /// checksum を付け直せば (= 正しく作られたファイルなら)、手で整形し直した JSON でも取り込める。
    /// 上の 2 つのテストの「付け直し」が正しいことの裏付けでもある。
    func testResignedPayloadIsAccepted() throws {
        let json = try BackupExportImportService.buildEnvelopeJSON(database: try makeSourceDevice())
        var envelope = try envelopeObject(json)
        let payloadObject = try XCTUnwrap(
            JSONSerialization.jsonObject(with: Data(try XCTUnwrap(envelope["payload"] as? String).utf8)) as? [String: Any]
        )
        let payloadText = String(decoding: try JSONSerialization.data(withJSONObject: payloadObject), as: UTF8.self)
        let digest = SHA256.hash(data: Data(payloadText.utf8)).map { String(format: "%02x", $0) }.joined()
        envelope["payload"] = payloadText
        envelope["checksum"] = "sha256:\(digest)"

        let target = try makeDatabase()
        let result = try BackupExportImportService.importEnvelopeJSON(try envelopeString(envelope), database: target,
                                                                     restoreDeviceId: false)
        XCTAssertEqual(result.addedExpenses, 2)
        XCTAssertEqual(result.addedPlaylists, 2)
    }
}
