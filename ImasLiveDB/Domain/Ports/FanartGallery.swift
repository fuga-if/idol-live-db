import Foundation

/// ファンアート (描いた本人が作者登録して投稿する絵) のポート。
///
/// サーバは `imas-live-api/src/routes/fanart.ts`。応答は snake_case の JSON。
/// まだ本番に出ていない間は 404 / 503 が返るので、読む側は「段ごと出さない」に倒す
/// (エラーにしない。見分けはアダプタの `FanartUnavailable`)。
///
/// ⚠️ Domain 規約: このファイルは `SwiftUI` / `GRDB` / `CloudKit` を import しない。
protocol FanartGallery: Sendable {
    /// `GET /fanart?idol=|song=|show=|artist=&before=&limit=`。新しい順。`total` は最初のページだけ。
    func list(scope: FanartScope?, before: String?, limit: Int) async throws -> FanartPage
    /// `GET /fanart/:id`。作者の pixiv・X も入る。
    func fanart(id: String) async throws -> Fanart
    /// `GET /fanart/artists/:artist_id`。
    func artistPage(id: String) async throws -> FanartArtistPage
    /// `GET /me/fanart-artist`。登録が無ければ nil。要ログイン。
    func myArtist() async throws -> FanartMyArtist?
    /// `PUT /me/fanart-artist`。要ログイン。
    func saveArtist(name: String, pixivUrl: String?, xUrl: String?) async throws -> FanartMyArtist
    /// `POST /fanart` (multipart)。作者登録が無いと 403 なので、先に `myArtist` で確かめる。
    func post(_ upload: FanartUpload) async throws -> Fanart
    /// `DELETE /fanart/:id` (作者かモデレーター)。
    func delete(id: String) async throws
    /// `POST|DELETE /fanart/:id/like`。今の ♡ の数を返す。
    func setLiked(id: String, liked: Bool) async throws -> Int
    /// `GET /me/fanart-likes`。
    func myLikes() async throws -> Set<String>
    /// `POST /fanart/:id/report`。
    func report(id: String, reason: String, note: String?) async throws
    /// `GET /me/fanart`。確認待ち・非公開も入る (状態つき)。
    func myFanarts() async throws -> [Fanart]
    /// `GET /me/fanart-blocks`。
    func blockedArtists() async throws -> [FanartArtist]
    /// `PUT|DELETE /me/fanart-blocks/:artist_id`。
    func setBlocked(artistId: String, blocked: Bool) async throws
}

/// 一覧の絞り方 (どのページから開いたか)。
enum FanartScope: Hashable, Sendable {
    case idol(String)
    case song(String)
    case show(String)
    case artist(String)

    /// 一覧の問い合わせの鍵と値。
    var query: (key: String, value: String) {
        switch self {
        case .idol(let id): ("idol", id)
        case .song(let id): ("song", id)
        case .show(let id): ("show", id)
        case .artist(let id): ("artist", id)
        }
    }
}

// MARK: - DTO

struct FanartArtist: Decodable, Sendable, Hashable, Identifiable {
    /// 外に出す作者の id (`fanart_artists.public_id`)。
    let id: String
    let name: String
    var pixivUrl: String? = nil
    var xUrl: String? = nil
}

struct Fanart: Decodable, Sendable, Hashable, Identifiable {
    let id: String
    let title: String?
    let caption: String?
    let sourceUrl: String?
    let width: Int
    let height: Int
    let thumbWidth: Int
    let thumbHeight: Int
    let thumbUrl: String
    let imageUrl: String
    let artist: FanartArtist?
    let idolIds: [String]
    let songIds: [String]
    let showIds: [String]
    var likeCount: Int
    /// 公開した時刻 (`YYYY-MM-DD HH:MM:SS`、UTC)。確認待ちは nil。
    let publishedAt: String?
    var createdAt: String? = nil
    /// 自分の投稿 (`/me/fanart`・投稿の応答) にだけ入る。
    var status: String? = nil
    var holdReason: String? = nil

    var thumbURL: URL? { URL(string: thumbUrl) }
    var imageURL: URL? { URL(string: imageUrl) }
    /// 縦 ÷ 横 (縮小画像の大きさから。0 は正方形とみなす)。
    var aspect: Double { thumbWidth > 0 && thumbHeight > 0 ? Double(thumbHeight) / Double(thumbWidth) : 1 }
}

struct FanartPage: Decodable, Sendable {
    let fanarts: [Fanart]
    let total: Int?
    let next: String?
}

struct FanartArtistPage: Decodable, Sendable {
    let artist: FanartArtist
    let publishedCount: Int
}

/// 自分の作者登録。
struct FanartMyArtist: Decodable, Sendable, Hashable {
    let id: String
    let name: String
    let pixivUrl: String?
    let xUrl: String?
    /// 運営に 2 枚認められて、以降はすぐ公開される。
    let trusted: Bool
}

/// 投稿の中身 (画像は描き直し済みの JPEG)。
struct FanartUpload: Sendable {
    let image: Data
    let thumb: Data
    let dhash: String?
    let idolIds: [String]
    let songIds: [String]
    let showIds: [String]
    let title: String?
    let caption: String?
    let sourceUrl: String?
}
