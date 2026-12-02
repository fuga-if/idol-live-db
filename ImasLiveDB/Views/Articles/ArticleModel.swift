import Foundation
import Observation

/// 記事 1 本の読み込みと、つながっているページ。
///
/// 何を送るか・応答をどう読むかはコア (`articleRequest` / `article*FromJson`) が決める。
/// ここは送って受け取るだけ。記事・つながり・下書きの有無を 1 か所に持ち、
/// 記事タブ (タグ詳細) と言葉のページ (`ArticleScreen`) の両方から使う。
@MainActor
@Observable
final class ArticleModel {
    let target: ArticleTarget
    let api: any ArticleSending

    private(set) var article: Article?
    private(set) var blocks: [ArticleBlockView] = []
    private(set) var links: ArticleLinks?
    private(set) var isLoading = true
    private(set) var failed = false

    nonisolated init(target: ArticleTarget, api: any ArticleSending = AppContainer.shared.articleSending) {
        self.target = target
        self.api = api
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            async let articleJSON = api.send(articleRequest(op: .get(target: target)))
            async let linksJSON = api.send(articleRequest(op: .links(target: target)))
            let a = articleFromJson(json: try await articleJSON)
            article = a
            blocks = a.map { articleBlocks(markdown: $0.markdown) } ?? []
            links = (try? await linksJSON).flatMap { articleLinksFromJson(json: $0) }
            failed = false
        } catch {
            failed = article == nil
        }
    }

    /// 保存・戻しのあと、返ってきた記事をそのまま反映する (読み直さない)。
    func apply(_ saved: Article) {
        article = saved
        blocks = articleBlocks(markdown: saved.markdown)
    }
}

/// 記事のリンクの行き先を、詳細画面の行き先にする。
///
/// タグは名前が要るだけなのでリンクの文字を名前に使う。曲・アイドルなどは端末の DB から引く
/// (無ければ何もしない)。言葉は言葉のページ。
enum ArticleLinkRouting {
    static func destination(kind: String, id: String, text: String) async -> DetailDestination? {
        let c = AppContainer.shared
        let tag = SongTagEntry(id: id, name: text, color: nil, category: nil, voteCount: 0)
        switch kind {
        case "song_tag": return .tagDetail(tag)
        case "idol_tag": return .idolTagDetail(tag)
        case "unit_tag": return .unitTagDetail(tag)
        case "term": return .article(ArticleTarget(targetType: "term", targetId: id), title: id)
        case "song": return (try? await c.songReading.songs(ids: [id]))?.first.map { .song($0) }
        case "idol": return (try? await c.idolReading.idol(id: id)).flatMap { $0 }.map { .idol($0) }
        case "unit": return (try? await c.unitReading.unit(id: id)).flatMap { $0 }.map { .unit($0) }
        case "event": return (try? await c.eventReading.event(id: id)).flatMap { $0 }.map { .event($0) }
        case "show": return (try? await c.showReading.show(id: id)).flatMap { $0 }.map { .show($0) }
        default: return nil
        }
    }

    /// つながりの 1 件の行き先 (記事の対象の種類と id)。タグの名前はまだ分からないので頭の文を出す画面へ。
    static func destination(for entry: ArticleLinkEntry, name: String?) async -> DetailDestination? {
        await destination(kind: entry.targetType, id: entry.targetId, text: name ?? entry.targetId)
    }
}
