import Foundation

/// 記事 (用語辞典) の口 (Domain)。
///
/// 送る中身 (メソッド・パス・本文) はコアの `articleRequest` が決め、応答の JSON はコアが読む。
/// ここは 1 回ぶんを運ぶだけ。断られたときは `ArticleFailure` (番号と本文) を投げる
/// (保存の断りを言葉にするのはコアの `articleSaveOutcome`)。
///
/// ⚠️ Domain レイヤの規約: `SwiftUI` / `GRDB` / `CloudKit` を import しない。
protocol ArticleSending: Sendable {
    /// 送って、応答の本文 (JSON) を返す。
    func send(_ request: ArticleRequest) async throws -> String
}

/// サーバーに断られた (2xx でない)。`status` 0 は届かなかった (通信の失敗)。
struct ArticleFailure: Error, Sendable, Equatable {
    let status: Int
    let body: String
}
