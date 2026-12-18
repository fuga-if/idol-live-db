import SwiftUI

/// 公演の画面のセトリの 1 行 (読むだけ): 曲順・ジャケット・曲名・歌唱者・Good の数。
///
/// 記録のためのボタンや印は置かない (自分の記録は「参加レポ」のタブ)。歌唱者の 1 行の組み方は
/// コア (`showPagePerformerLine`)。見た目は `ImasQuietSongRow`。
struct ShowPageSongRow: View {
    @Environment(AppDatabase.self) private var database
    let item: SetlistRow
    let displayNumber: Int
    var performers: [PerformerRow] = []
    /// 行の名義・ユニット名・全員か (決めるのはコア)。
    var meta: SetlistRowMetaRecord?
    var performerName: PerformerNameMode = .idolOnly
    var isCharacterLive = false
    var myPickIdolIds: Set<String> = []
    let showId: String
    /// 感想カードに焼く公演名と日付。
    var showName: String?
    var showDate: String?
    var likeEntry: SetlistLikeService.LikeEntry?
    var onToggleLike: ((SetlistLikeService.LikeResult) -> Void)?
    var brandHex: String?
    var navigate: ((DetailDestination) -> Void)?
    /// Good で未ログインだったとき、親にログインの案内を頼む (行ごとにシートを持たない)。
    var onRequireLogin: (() -> Void)?

    @State private var sheetDestination: DetailDestination?
    @State private var likeBusy = false
    @State private var showCommentShare = false

    private func go(_ dest: DetailDestination) {
        if let navigate { navigate(dest) } else { sheetDestination = dest }
    }

    private var performerLine: String {
        showPagePerformerLine(
            label: meta?.performerLabel,
            unitNames: meta?.unitNames ?? [],
            isFullCast: meta?.isFullCast ?? false,
            performerNames: performers.map { $0.displayName(performerName, isCharacterLive: isCharacterLive).joined }
        )
    }

    /// 担当がこの行で歌っているか (曲順を差し色にする)。
    private var hasMyPick: Bool {
        guard !myPickIdolIds.isEmpty else { return false }
        return performers.contains { $0.idolId.map { myPickIdolIds.contains($0) } ?? false }
    }

    private var artwork: AnyView {
        AnyView(
            ArtworkImageView(
                url: item.artworkUrl.flatMap(URL.init(string:)),
                size: 48,
                previewURL: item.previewUrl.flatMap(URL.init(string:)),
                songTitle: item.songTitle, songId: item.songId,
                seed: brandHex
            )
        )
    }

    var body: some View {
        ImasQuietSongRow(
            number: "\(displayNumber)",
            isPick: hasMyPick,
            artwork: artwork,
            title: item.songTitle,
            performers: performerLine,
            note: item.notes,
            likeCount: likeEntry?.likeCount ?? 0,
            isLiked: likeEntry?.hasUserLiked ?? false,
            likeBusy: likeBusy,
            onSelect: selectTitle,
            onLike: toggleLike
        )
        // 長押し → 感想カード (曲名 + コメントのシェア画像)。曲ごとに List の行が分かれているので、この曲のメニューになる。
        .contextMenu {
            Button { showCommentShare = true } label: {
                Label("感想カードを作る", systemImage: "square.and.arrow.up")
            }
        }
        .sheet(isPresented: $showCommentShare) {
            SetlistCommentComposeSheet(
                songTitle: item.songTitle,
                showName: showName,
                showDate: showDate,
                showId: showId,
                seed: brandHex,
                artworkUrl: item.artworkUrl
            )
        }
        .sheet(item: $sheetDestination) { dest in
            DetailSheetView(destination: dest)
                .environment(database)
        }
    }

    /// 曲名を押す → 曲の詳細。曲は id だけ持っているので取ってから進む。
    private func selectTitle() {
        Task {
            if let song = try? await AppContainer.shared.songReading.song(id: item.songId) {
                go(.song(song))
            }
        }
    }

    private func toggleLike() {
        guard !likeBusy else { return }
        let liked = likeEntry?.hasUserLiked ?? false
        // 未ログインは投票できない → 親にログインの案内を頼む (黙って失敗させない)。
        // bearerToken の事前チェックはしない (更新中の窓で nil になる瞬間があり、401 の自動更新を潰す)。
        guard AuthService.shared.isSignedIn else {
            onRequireLogin?(); return
        }
        likeBusy = true
        Task {
            defer { likeBusy = false }
            do {
                let result = liked
                    ? try await SetlistLikeService.shared.unlike(showId: showId, songId: item.songId)
                    : try await SetlistLikeService.shared.like(showId: showId, songId: item.songId)
                onToggleLike?(result)
            } catch LikeError.unauthorized {
                onRequireLogin?()
            } catch APIClientError.notAuthorized {
                onRequireLogin?()
            } catch {
                // それ以外 (通信など) は黙る。次に読んだとき正しい状態に戻る。
            }
        }
    }
}
