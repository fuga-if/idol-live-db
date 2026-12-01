import Foundation
import UIKit

/// ファンアートの API クライアント (`FanartGallery` の実装)。
actor FanartAPI: FanartGallery {
    static let shared = FanartAPI()
    private init() {}

    /// 端末の URLCache に残さない口を使う (一覧は max-age=120 なので、`shared` だと投稿・削除の後に
    /// 引っ張って更新しても古い一覧が出る)。エッジに残る分は画面側が手元の投稿・削除で足し引きする。
    private var api: APIClient { APIClient.noDiskCache }

    func list(scope: FanartScope?, before: String?, limit: Int) async throws -> FanartPage {
        var query: [String: String] = ["limit": String(limit)]
        if let scope { query[scope.query.key] = scope.query.value }
        if let before { query["before"] = before }
        return try await api.request("GET", path: "/fanart", query: query)
    }

    private struct FanartBox: Decodable { let fanart: Fanart }

    func fanart(id: String) async throws -> Fanart {
        // ログイン中は作者・モデレーターなら確認待ちも見える。
        let box: FanartBox = try await api.request("GET", path: "/fanart/\(id)", authorized: await AuthService.shared.isSignedIn)
        return box.fanart
    }

    func artistPage(id: String) async throws -> FanartArtistPage {
        try await api.request("GET", path: "/fanart/artists/\(id)")
    }

    private struct ArtistBox: Decodable { let artist: FanartMyArtist? }

    func myArtist() async throws -> FanartMyArtist? {
        let box: ArtistBox = try await api.request("GET", path: "/me/fanart-artist", authorized: true)
        return box.artist
    }

    private struct ArtistBody: Encodable {
        let name: String
        let pixivUrl: String?
        let xUrl: String?
        let agreedToRules = true
    }

    func saveArtist(name: String, pixivUrl: String?, xUrl: String?) async throws -> FanartMyArtist {
        let box: ArtistBox = try await api.request(
            "PUT", path: "/me/fanart-artist", body: ArtistBody(name: name, pixivUrl: pixivUrl, xUrl: xUrl), authorized: true)
        guard let artist = box.artist else { throw APIClientError.server(status: 500, body: nil) }
        return artist
    }

    private struct Meta: Encodable {
        let agreedToRules = true
        let idolIds: [String]
        let songIds: [String]
        let showIds: [String]
        let title: String?
        let caption: String?
        let sourceUrl: String?
        let dhash: String?
    }

    func post(_ upload: FanartUpload) async throws -> Fanart {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        let meta = try encoder.encode(Meta(
            idolIds: upload.idolIds, songIds: upload.songIds, showIds: upload.showIds,
            title: upload.title, caption: upload.caption, sourceUrl: upload.sourceUrl, dhash: upload.dhash))
        let box: FanartBox = try await api.requestMultipart("POST", path: "/fanart", parts: [
            .init(name: "meta", data: meta),
            .init(name: "image", data: upload.image, filename: "image.jpg", contentType: "image/jpeg"),
            .init(name: "thumb", data: upload.thumb, filename: "thumb.jpg", contentType: "image/jpeg"),
        ])
        return box.fanart
    }

    func delete(id: String) async throws {
        try await api.requestVoid("DELETE", path: "/fanart/\(id)", authorized: true)
    }

    private struct LikeResponse: Decodable { let likeCount: Int }

    func setLiked(id: String, liked: Bool) async throws -> Int {
        let res: LikeResponse = try await api.request(liked ? "POST" : "DELETE", path: "/fanart/\(id)/like", authorized: true)
        return res.likeCount
    }

    private struct IdsBox: Decodable { let ids: [String] }

    func myLikes() async throws -> Set<String> {
        let box: IdsBox = try await api.request("GET", path: "/me/fanart-likes", authorized: true)
        return Set(box.ids)
    }

    private struct ReportBody: Encodable { let reason: String; let note: String? }

    func report(id: String, reason: String, note: String?) async throws {
        try await api.requestVoid("POST", path: "/fanart/\(id)/report", body: ReportBody(reason: reason, note: note), authorized: true)
    }

    private struct ListBox: Decodable { let fanarts: [Fanart] }

    func myFanarts() async throws -> [Fanart] {
        let box: ListBox = try await api.request("GET", path: "/me/fanart", authorized: true)
        return box.fanarts
    }

    private struct BlocksBox: Decodable { let artists: [FanartArtist] }

    func blockedArtists() async throws -> [FanartArtist] {
        let box: BlocksBox = try await api.request("GET", path: "/me/fanart-blocks", authorized: true)
        return box.artists
    }

    func setBlocked(artistId: String, blocked: Bool) async throws {
        try await api.requestVoid(blocked ? "PUT" : "DELETE", path: "/me/fanart-blocks/\(artistId)", authorized: true)
    }
}

/// サーバに無い (まだ出ていない / 画像の置き場が無い) とき。段を出さない (エラーにしない)。
enum FanartUnavailable {
    static func matches(_ error: Error) -> Bool {
        switch error as? APIClientError {
        case .notFound: return true
        case .server(let status, _): return status == 503
        default: return false
        }
    }
}

#if DEBUG
/// `FAKE_FANART=1` のときの見本 (Worker 未デプロイ・ログイン無しで画面を確かめる)。
/// 絵は端末の一時フォルダに図形を描いた JPEG を作って file URL で渡す。
actor FakeFanartGallery: FanartGallery {
    private var items: [Fanart] = []
    private var likes: Set<String> = []
    private var blocks: [FanartArtist] = []
    private var artist: FanartMyArtist? = FanartMyArtist(
        id: "a_me", name: "ふが", pixivUrl: "https://www.pixiv.net/users/1", xUrl: "https://x.com/idollivedb", trusted: false)

    private static let artists = [
        FanartArtist(id: "a_haru", name: "はるかぜ", pixivUrl: "https://www.pixiv.net/users/11", xUrl: "https://x.com/harukaze"),
        FanartArtist(id: "a_tiki", name: "千早描き", pixivUrl: nil, xUrl: "https://x.com/chihaya_e"),
        FanartArtist(id: "a_me", name: "ふが", pixivUrl: "https://www.pixiv.net/users/1", xUrl: "https://x.com/idollivedb"),
    ]
    private static let palette: [(UInt32, UInt32, UInt32)] = [
        (0xF6D5D6, 0xE22B30, 0x1B1822), (0x1B1822, 0xE22B30, 0xFFE43F), (0xFFFDF8, 0xE22B30, 0x2743D2),
        (0xFFE43F, 0xE22B30, 0x1B1822), (0x2743D2, 0xFFFDF8, 0xB4E04B), (0xE22B30, 0xFFFDF8, 0x1B1822),
        (0xB4E04B, 0x1B1822, 0xFFFDF8), (0xF3E9FF, 0x9238BE, 0x1B1822), (0x01A860, 0xFFFDF8, 0xFFE43F),
    ]
    private static let sizes: [(Int, Int)] = [(600, 800), (640, 640), (600, 800), (640, 480), (500, 800), (640, 640), (480, 640), (640, 400), (600, 900)]

    private func seedIfNeeded(scope: FanartScope?) {
        guard items.isEmpty else { return }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("fake_fanart", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let idolId: String = { if case .idol(let id) = scope { return id }; return "765as_天海春香" }()
        for i in 0..<14 {
            let (w, h) = Self.sizes[i % Self.sizes.count]
            let url = dir.appendingPathComponent("f\(i).jpg")
            if !FileManager.default.fileExists(atPath: url.path) {
                try? Self.draw(i: i, width: w, height: h).write(to: url)
            }
            let artist = Self.artists[i % 3]
            var tags = [idolId]
            if i % 3 == 1 { tags.append("765as_如月千早") }
            items.append(Fanart(
                id: "f\(i)", title: i % 2 == 0 ? "春の絵 \(i + 1)" : nil, caption: i == 0 ? "ライブの帰り道に描きました。" : nil,
                sourceUrl: i % 2 == 0 ? "https://www.pixiv.net/artworks/\(1000 + i)" : nil,
                width: w * 2, height: h * 2, thumbWidth: w, thumbHeight: h,
                thumbUrl: url.absoluteString, imageUrl: url.absoluteString,
                artist: artist, idolIds: tags, songIds: i % 4 == 0 ? ["765as_ready"] : [],
                showIds: { if case .show(let id) = scope { return [id] }; return [] }(),
                likeCount: 30 - i, publishedAt: "2026-11-\(String(format: "%02d", 28 - i)) 12:00:00",
                status: artist.id == "a_me" ? (i == 2 ? "pending" : "published") : nil,
                holdReason: i == 2 ? "first_posts" : nil))
        }
    }

    /// 投稿の画面の見本の絵 (縦長の図形の JPEG)。
    static func sampleImage() -> Data? { draw(i: 0, width: 1200, height: 1600) }

    private static func draw(i: Int, width: Int, height: Int) -> Data {
        let (bg, mid, fg) = palette[i % palette.count]
        func c(_ v: UInt32) -> UIColor {
            UIColor(red: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255, blue: CGFloat(v & 0xFF) / 255, alpha: 1)
        }
        let size = CGSize(width: width, height: height)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            c(bg).setFill(); ctx.fill(CGRect(origin: .zero, size: size))
            c(mid).setFill()
            let r = CGFloat(min(width, height)) * 0.28
            ctx.cgContext.fillEllipse(in: CGRect(x: CGFloat(width) / 2 - r, y: CGFloat(height) * 0.36 - r, width: r * 2, height: r * 2))
            c(fg).setFill()
            ctx.fill(CGRect(x: CGFloat(width) * 0.2, y: CGFloat(height) * 0.66, width: CGFloat(width) * 0.6, height: CGFloat(height) * 0.34))
        }
        return image.jpegData(compressionQuality: 0.8) ?? Data()
    }

    private func visible(_ scope: FanartScope?) -> [Fanart] {
        items.filter { f in
            guard f.status == nil || f.status == "published" else { return false }
            switch scope {
            case .idol(let id): return f.idolIds.contains(id)
            case .song(let id): return f.songIds.contains(id)
            case .show(let id): return f.showIds.contains(id)
            case .artist(let id): return f.artist?.id == id
            case nil: return true
            }
        }
    }

    func list(scope: FanartScope?, before: String?, limit: Int) async throws -> FanartPage {
        seedIfNeeded(scope: scope)
        let all = visible(scope)
        let start = before.flatMap { b in all.firstIndex { $0.id == b }.map { $0 + 1 } } ?? 0
        let page = Array(all.dropFirst(start).prefix(limit))
        let next = start + page.count < all.count ? page.last?.id : nil
        return FanartPage(fanarts: page, total: before == nil ? all.count : nil, next: next)
    }

    func fanart(id: String) async throws -> Fanart {
        seedIfNeeded(scope: nil)
        guard let f = items.first(where: { $0.id == id }) else { throw APIClientError.notFound }
        return f
    }

    func artistPage(id: String) async throws -> FanartArtistPage {
        seedIfNeeded(scope: nil)
        guard let a = Self.artists.first(where: { $0.id == id }) else { throw APIClientError.notFound }
        return FanartArtistPage(artist: a, publishedCount: visible(.artist(id)).count)
    }

    func myArtist() async throws -> FanartMyArtist? { artist }

    func saveArtist(name: String, pixivUrl: String?, xUrl: String?) async throws -> FanartMyArtist {
        let a = FanartMyArtist(id: "a_me", name: name, pixivUrl: pixivUrl, xUrl: xUrl, trusted: false)
        artist = a
        return a
    }

    func post(_ upload: FanartUpload) async throws -> Fanart {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("fake_fanart/post_\(items.count).jpg")
        try upload.thumb.write(to: url)
        let thumb = UIImage(data: upload.thumb)
        let f = Fanart(
            id: "p\(items.count)", title: upload.title, caption: upload.caption, sourceUrl: upload.sourceUrl,
            width: Int(thumb?.size.width ?? 1) * 3, height: Int(thumb?.size.height ?? 1) * 3,
            thumbWidth: Int(thumb?.size.width ?? 1), thumbHeight: Int(thumb?.size.height ?? 1),
            thumbUrl: url.absoluteString, imageUrl: url.absoluteString, artist: Self.artists[2],
            idolIds: upload.idolIds, songIds: upload.songIds, showIds: upload.showIds, likeCount: 0,
            publishedAt: nil, status: "pending", holdReason: "first_posts")
        items.insert(f, at: 0)
        return f
    }

    func delete(id: String) async throws { items.removeAll { $0.id == id } }

    func setLiked(id: String, liked: Bool) async throws -> Int {
        if liked { likes.insert(id) } else { likes.remove(id) }
        guard let i = items.firstIndex(where: { $0.id == id }) else { return 0 }
        items[i].likeCount += liked ? 1 : -1
        return items[i].likeCount
    }

    func myLikes() async throws -> Set<String> { likes }
    func report(id: String, reason: String, note: String?) async throws {}

    func myFanarts() async throws -> [Fanart] {
        seedIfNeeded(scope: nil)
        return items.filter { $0.artist?.id == "a_me" }.map { f in
            var f = f
            if f.status == nil { f.status = "published" }
            return f
        }
    }

    func blockedArtists() async throws -> [FanartArtist] { blocks }

    func setBlocked(artistId: String, blocked: Bool) async throws {
        blocks.removeAll { $0.id == artistId }
        if blocked, let a = Self.artists.first(where: { $0.id == artistId }) { blocks.append(a) }
    }
}
#endif
