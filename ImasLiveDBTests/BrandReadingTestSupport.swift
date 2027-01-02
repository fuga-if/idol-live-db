@testable import ImasLiveDB

/// 各テストの偽の `BrandReading` は `brands()` だけ書けばよいようにする。
/// 既定の実装はテスト側だけに置く (本体に置くと、実装の書き忘れで「合同」が黙って消える)。
extension BrandReading {
    func eventBrands() async throws -> [Brand] { try await brands() }
    func songBrands() async throws -> [Brand] { try await brands() }
}
