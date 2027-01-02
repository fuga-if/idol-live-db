import Foundation

/// ブランドマスタの読み取りポート (driven port)。
///
/// Presentation はこのポートに依存し、永続化の具象 (`AppDatabase` / GRDB) を知らない。
/// 実装は `Adapters/Persistence/CoreBrandRepository` (共有コアのスナップショット)。
///
/// ⚠️ Domain 規約: このファイルは `SwiftUI` / `GRDB` / `CloudKit` を import しない。
protocol BrandReading: Sendable {
    /// アイドル・クイズ・担当などで使うブランド (表示順)。アイドルの居ない「アイマス他」は入らない。
    func brands() async throws -> [Brand]
    /// ライブとユニットの画面で使うブランド。`brands()` に「アイマス他」を足したもの。
    func eventBrands() async throws -> [Brand]
    /// 曲の画面で使うブランド。`eventBrands()` に、シリーズ全体の合同曲 (VOY@GER など) の「合同」を足したもの。
    func songBrands() async throws -> [Brand]
}
