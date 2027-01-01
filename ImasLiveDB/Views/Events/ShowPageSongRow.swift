import SwiftUI

/// 公演の画面のセトリの 1 行 (読むだけ): 曲順・ジャケット・曲名・歌唱者・Good の数。
///
/// 記録のためのボタンや印は置かない (自分の記録は「参加レポ」のタブ)。歌唱者の 1 行の組み方は
/// コア (`showPagePerformerLine`)。見た目は `ImasQuietSongRow`。
///
/// 詳細表示 (`isDetailed`) は同じ行に 3 つ足す: 曲名の右の添え書き・歌唱者の末尾の `・オリメン` (薄い文字)・
/// 3 行目の印 (`初披露` `初回収` `7か月ぶり`。何を言うかはコア `SetlistRowMetaRecord.rowMarks`)。
/// 回数などの細かい情報は、行を押して開く 1 曲ずつ振り返る画面にある。
struct ShowPageSongRow: View {
    @Environment(AppDatabase.self) private var database
    let item: SetlistRow
    let displayNumber: Int
    var performers: [PerformerRow] = []
    /// 行の名義・ユニット名・全員か (決めるのはコア)。
    var meta: SetlistRowMetaRecord?
    /// 詳細表示の行か。
    var isDetailed = false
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
    /// 行を押したとき (1 曲ずつ振り返る画面をこの曲から開く)。無ければ曲の詳細へ進む。
    var onOpen: (() -> Void)?
    /// Good を出すか。
    var showsLike = true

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

    /// 3 行目の印。初披露・初回収は強く、ほかは薄く (強さの軸はコアの `tone`)。
    private var marks: [ImasQuietSongRow.Mark] {
        (meta?.rowMarks ?? []).map {
            ImasQuietSongRow.Mark(text: $0.text, isStrong: $0.tone == .debut || $0.tone == .mine)
        }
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
            titleNote: isDetailed ? item.notes : nil,
            performers: performerLine,
            note: isDetailed ? meta?.lineup?.label : item.notes,
            marks: isDetailed ? marks : [],
            isDetailed: isDetailed,
            likeCount: likeEntry?.likeCount ?? 0,
            isLiked: likeEntry?.hasUserLiked ?? false,
            likeBusy: likeBusy,
            showsLike: showsLike,
            onSelect: selectTitle,
            onLike: toggleLike
        )
        // 長押し → 感想カード (曲名 + コメントのシェア画像)。曲ごとに List の行が分かれているので、この曲のメニューになる。
        .contextMenu {
            Button { showCommentShare = true } label: {
                Label(String(localized: L10n.Events.setlistMakeCard), systemImage: "square.and.arrow.up")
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

    /// 行を押す → 1 曲ずつ振り返る画面 (親が開く)。開く先が無いときは曲の詳細。
    private func selectTitle() {
        if let onOpen { onOpen(); return }
        Task {
            if let song = try? await AppContainer.shared.songReading.song(id: item.songId) {
                go(.song(song))
            }
        }
    }

    private func toggleLike() {
        guard !likeBusy else { return }
        let liked = likeEntry?.hasUserLiked ?? false
        likeBusy = true
        Task {
            defer { likeBusy = false }
            switch await ShowPageLike.toggle(showId: showId, songId: item.songId, liked: liked) {
            case .done(let result): onToggleLike?(result)
            // 未ログインは投票できない → 親にログインの案内を頼む (黙って失敗させない)。
            case .needsLogin: onRequireLogin?()
            case .failed: break
            }
        }
    }
}
