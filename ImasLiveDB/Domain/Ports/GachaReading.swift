import Foundation

/// 称号ガチャの手元のマスタの読み取りポート (driven port)。
///
/// 中身・コンプリートまでの残り・結果の札の 2 行目は imas-core の `domain/gacha.rs`・`gacha_collection.rs` が決める。
/// 実装は `Adapters/Persistence/CoreGachaRepository`。
///
/// ⚠️ Domain 規約: このファイルは `SwiftUI` / `GRDB` / `CloudKit` を import しない。
protocol GachaReading: Sendable {
    /// 横に並ぶ券 (ALL → 楽曲 → 各ブランド)。`seed` は絵を選ぶ種 (日付)。
    func tickets(titles: [GachaTitleInput], seed: UInt32) async throws -> [GachaTicket]
    /// 出る称号 (1 種類ぶん)。`brand` nil は ALL。`within` は楽曲の券の中で絞り込むブランド。
    func contents(brand: String?, kind: GachaItemKind, within: String?, filter: GachaOwnedFilter, titles: [GachaTitleInput]) async throws -> [GachaEntry]
    /// 「好きなSSRを選ぶ」の候補。`brand` は引いたガチャ。
    func pickSheet(brand: String?, titles: [GachaTitleInput]) async throws -> GachaPickSheet
    /// 集めた称号 (種類・ブランド・並べ方・検索)。
    func titleShelf(titles: [GachaTitleInput], query: GachaTitleQuery) async throws -> GachaTitleShelf
    /// 当たる候補の数。`brand` nil は ALL。
    func poolCount(brand: String?) async throws -> GachaPoolCount
    /// 結果の札の 2 行目 (「ミリオン・出演 115公演」)。
    func itemDetail(kind: String, id: String) async throws -> String?
}
