import Foundation
import Observation
import OSLog
import UIKit

private let logger = Logger(subsystem: "com.fugaif.ImasLiveDB", category: "daily_poll_images")

/// 運営が X に手で出す「お題の画像」の状態。
///
/// 受付中のお題を全部読み、画像ごとの行と投稿の文をコア (`dailyPollPost`) に組んでもらって、
/// 画像に描く。お題を外すとコアに組み直してもらい、空いた所に次のお題を入れる。
@MainActor
@Observable
final class DailyPollImagesViewModel {
    typealias Render = @Sendable ([DailyPollSheet]) async throws -> [UIImage]

    /// サーバが 1 回に返す上限 (`GET /polls` の limit の最大)。
    private static let pageSize = 100

    private struct Rendered {
        let sheet: DailyPollSheet
        let image: UIImage
    }

    private let voting: any CommunityVoting
    private let render: Render
    private let now: @Sendable () -> Date

    /// 画像の中身と文。読み終わるまでは nil。
    private(set) var post: DailyPollPost?
    private(set) var loadError: String?
    private(set) var isLoading = false

    private var polls: [DailyPollInput] = []
    private var takenAtMs: Int64 = 0
    private var removed: [String] = []
    private var deselected: Set<String> = []
    private var rendered: [String: Rendered] = [:]

    nonisolated init(voting: any CommunityVoting,
                     render: @escaping Render = DailyPollImageRenderer.render,
                     now: @escaping @Sendable () -> Date = { Date() }) {
        self.voting = voting
        self.render = render
        self.now = now
    }

    var sheets: [DailyPollSheet] { post?.sheets ?? [] }

    func sheet(_ key: String) -> DailyPollSheet? { sheets.first { $0.key == key } }

    /// 描けている画像。お題を外した直後は、描き直すまで前の画像を返す。
    func image(_ key: String) -> UIImage? { rendered[key]?.image }

    func isSelected(_ key: String) -> Bool { !deselected.contains(key) }

    func toggle(_ key: String) {
        if deselected.remove(key) == nil { deselected.insert(key) }
    }

    /// 選んだ画像 (並び順)。どれかが描き終わっていなければ空 (前の中身のまま出さない)。
    var selectedImages: [UIImage] {
        let selected = sheets.filter { isSelected($0.key) }
        let images = selected.compactMap { sheet in
            rendered[sheet.key].flatMap { $0.sheet == sheet ? $0.image : nil }
        }
        return images.count == selected.count ? images : []
    }

    /// 受付中のお題を読み直して、画像を作り直す。外したお題は外したままにする。
    func load() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            polls = try await openPolls()
            takenAtMs = Self.epochMs(now())
            loadError = nil
            await rebuild()
        } catch {
            logger.error("daily_poll_images_load_failed: \(error.localizedDescription)")
            loadError = error.localizedDescription
        }
    }

    /// お題を画像から外す。
    func remove(_ pollId: String) async {
        guard !removed.contains(pollId) else { return }
        removed.append(pollId)
        await rebuild()
    }

    private func rebuild() async {
        let post = dailyPollPost(polls: polls, removed: removed, nowMs: takenAtMs)
        self.post = post
        let changed = post.sheets.filter { rendered[$0.key]?.sheet != $0 }
        guard !changed.isEmpty else { return }
        do {
            let images = try await render(changed)
            // 描いている間に次のお題が外されていたら、その中身はもう古いので捨てる。
            for (sheet, image) in zip(changed, images) where self.sheet(sheet.key) == sheet {
                rendered[sheet.key] = Rendered(sheet: sheet, image: image)
            }
        } catch {
            logger.error("daily_poll_images_render_failed: \(error.localizedDescription)")
            loadError = error.localizedDescription
        }
    }

    /// 受付中のお題を全部。自分が通報したお題は、一覧と同じく出さない。
    private func openPolls() async throws -> [DailyPollInput] {
        var seen: Set<String> = []
        var out: [DailyPollInput] = []
        var offset = 0
        while true {
            let page = try await voting.activePolls(
                offset: offset, limit: Self.pageSize, sort: .standard(active: true), category: nil)
            for poll in page where pollListShows(reportedByMe: poll.reportedByMe == true) && seen.insert(poll.id).inserted {
                out.append(DailyPollInput(
                    id: poll.id, title: poll.title, isSong: poll.targetType == .song, author: poll.createdBy,
                    createdAtMs: Self.epochMs(poll.createdAt), endsAtMs: Self.epochMs(poll.endsAt),
                    votes: UInt32(clamping: poll.totalVotes ?? 0)))
            }
            guard page.count == Self.pageSize else { return out }
            offset += page.count
        }
    }

    private static func epochMs(_ date: Date) -> Int64 { Int64((date.timeIntervalSince1970 * 1000).rounded()) }
}

/// 画像 1 枚の画面への遷移。一覧と同じ状態を使う (外した結果が一覧の画像にも出る)。
struct DailyPollImageRoute: Hashable {
    let model: DailyPollImagesViewModel
    let key: String

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.model === rhs.model && lhs.key == rhs.key }

    func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(model))
        hasher.combine(key)
    }
}
