import XCTest
@testable import ImasLiveDB

/// アプリの中で選んだ表示言語。端末の言語によらず、選んだ言語の文言・日付・コアの文言が出る。
/// (選んだ言語はプロセス全体の状態なので、1 つずつ回る XCTest で書き、終わったら戻す)
final class AppLanguageChoiceTests: XCTestCase {
    private func choosing<T>(_ tag: String?, _ body: () throws -> T) rethrows -> T {
        let before = AppLanguageChoice.current
        AppLanguageChoice.set(tag)
        defer { AppLanguageChoice.set(before) }
        return try body()
    }

    func test選んだ言語の文言を引く() {
        XCTAssertEqual(choosing("ko") { String(localized: L10n.Common.actionClose) }, "닫기")
        XCTAssertEqual(choosing("ja") { String(localized: L10n.Common.actionClose) }, "閉じる")
        XCTAssertEqual(choosing("ko") { DisplayLocale.current.languageTag }, "ko")
    }

    func test訳の無い言語は基準言語で出る() {
        XCTAssertEqual(choosing("fr") { String(localized: L10n.Common.actionClose) }, "閉じる")
        XCTAssertEqual(choosing("fr") { DisplayLocale.current.languageTag }, "ja")
    }

    func test日付は選んだ言語で書き地域は端末のまま() {
        let date = Date(timeIntervalSince1970: 1_798_729_200)
        XCTAssertTrue(choosing("ko") { date.displayFormatted(.dateTime.month().day()) }.contains("월"))
        XCTAssertTrue(choosing("ja") { date.displayFormatted(.dateTime.month().day()) }.contains("月"))
        XCTAssertEqual(choosing("ko") { DisplayLocale.current.formattingLocale.region }, Locale.current.region)
    }

    func test言語ごとに覚える値は切り替えると作り直す() {
        let close = PerLanguage { String(localized: L10n.Common.actionClose) }
        XCTAssertEqual(choosing("ja") { close.value }, "閉じる")
        XCTAssertEqual(choosing("ko") { close.value }, "닫기")
        XCTAssertEqual(choosing("ja") { close.value }, "閉じる")
    }

    func test言語の名前はその言語で書く() {
        XCTAssertEqual(choosing("ko") { ["ja", "ko", "en"].map(DisplayLocale.nativeName) }, ["日本語", "한국어", "English"])
        XCTAssertEqual(choosing("ja") { DisplayLocale.displayName(of: "ko") }, "韓国語")
        XCTAssertEqual(choosing("ko") { DisplayLocale.displayName(of: "ja") }, "일본어")
    }
}
