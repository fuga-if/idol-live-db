import Foundation

/// アプリが受け取る deeplink の種別。
/// - Universal Links: `https://imas-live-api.tokata3011.workers.dev/app/events/{id}` など
/// - 公開サイトの詳細ページ: `https://idollivedb.fugaapp.site/events/{id}/` (`shows` / `songs` も)
/// - Custom scheme:   `imaslivedb://events/{id}` など (開発・テストで確実に動く経路)
enum Deeplink: Equatable {
    case event(id: String)
    case show(id: String)
    /// 曲の詳細 (`imaslivedb://songs/{id}`)。いまはウィジェット「今日の1曲」から。
    case song(id: String)
    /// みんなの投票のお題 (`https://idollivedb.fugaapp.site/polls/#poll-{id}`、旧 `/app/polls/{id}`)。
    /// 実体はサーバ側なので local DB 解決は不要。
    case poll(id: String)
    /// P名刺 (`https://idollivedb.fugaapp.site/p/#…` / `imaslivedb://p#…`)。中身は `#` の後ろ。
    /// サーバに何も無いので local DB も API も引かず、受け取りの確認を開く。
    case producerCard(payload: String)
    /// 名刺ファイル (`.imascard`) を「このアプリで開く」で渡されたとき。
    case producerCardFile(URL)
}

/// deeplink URL の解析と、ローカル DB を引いた遷移先 (DetailDestination) への解決。
enum DeeplinkRouter {
    /// URL を `Deeplink` に解析する。対象外の URL は nil (呼び出し側で安全に無視)。
    /// `URL.pathComponents` / `host()` は percent-decode 済みなので
    /// `ml_kasuga_mirai` 形式の TEXT PK がそのまま得られる。
    static func parse(_ url: URL) -> Deeplink? {
        // 名刺ファイル。拡張子・名乗りはコア (`cardFileTypeInfo`)。
        if url.isFileURL {
            return url.pathExtension.lowercased() == cardFileTypeInfo().extension ? .producerCardFile(url) : nil
        }
        // P名刺の URL。どの形を名刺と読むかはコア (`classifyScannedCode`) 一本。
        if case .card(_, let payload) = classifyScannedCode(text: url.absoluteString) {
            return .producerCard(payload: payload)
        }
        // お題の共有 URL (公開サイトの形・旧い API ドメインの形)。どの形をお題と読むかはコア一本。
        if let id = sharePollIdFromUrl(url: url.absoluteString) {
            return .poll(id: id)
        }
        // 公開サイトの詳細ページ (`/events/{id}/`・`/shows/{id}/`・`/songs/{id}/`)。どの形を読むかはコア一本。
        if let detail = shareWebDetailFromUrl(url: url.absoluteString) {
            switch detail {
            case .event(let id): return .event(id: id)
            case .show(let id): return .show(id: id)
            case .song(let id): return .song(id: id)
            }
        }
        if url.scheme == DeeplinkBuilder.customScheme {
            // imaslivedb://events/{id} → host="events", pathComponents=["/", "{id}"]
            guard let host = url.host() else { return nil }
            let components = url.pathComponents.filter { $0 != "/" }
            guard components.count == 1, let id = components.first, !id.isEmpty else { return nil }
            return deeplink(kind: host, id: id)
        }

        // Universal Link: https://{worker}/app/(events|shows)/{id}
        guard url.scheme == "https",
              url.host()?.lowercased() == DeeplinkBuilder.universalLinkBase.host()
        else { return nil }
        let components = url.pathComponents.filter { $0 != "/" }
        guard components.count == 3, components[0] == "app",
              let id = components.last, !id.isEmpty
        else { return nil }
        return deeplink(kind: components[1], id: id)
    }

    /// 公開サイトのホスト。ここのページから開かれて手元に無いときは、アプリ内のブラウザでそのページを開く。
    static let webHost = "idollivedb.fugaapp.site"

    /// 公開サイトのページの URL か (手元で引けなかったときにページへ戻す先があるか)。
    static func isWebPage(_ url: URL) -> Bool {
        url.scheme == "https" && url.host()?.lowercased() == webHost
    }

    private static func deeplink(kind: String, id: String) -> Deeplink? {
        switch kind {
        case "events": return .event(id: id)
        case "shows": return .show(id: id)
        case "songs": return .song(id: id)
        case "polls": return .poll(id: id)
        default: return nil
        }
    }

    /// `Deeplink` をローカル DB で解決して画面遷移先を返す。
    /// 未知 ID (未同期・削除済み) は nil、DB エラーは throw — 呼び出し側で
    /// 「見つからない」と「読み込み失敗」を出し分ける。
    static func destination(for link: Deeplink, database: AppDatabase) throws -> DetailDestination? {
        switch link {
        case .event(let id):
            return try database.fetchEvent(id: id).map(DetailDestination.event)
        case .show(let id):
            return try database.fetchShow(id: id).map(DetailDestination.show)
        case .song(let id):
            return try database.fetchSongs(ids: [id]).first.map(DetailDestination.song)
        case .poll(let id):
            // お題は API 側にしか存在しないので local 解決はしない。存在しない ID は
            // PollDetailView 側が「読み込みに失敗しました」を出す。
            return .poll(id: id)
        case .producerCard, .producerCardFile:
            // 詳細画面ではなく受け取りの確認を開く (ContentView が先に拾う)。
            return nil
        }
    }
}
