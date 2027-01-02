import UIKit
import XCTest
@testable import ImasLiveDB

/// ライブのバナーの取り込み (`EventBannerService`) のうち、通信の要らない部分のテスト。
final class EventBannerServiceTests: XCTestCase {

    /// 値が文字列 (画像の URL だけ) でも、`{banner, page}` でも読める。
    func testParseAcceptsStringAndObjectValues() throws {
        let json = """
        {
          "ev_a": "https://example.com/a.jpeg",
          "ev_b": {"banner": "https://example.com/b.jpeg", "page": "https://example.com/live/b/"},
          "ev_c": {"banner": "https://example.com/c.jpeg"}
        }
        """
        let items = try XCTUnwrap(EventBannerService.parse(Data(json.utf8)))
        XCTAssertEqual(items["ev_a"], .init(banner: "https://example.com/a.jpeg", page: nil))
        XCTAssertEqual(items["ev_b"], .init(banner: "https://example.com/b.jpeg", page: "https://example.com/live/b/"))
        XCTAssertEqual(items["ev_c"], .init(banner: "https://example.com/c.jpeg", page: nil))
    }

    /// 空の URL・形の違う値の件は飛ばし、残りは読む (1 件の書き間違いで全部を捨てない)。
    func testParseSkipsBrokenEntries() throws {
        let json = #"{"ev_a": "", "ev_b": 3, "ev_c": {"page": "https://x"}, "ev_d": "https://example.com/d.png"}"#
        let items = try XCTUnwrap(EventBannerService.parse(Data(json.utf8)))
        XCTAssertEqual(Array(items.keys), ["ev_d"])
    }

    /// JSON のオブジェクトでなければ読めない (nil)。
    func testParseRejectsNonObject() {
        XCTAssertNil(EventBannerService.parse(Data("[1, 2]".utf8)))
        XCTAssertNil(EventBannerService.parse(Data("not json".utf8)))
    }

    /// URL の欄には、利用者が決めた URL があればそれを、無ければはじめから入れておく URL を出す。
    func testInputURLKeepsSavedSource() {
        XCTAssertEqual(EventBannerService.inputURL(saved: ""), EventBannerService.defaultSourceURL)
        XCTAssertEqual(EventBannerService.inputURL(saved: "https://example.com/mine.json"), "https://example.com/mine.json")
    }

    /// はじめから入れておく URL は、そのまま押して読める形 (https で、gist の版を固定しない)。
    func testDefaultSourceURLsAreLoadable() throws {
        for raw in [EventBannerService.defaultSourceURL, BulkImageImporter.defaultIdolSourceURL] {
            let url = try XCTUnwrap(URL.safeHTTP(string: raw))
            XCTAssertEqual(url.scheme, "https")
            XCTAssertEqual(url.pathComponents.dropLast().last, "raw")
        }
    }

    /// ファイル名は id のハッシュで、日本語や記号を含む id でもそのまま使える。形式で拡張子が決まる。
    func testFileNameIsStableHashWithExtension() {
        let png = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A])
        let jpeg = Data([0xFF, 0xD8, 0xFF])
        let id = "ev_学園アイドルマスター_the_3rd_period/becoming"
        let a = EventBannerService.fileName(for: id, data: png)
        XCTAssertEqual(a, EventBannerService.fileName(for: id, data: png))
        XCTAssertTrue(a.hasSuffix(".png"))
        XCTAssertTrue(EventBannerService.fileName(for: id, data: jpeg).hasSuffix(".jpg"))
        XCTAssertFalse(a.contains("/"))
        XCTAssertEqual(a.count, 32 + 4)
    }

    /// 「カスタム画像を全削除」は、アイドル・ユニット・ブランドのどの画像も残さない。
    @MainActor
    func testClearAllImagesRemovesUnitImages() async throws {
        let service = CustomImageService.shared
        let image = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4)).image { context in
            UIColor.gray.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 4, height: 4))
        }
        try await service.saveImage(image, for: "test_idol_clear")
        try await service.saveImage(image, for: "test_unit_clear", kind: .unit)
        try await service.saveBrandImage(image, for: "test_brand_clear")

        await BulkImageImporter().clearAllImages()

        XCTAssertFalse(service.hasCustomImage(for: "test_idol_clear"))
        XCTAssertFalse(service.hasCustomImage(for: "test_unit_clear", kind: .unit))
        XCTAssertTrue(service.imageURLs(for: "test_unit_clear", kind: .unit).isEmpty)
        XCTAssertFalse(service.hasBrandImage(for: "test_brand_clear"))
    }
}
