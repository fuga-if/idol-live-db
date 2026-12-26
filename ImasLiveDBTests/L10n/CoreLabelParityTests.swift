import XCTest
@testable import ImasLiveDB

/// コア (imas-core) が日本語で持つ文言のうち、訳すためにカタログへ写したものが、コアと同じままか。
/// コアの文言を直したら、カタログ (i18n/catalog) の ja と訳も直す。
final class CoreLabelParityTests: XCTestCase {
    private func ja(_ resource: LocalizedStringResource) -> String {
        var r = resource
        r.locale = Locale(identifier: "ja")
        return String(localized: r)
    }

    func testDestinationLabelsMatchCore() {
        let items = tabBarChoices(lyricsAvailable: true, chatConnected: true)
        XCTAssertFalse(items.isEmpty)
        for item in items {
            XCTAssertEqual(ja(item.destination.labelResource), item.label)
        }
    }

    func testArticleEmptyTitlesMatchCore() {
        for type in ["song", "idol", "unit", "event", "song_tag", "idol_tag", "unit_tag", "term"] {
            XCTAssertEqual(ja(L10n.Articles.emptyTitle(targetType: type)), articleEmptyTitle(targetType: type), type)
        }
    }
}
