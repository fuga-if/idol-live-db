import GRDB
import SwiftUI
import XCTest
@testable import ImasLiveDB

/// 回収のシェア画像と、「配信参加も回収に含める」を記録の行に写す所。
@MainActor
final class CollectionShareTests: XCTestCase {
    private func list(_ count: Int) -> UncollectedShareList {
        let songs = (0..<count).map { i in
            UncollectedSong(song: Song(id: "s\(i)", title: "長めの曲の名前 \(i)", brandId: "ml", songType: "original"),
                            playCount: 30 - min(29, i / 10), frequency: .sometimes, frequencyLabel: "ときどき",
                            ownPlayCount: 1, variants: [])
        }
        return UncollectedShareList(
            name: "ミリオン", colors: ["#ffc30b"],
            list: UncollectedSongList(
                progress: CollectionProgress(collected: 1, total: count + 1, performedCollected: 1, performedTotal: count + 1),
                performed: songs, unperformed: []))
    }

    func testListSplitsIntoPagesAndRendersAtFullSize() throws {
        XCTAssertEqual(list(20).layout.pages.count, 1)
        let long = list(1500)
        XCTAssertEqual(long.layout.pages.count, 3)
        XCTAssertLessThan(Int(long.layout.shown), 1500)
        for i in long.layout.pages.indices {
            let image = try XCTUnwrap(ShareCardRenderer.render(UncollectedListCard(list: long, pageIndex: i, note: "2026年12月30日")))
            XCTAssertEqual(image.size.width * image.scale, 1080)
            XCTAssertEqual(image.size.height * image.scale, 1350)
        }
    }

    func testEmptyListHasNoPage() {
        XCTAssertTrue(list(0).layout.pages.isEmpty)
    }

    func testRateCardRenders() throws {
        let line = CollectionShareStats.Line(id: "ml", name: "ミリオン", color: "#ffc30b", collected: 1, total: 4)
        let stats = CollectionShareStats(
            overall: CollectionProgress(collected: 1, total: 4, performedCollected: 1, performedTotal: 3),
            brands: [line], picks: [line], includesStream: false)
        XCTAssertNotNil(ShareCardRenderer.render(CollectionRateCard(stats: stats, note: "")))
    }

    func testIncludeStreamSettingIsKeptAsOneMark() throws {
        let db = try AppDatabase(dbQueue: makeMigratedDatabase())
        XCTAssertNil(try db.collectionIncludeStreamMarkValue())
        XCTAssertTrue(try db.saveCollectionIncludeStreamMark(true))
        XCTAssertFalse(try db.saveCollectionIncludeStreamMark(true))
        XCTAssertFalse(try db.saveCollectionIncludeStreamMark(false, onlyIfAbsent: true))
        XCTAssertEqual(try db.collectionIncludeStreamMarkValue(), true)
        XCTAssertTrue(try db.saveCollectionIncludeStreamMark(false))
        XCTAssertEqual(try db.collectionIncludeStreamMarkValue(), false)
    }
}
