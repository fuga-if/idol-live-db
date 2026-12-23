import XCTest
@testable import ImasLiveDB

/// 運営向けの「お題の画像」。どのお題を載せるかはコアのテスト (domain/daily_poll_post.rs) が見るので、
/// ここは読み込み・選択・外すと、画像を描けることを見る。
@MainActor
final class DailyPollImagesTests: XCTestCase {

    /// 2026-12-23 12:00 JST。
    private static let noon = Date(timeIntervalSince1970: 1_797_994_800)

    private func makePoll(_ id: String, title: String = "トンチキソングと言えば", hours: Double,
                          reportedByMe: Bool? = nil) -> Poll {
        Poll(id: id, title: title, description: nil, targetType: .song,
             createdBy: "u-\(id)", createdAt: Self.noon.addingTimeInterval(-20 * 86400),
             endsAt: Self.noon.addingTimeInterval(hours * 3600),
             status: "active", totalVotes: 0, entryCount: 0,
             candidateScope: .all, scopeBrandIds: nil, scopeEntityIds: nil, topEntityId: nil,
             reportedByMe: reportedByMe)
    }

    private func makeModel(_ polls: [Poll]) -> (DailyPollImagesViewModel, FakeCommunityVoting) {
        let fake = FakeCommunityVoting()
        fake.pollsByStatus["active"] = polls
        let noon = Self.noon
        let vm = DailyPollImagesViewModel(voting: fake, render: { $0.map { _ in UIImage() } }, now: { noon })
        return (vm, fake)
    }

    func testReadsEveryOpenPollAndBuildsTheImages() async {
        var polls = [makePoll("today", hours: 5), makePoll("reported", hours: 6, reportedByMe: true)]
        polls += (0..<148).map { makePoll("p\($0)", hours: 24 * 20) }
        let (vm, fake) = makeModel(polls)

        await vm.load()

        XCTAssertEqual(fake.activePageCalls.map(\.offset), [0, 100])
        XCTAssertNil(vm.loadError)
        XCTAssertEqual(vm.post?.takenAtLabel, "12/23 12:00 の時点")
        XCTAssertEqual(vm.sheets.map(\.key), ["today", "others"])
        XCTAssertEqual(vm.sheet("today")?.rows.map(\.id), ["today"])
        XCTAssertEqual(vm.sheet("others")?.rows.count, 12)
        XCTAssertEqual(vm.selectedImages.count, 2)
    }

    func testOnlyTheCheckedImagesAreShared() async {
        let (vm, _) = makeModel([makePoll("today", hours: 5), makePoll("p", hours: 24 * 20)])
        await vm.load()

        vm.toggle("today")
        XCTAssertFalse(vm.isSelected("today"))
        XCTAssertEqual(vm.selectedImages.count, 1)

        vm.toggle("today")
        XCTAssertTrue(vm.isSelected("today"))
        XCTAssertEqual(vm.selectedImages.count, 2)
    }

    func testRemovingAPollBringsInAnotherAndSurvivesReload() async throws {
        let (vm, _) = makeModel((0..<30).map { makePoll("p\($0)", hours: 24 * 20) })
        await vm.load()
        let removed = try XCTUnwrap(vm.sheet("others")?.rows.first?.id)

        await vm.remove(removed)

        let ids = vm.sheet("others")?.rows.map(\.id) ?? []
        XCTAssertEqual(ids.count, 12)
        XCTAssertFalse(ids.contains(removed))
        XCTAssertEqual(vm.selectedImages.count, 1)

        await vm.load()
        XCTAssertEqual(vm.sheet("others")?.rows.map(\.id), ids)
    }

    func testRemovingTheLastPollDropsTheImage() async {
        let (vm, _) = makeModel([makePoll("today", hours: 5)])
        await vm.load()

        await vm.remove("today")

        XCTAssertTrue(vm.sheets.isEmpty)
        XCTAssertTrue(vm.selectedImages.isEmpty)
    }

    func testLoadFailureIsShownAndCanBeRetried() async {
        let (vm, fake) = makeModel([makePoll("today", hours: 5)])
        fake.shouldThrow = true
        await vm.load()
        XCTAssertNotNil(vm.loadError)
        XCTAssertTrue(vm.selectedImages.isEmpty)

        fake.shouldThrow = false
        await vm.load()
        XCTAssertNil(vm.loadError)
        XCTAssertEqual(vm.selectedImages.count, 1)
    }

    // MARK: - 描く

    func testLinesBreakBetweenWords() {
        XCTAssertEqual(DailyPollRowLayout.pieces("に乗る時に聞きたい曲は？"), ["に", "乗る", "時に", "聞きたい", "曲は？"])
        XCTAssertEqual(DailyPollRowLayout.pieces("アイドル"), ["アイドル"])
    }

    /// リポジトリの書体で実際に描く。画像はテストの結果に添える (目で見比べるため)。
    func testDrawsWithTheRepositoryFonts() throws {
        let folder = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "fonts/line-seed-jp")
        let files = DailyPollFontFiles(
            regular: folder.appending(path: DailyPollFontStore.regular.name),
            bold: folder.appending(path: DailyPollFontStore.bold.name),
            extraBold: folder.appending(path: DailyPollFontStore.extraBold.name))
        // 実機からは Mac のファイルが見えない。
        try XCTSkipUnless(FileManager.default.fileExists(atPath: files.regular.path), "シミュレータで動かす")
        for (font, file) in [(DailyPollFontStore.regular, files.regular), (DailyPollFontStore.bold, files.bold),
                             (DailyPollFontStore.extraBold, files.extraBold)] {
            XCTAssertTrue(DailyPollFontStore.matches(try Data(contentsOf: file), sha256: font.sha256), font.name)
        }
        let renderer = try XCTUnwrap(DailyPollImageRenderer(fonts: files))

        let titles = [
            "友でありライバルな2人といえば", "永遠や無限を想起させる曲", "「三拍子」といえば思い浮かぶ曲は？",
            "初星学園に特別講師として招いてみたいプロのアイドルといえば？", "料理の時に流したい曲は？", "トンチキソングと言えば",
            "「BRAND NEW FIELD1回分の茹で時間で良い感じの半熟卵が出来る」というツイートがバズった後にそのやり方でゆで卵を作ってるアイドルは？",
            "😀が似合うアイドル", String(repeating: "とても長い題", count: 13),
        ]
        for count in [1, 3, titles.count] {
            let polls = titles.prefix(count).enumerated().map { index, title in
                DailyPollInput(id: "p\(index)", title: title, isSong: index % 2 == 0, author: nil,
                               createdAtMs: 0, endsAtMs: 1_797_994_800_000 + Int64(index + 1) * 3_600_000, votes: 0)
            }
            let post = dailyPollPost(polls: polls, removed: [], nowMs: 1_797_994_800_000)
            let image = renderer.image(for: try XCTUnwrap(post.sheets.first))
            XCTAssertEqual(image.size, CGSize(width: 1200, height: 1600))
            XCTAssertEqual(image.scale, 1)
            let attachment = XCTAttachment(image: image)
            attachment.name = "お題の画像_\(count)件"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }

    /// どの題でも、字が右端の外へ出ない。
    func testRowsStayInsideTheImage() throws {
        let folder = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "fonts/line-seed-jp")
        let file = { (font: DailyPollFontStore.Font) in folder.appending(path: font.name) }
        try XCTSkipUnless(FileManager.default.fileExists(atPath: file(DailyPollFontStore.bold).path), "シミュレータで動かす")
        let type = try XCTUnwrap(DailyPollTypesetter(fonts: DailyPollFontFiles(
            regular: file(DailyPollFontStore.regular), bold: file(DailyPollFontStore.bold),
            extraBold: file(DailyPollFontStore.extraBold))))
        let rows = [
            ("", "トンチキソング", "と言えば"),
            ("初星学園に", "特別講師", "として招いてみたいプロのアイドルといえば？"),
            ("", String(repeating: "長", count: 14), String(repeating: "い題が続くときの", count: 8)),
        ]
        for (before, word, after) in rows {
            let row = DailyPollRow(id: "a", title: before + word + after, before: before, word: word, after: after,
                                   isSong: true, closing: nil)
            let layout = DailyPollRowLayout(row, height: 116, left: 48, right: 1152, type: type)
            XCTAssertEqual(layout.word + layout.lines.joined(), word + after)
            for line in layout.lines {
                XCTAssertLessThanOrEqual(layout.x + type.width(line, .regular, layout.sub), 1152.5, line)
            }
        }
    }
}
