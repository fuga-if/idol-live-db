import XCTest
@testable import ImasLiveDB

/// 歌唱表の見出しの高さ。いちばん長い出演者名が全部入ること。
@MainActor
final class SingingMatrixHeaderTests: XCTestCase {
    /// 1 字 13pt、名前と色の線の間 6pt、色の線 3pt。
    private func needed(_ name: String) -> CGFloat { CGFloat(name.count) * 13 + 9 }

    func testShortNamesKeepTheOriginalHeight() {
        XCTAssertEqual(ImasQuietSingingMatrix.headerHeight(names: []), 96)
        XCTAssertEqual(ImasQuietSingingMatrix.headerHeight(names: ["天海春香", "ロコ"]), 96)
        XCTAssertEqual(ImasQuietSingingMatrix.headerHeight(names: ["アナスタシア"]), 96)
    }

    func testKoreanNamesFit() {
        let names = ["아마미 하루카", "와카바야시 나오미", "미야모토 프레데리카"]
        let height = ImasQuietSingingMatrix.headerHeight(names: names)
        for name in names { XCTAssertGreaterThanOrEqual(height, needed(name), name) }
    }

    func testLongJapaneseNamesFit() {
        let names = ["天海春香", "エミリースチュアート", "アスラン=ベルゼビュートⅡ世"]
        let height = ImasQuietSingingMatrix.headerHeight(names: names)
        for name in names { XCTAssertGreaterThanOrEqual(height, needed(name), name) }
    }
}
