import Foundation

/// ユニットマスタの読み取りポート (driven port)。
///
/// Presentation はこのポートに依存し、永続化の具象 (`AppDatabase` / GRDB) を知らない。
/// 実装は `Adapters/Persistence/CoreUnitRepository` (共有コアのスナップショット)。
///
/// ⚠️ Domain 規約: このファイルは `SwiftUI` / `GRDB` / `CloudKit` を import しない。
protocol UnitReading: Sendable {
    /// ユニット逆引き用インデックス (メンバー構成からの判定に使う)。
    func unitIndex() async throws -> UnitIndex
    /// 単一ユニット。
    func unit(id: String) async throws -> Unit?
    /// 所属メンバー。
    func unitMembers(unitId: String) async throws -> [Idol]
    /// ユニット曲。
    func unitSongs(unitId: String) async throws -> [Song]
    /// 指定ユニット集合のうち、曲を持つユニット id 集合。
    func unitIdsWithSongs(unitIds: [String]) async throws -> Set<String>
    /// 全ユニット (ピッカー用)。曲の無いユニットも含む — 選ぶ場面で曲の有無では絞らない
    /// (2026-11-30 オーナー判断。曲の無いユニットが投票やP名刺で選べなかった)。
    func allUnits() async throws -> [Unit]
    /// ユニットの呼称表。メンバーどうしの呼び方が無いユニットは nil (コア `unit_call_matrix`)。
    func callMatrix(unitId: String) async throws -> UnitCallMatrix?
}
