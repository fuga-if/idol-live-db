import Foundation

/// ひとことの「非表示」を覚える場所。端末にだけ置き、サーバーには送らない (docs/POLL-COMMENTS.md)。
protocol PollCommentHideStoring: Sendable {
    func load() -> PollCommentLocalHides
    func save(_ hides: PollCommentLocalHides)
}

/// UserDefaults に置く実装。お題をまたいで同じ (書き手ごとの非表示はどのお題にも効く)。
struct PollCommentHideStore: PollCommentHideStoring {
    static let shared = PollCommentHideStore()

    private let commentsKey = "poll_comment_hidden_ids_v1"
    private let authorsKey = "poll_comment_hidden_authors_v1"
    /// 古いものから捨てる上限 (端末に溜め込みすぎない)。
    private let cap = 2000

    func load() -> PollCommentLocalHides {
        let defaults = UserDefaults.standard
        return PollCommentLocalHides(
            commentIds: defaults.stringArray(forKey: commentsKey) ?? [],
            authorPublicIds: defaults.stringArray(forKey: authorsKey) ?? []
        )
    }

    func save(_ hides: PollCommentLocalHides) {
        let defaults = UserDefaults.standard
        defaults.set(Array(hides.commentIds.suffix(cap)), forKey: commentsKey)
        defaults.set(Array(hides.authorPublicIds.suffix(cap)), forKey: authorsKey)
    }
}
