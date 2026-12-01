import Foundation
import Observation

/// ファンアートの画面が共有する手元の状態 (♡ を付けた絵・見ない作者・自分の作者登録)。
///
/// どれもログインした人だけのもの。画面を開くたびに取り直さないよう、ログイン中の利用者ごとに 1 回読む。
/// 見ない作者の絵を一覧から外すのはコア (`fanartBoardLayout` / `fanartVisibleIndices`) で、ここは id を渡すだけ。
@MainActor
@Observable
final class FanartSession {
    static let shared = FanartSession()
    private init() {}

    private(set) var likedIds: Set<String> = []
    private(set) var blockedArtists: [FanartArtist] = []
    private(set) var myArtist: FanartMyArtist?
    /// 自分の作者登録を読み終えたか (nil の登録と、まだ読んでいないのを分ける)。
    private(set) var hasLoadedArtist = false
    private var loadedFor: String?

    var blockedIds: [String] { blockedArtists.map(\.id) }

    /// ログインしているか (DEBUG の見本 `FAKE_FANART=1` はログイン済みとして扱う)。
    var isSignedIn: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.environment["FAKE_FANART"] == "1" { return true }
        #endif
        return AuthService.shared.isSignedIn
    }

    private var gallery: any FanartGallery { AppContainer.shared.fanartGallery }

    /// ログインしていれば、♡・見ない作者・作者登録を 1 回読む (読めなくても画面は止めない)。
    /// 3 つとも読めたときだけ「読んだ」にする (圏外で失敗したら次に開いたときに読み直す)。
    /// ログアウト・アカウントの切り替えでは手元を空にし、遅れて届いた前の人の結果は捨てる。
    func refreshIfNeeded() async {
        let user = isSignedIn ? (AuthService.shared.userId ?? "signed-in") : nil
        guard let user else {
            if loadedFor != nil || !likedIds.isEmpty || myArtist != nil { reset() }
            return
        }
        if let loadedFor, loadedFor != user { reset() }
        guard loadedFor != user else { return }
        do {
            async let likes = gallery.myLikes()
            async let blocks = gallery.blockedArtists()
            async let artist = gallery.myArtist()
            let (l, b, a) = try await (likes, blocks, artist)
            let now = isSignedIn ? (AuthService.shared.userId ?? "signed-in") : nil
            guard now == user else { return }
            likedIds = l
            blockedArtists = b
            myArtist = a
            hasLoadedArtist = true
            loadedFor = user
        } catch {
            // 読めなかった。次の呼び出しで読み直す。
        }
    }

    // MARK: - 手元の投稿・削除 (一覧はエッジに 2 分残るので、手元で先に足し引きする)

    /// このセッションで投稿した絵 (新しい順)。
    private(set) var postedHere: [Fanart] = []
    /// このセッションで消した絵。
    private(set) var deletedHere: Set<String> = []

    func didPost(_ fanart: Fanart) {
        postedHere.insert(fanart, at: 0)
    }

    func didDelete(_ id: String) {
        deletedHere.insert(id)
        postedHere.removeAll { $0.id == id }
    }

    /// 読んだ一覧に、手元で投稿した絵 (その絞り方に当たり公開中のもの) を頭に足し、消した絵を外す。
    func merged(_ items: [Fanart], scope: FanartScope?) -> [Fanart] {
        let known = Set(items.map(\.id))
        let added = postedHere.filter { f in
            guard !known.contains(f.id), (f.status ?? "published") == "published" else { return false }
            switch scope {
            case .idol(let id): return f.idolIds.contains(id)
            case .song(let id): return f.songIds.contains(id)
            case .show(let id): return f.showIds.contains(id)
            case .artist(let id): return f.artist?.id == id
            case nil: return true
            }
        }
        return (added + items).filter { !deletedHere.contains($0.id) }
    }

    /// 作者登録を読み直す (投稿の前)。読めなければ投げる。
    func reloadArtist() async throws -> FanartMyArtist? {
        let a = try await gallery.myArtist()
        myArtist = a
        hasLoadedArtist = true
        return a
    }

    func setArtist(_ artist: FanartMyArtist) {
        myArtist = artist
        hasLoadedArtist = true
    }

    /// 自分の絵か (作者登録の id と作品の作者の id が同じ)。
    func isMine(_ fanart: Fanart) -> Bool {
        guard let mine = myArtist?.id, let theirs = fanart.artist?.id else { return false }
        return mine == theirs
    }

    /// ♡ を付け外しして、今の数を返す。先に手元を切り替え、失敗したら戻す。
    func toggleLike(_ id: String) async throws -> Int {
        let liked = !likedIds.contains(id)
        if liked { likedIds.insert(id) } else { likedIds.remove(id) }
        do {
            return try await gallery.setLiked(id: id, liked: liked)
        } catch {
            if liked { likedIds.remove(id) } else { likedIds.insert(id) }
            throw error
        }
    }

    func setBlocked(_ artist: FanartArtist, blocked: Bool) async throws {
        try await gallery.setBlocked(artistId: artist.id, blocked: blocked)
        blockedArtists.removeAll { $0.id == artist.id }
        if blocked { blockedArtists.append(FanartArtist(id: artist.id, name: artist.name)) }
    }

    func isBlocked(_ artistId: String?) -> Bool {
        guard let artistId else { return false }
        return blockedArtists.contains { $0.id == artistId }
    }

    private func reset() {
        postedHere = []
        deletedHere = []
        likedIds = []
        blockedArtists = []
        myArtist = nil
        hasLoadedArtist = false
        loadedFor = nil
    }
}

/// 一覧を開く先 (どこから開いたか・題・投稿に最初から入れるタグ)。
struct FanartListTarget: Hashable {
    let scope: FanartScope
    /// 「天海春香のファンアート」。
    let title: String
    let prefill: FanartPrefill
}

/// 投稿の画面に最初から入れるタグ (開いていたアイドル・曲・公演)。
struct FanartPrefill: Hashable, Identifiable {
    var idolIds: [String] = []
    var songIds: [String] = []
    var showIds: [String] = []

    var id: String { (idolIds + ["|"] + songIds + ["|"] + showIds).joined(separator: ",") }
}

extension Fanart {
    /// 見ない作者の判定とならべ方をコアに渡す形。
    var tileInput: FanartTileInput {
        FanartTileInput(artistId: artist?.id, width: UInt32(max(0, thumbWidth)), height: UInt32(max(0, thumbHeight)))
    }
}
