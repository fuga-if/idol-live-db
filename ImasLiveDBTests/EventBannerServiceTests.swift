import GRDB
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

    /// アイコンの一括インポートは、自分で入れた画像を残し、前に取り込んだ画像だけ新しくする。
    @MainActor
    func testIdolImportKeepsOwnImages() async throws {
        let queue = try makeMigratedDatabase()
        try await queue.write { db in
            try db.execute(sql: "INSERT INTO brands (id, name, short_name, sort_order) VALUES ('b', '試験', '試験', 1)")
            for (id, name) in [("test_own", "試験甲"), ("test_imported", "試験乙"), ("test_none", "試験丙")] {
                try db.execute(sql: "INSERT INTO idols (id, brand_id, name, sort_order) VALUES (?, 'b', ?, 0)", arguments: [id, name])
            }
        }
        let database = try AppDatabase(dbQueue: queue)
        let service = CustomImageService.shared
        let image = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4)).image { context in
            UIColor.gray.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 4, height: 4))
        }
        for id in ["test_own", "test_imported", "test_none"] { await service.deleteAllImages(for: id) }
        let own = try await service.addImage(image, for: "test_own")
        try await service.saveImage(image, for: "test_imported")
        let previous = service.imageURLs(for: "test_imported")
        XCTAssertTrue(service.hasOwnImage(for: "test_own"))
        XCTAssertFalse(service.hasOwnImage(for: "test_imported"))

        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let picture = folder.appendingPathComponent("icon.png")
        try XCTUnwrap(image.pngData()).write(to: picture)
        let list = folder.appendingPathComponent("list.json")
        let mapping = ["試験甲": picture.absoluteString, "試験乙": picture.absoluteString, "試験丙": picture.absoluteString]
        try JSONEncoder().encode(mapping).write(to: list)

        let importer = BulkImageImporter()
        await importer.importFromURL(list.absoluteString, database: database)

        XCTAssertEqual(importer.importedCount, 2)
        XCTAssertEqual(importer.keptCount, 1)
        XCTAssertEqual(importer.failures, [])
        XCTAssertEqual(service.imageURLs(for: "test_own").map(\.lastPathComponent), [own.lastPathComponent])
        XCTAssertEqual(service.imageURLs(for: "test_imported").count, 1)
        XCTAssertNotEqual(service.imageURLs(for: "test_imported"), previous)
        XCTAssertFalse(service.hasOwnImage(for: "test_none"))
        XCTAssertTrue(service.hasCustomImage(for: "test_none"))

        for id in ["test_own", "test_imported", "test_none"] { await service.deleteAllImages(for: id) }
        try? FileManager.default.removeItem(at: folder)
    }
}
