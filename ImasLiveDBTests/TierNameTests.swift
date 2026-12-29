import SwiftUI
import XCTest
@testable import ImasLiveDB

/// ティアー表の札で、長い氏名が最後まで見えること。
@MainActor
final class TierNameTests: XCTestCase {
    /// 札の氏名の幅と文字の大きさ (`ImasTierChip`)。
    private let width: CGFloat = 60
    private let font = UIFont.systemFont(ofSize: 11)

    private func shrink(_ lines: [String]) -> CGFloat {
        let longest = lines.map { ($0 as NSString).size(withAttributes: [.font: font]).width }.max() ?? 0
        return min(1, width / longest)
    }

    private func lines(_ name: String, _ given: String? = nil, nickname: String? = nil) -> [String] {
        idolNameLines(name: name, givenName: given, nickname: nickname)
    }

    func testKoreanNamesFitWithoutShrinking() {
        for (name, given) in [("아마미 하루카", "하루카"), ("키사라기 치하야", "치하야"), ("미야모토 프레데리카", "프레데리카"),
                              ("시노노메 소이치로", "소이치로"), ("사쿠라코지 키나코", "키나코"), ("이브 산타클로스", "이브")] {
            let result = lines(name, given)
            XCTAssertEqual(result, name.split(separator: " ").map(String.init))
            XCTAssertEqual(shrink(result), 1, name)
        }
        XCTAssertGreaterThan(shrink(lines("아슬란=벨제뷔트 2세")), 0.75)
    }

    func testJapaneseNamesFit() {
        XCTAssertEqual(lines("天海春香", "春香"), ["天海春香"])
        XCTAssertEqual(shrink(lines("いろはにほ")), 1)
        XCTAssertEqual(lines("エミリースチュアート", "エミリー"), ["エミリー", "スチュアート"])
        for result in [lines("エミリースチュアート", "エミリー"), lines("イヴ・サンタクロース", "イヴ"), lines("アナスタシア"),
                       lines("アスラン=ベルゼビュートⅡ世"), lines("ウィーン・マルガレーテ", nickname: "メグ")] {
            XCTAssertGreaterThan(shrink(result), 0.7, result.joined())
        }
    }

    /// 端末の文字サイズを標準の範囲でいちばん大きくしても、いちばん長い氏名が札の縮める下限 (0.4) までに入る。
    func testLongestNamesFitAtTheLargestStandardTextSize() {
        let large = UIFontMetrics(forTextStyle: .caption2).scaledFont(
            for: font, compatibleWith: UITraitCollection(preferredContentSizeCategory: .extraExtraExtraLarge))
        for line in ["아슬란=벨제뷔트", "アスラン=ベル", "ゼビュートⅡ世", "サンタクロース"] {
            let needed = (line as NSString).size(withAttributes: [.font: large]).width
            XCTAssertGreaterThan(width / needed, 0.4, line)
        }
    }

    /// 1 行と 2 行で札の幅は同じ。高さは 1 行分だけ増える。曲名は今までどおり 1 行。
    func testChipLayout() {
        func size(_ title: String, _ lines: [String]?) -> CGSize {
            let chip = ImasTierChip(title: title, titleLines: lines, isSelected: false) { Color.clear.frame(width: $0, height: $0) }
            return UIHostingController(rootView: chip).sizeThatFits(in: CGSize(width: 400, height: 400))
        }
        let song = size("長い曲名を入れても札の高さは変わらない", nil)
        let one = size("天海春香", ["天海春香"])
        let two = size("아마미 하루카", ["아마미", "하루카"])
        let shrunk = size("아슬란=벨제뷔트 2세", ["아슬란=벨제뷔트", "2세"])
        XCTAssertEqual(Set([song.width, one.width, two.width, shrunk.width]), [66])
        XCTAssertEqual(song.height, one.height, accuracy: 0.5)
        XCTAssertEqual(two.height - one.height, 13, accuracy: 2.5)
        XCTAssertLessThanOrEqual(shrunk.height, two.height + 0.5)
    }
}
