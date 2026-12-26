import Foundation

/// 称号ガチャの手元のマスタの読み取りポート (driven port)。
///
/// 当たる候補の数・結果の札の 2 行目は imas-core の `domain/gacha.rs` が決める。
/// 実装は `Adapters/Persistence/CoreGachaRepository`。
///
/// ⚠️ Domain 規約: このファイルは `SwiftUI` / `GRDB` / `CloudKit` を import しない。
protocol GachaReading: Sendable {
    /// 当たる候補の数。`brand` nil は「すべて」。
    func poolCount(brand: String?) async throws -> GachaPoolCount
    /// 結果の札の 2 行目 (「ミリオン・出演 115公演」)。
    func itemDetail(kind: String, id: String) async throws -> String?
}
