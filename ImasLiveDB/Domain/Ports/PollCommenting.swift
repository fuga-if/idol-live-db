import Foundation

/// お題のひとこと (公開コメント) の口 (Domain)。
///
/// 送る中身 (メソッド・パス・本文) はコアの `pollCommentRequest` が決め、応答の JSON はコアが読む。
/// ここは 1 回ぶんを運ぶだけ。断られたときは `PollCommentFailure` (番号と本文) を投げる
/// (どの断りかを読むのはコアの `pollCommentRejection`)。
///
/// ⚠️ Domain レイヤの規約: `SwiftUI` / `GRDB` / `CloudKit` を import しない。
protocol PollCommenting: Sendable {
    /// 送って、応答の本文 (JSON) を返す。
    func send(_ request: PollCommentRequest) async throws -> String
}

/// サーバーに断られた (2xx でない)。`status` 0 は届かなかった (通信の失敗)。
struct PollCommentFailure: Error, Sendable, Equatable {
    let status: Int
    let body: String
}
