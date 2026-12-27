import Foundation

/// ブランドマスタの読み取りポート (driven port)。
///
/// Presentation はこのポートに依存し、永続化の具象 (`AppDatabase` / GRDB) を知らない。
/// 実装は `Adapters/Persistence/CoreBrandRepository` (共有コアのスナップショット)。
///
/// ⚠️ Domain 規約: このファイルは `SwiftUI` / `GRDB` / `CloudKit` を import しない。
protocol BrandReading: Sendable {
    /// 表示順ソート済みの全ブランド。
    func brands() async throws -> [Brand]
    /// 曲の画面で使うブランド。全ブランドの最後に、シリーズ全体の合同曲 (VOY@GER など) の「合同」を足したもの。
    /// アイドル・ライブ・クイズの並びには `brands()` を使う。
    func songBrands() async throws -> [Brand]
}
