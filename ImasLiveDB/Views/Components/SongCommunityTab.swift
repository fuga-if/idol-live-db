import SwiftUI
import NukeUI

/// コミュニティタブが親に投げる要求。
///
/// タブ側は「ユーザーが何をしたがっているか」だけを伝え、どのシートをどう出すかは
/// 親 (`SongSheetContent`) が決める。タブが親の `@State` を直接書かないので、
/// タブ単体で完結して読める。
enum SongCommunityIntent {
    case addTag
    case createVideo
    case editVideo(SongVideo)
    case votePenlight
    /// タグを外す (自分が付けたタグのみ)。
    case removeTag(id: String)
    /// 付いているタグに自分も 1 票入れる (札を押したとき)。
    case voteTag(id: String)
}

/// 楽曲詳細のコミュニティタブ。タグ / 類似曲 / 参考動画 / ペンライト投票。
///
/// 表示データは `DetailSheetViewModel` を読むだけ (書かない)。
/// 画面遷移と、シート表示を伴う操作は閉包で親へ返す。
struct SongCommunityTab: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var scheme

    let song: Song
    /// 配色シード (ソロ曲は担当色、それ以外はブランド色)。
    let seed: String?
    let vm: DetailSheetViewModel
    let navigate: (DetailDestination) -> Void
    let onIntent: (SongCommunityIntent) -> Void

    /// 参考動画の小窓 (アプリで 1 つ。別の動画を押すと差し替わる)。
    private var pip: VideoPiP { VideoPiP.shared }

    private var permission: EditPermissionRules { EditPermission.rules }

    /// 自分の票を外す前の確かめ (誤タップで外れないように)。
    @State private var removingTag: SongTagEntry?

    var body: some View {
        VStack(spacing: DS.sp5) {
            PollAchievementBadges(entityId: song.id)
            ImasSignInPrompt(message: String(localized: L10n.Songs.communitySignIn))
            PollSubjectSection(subjects: [PollSubject(kind: .song, id: song.id)])
            ArticleReadingSection(targetType: "song", targetId: song.id, title: song.title, navigate: navigate)
            tags
            if !vm.similarTagSongs.isEmpty { similarByTags }
            videos
            penlight
        }
        .padding(.top, DS.sp4)
        .padding(.horizontal, DS.sp5)
        .confirmationDialog(String(localized: L10n.Songs.communityUnvoteConfirm(tag: removingTag?.name ?? "")),
                            isPresented: Binding(get: { removingTag != nil }, set: { if !$0 { removingTag = nil } }),
                            titleVisibility: .visible) {
            Button(String(localized: L10n.Songs.communityUnvote), role: .destructive) {
                if let tag = removingTag { onIntent(.removeTag(id: tag.id)) }
                removingTag = nil
            }
            Button(String(localized: L10n.Common.actionCancel), role: .cancel) { removingTag = nil }
        }
    }

    // MARK: - タグ

    @ViewBuilder
    private var tags: some View {
        VStack(alignment: .leading, spacing: DS.sp3) {
            header(title: String(localized: L10n.Songs.tag), actionLabel: String(localized: L10n.Songs.tag), systemImage: "plus") {
                AppAnalytics.tap("song_detail.tag_action")
                onIntent(.addTag)
            }
            if let tagData = vm.songTagData, !tagData.tags.isEmpty {
                let myTagIds = Set(tagData.myTagIds)
                ImasChipFlow {
                    ForEach(tagData.tags) { tag in
                        tagChip(tag, isMine: myTagIds.contains(tag.id))
                    }
                }
            } else {
                ImasEmptyState(systemImage: "tag", title: String(localized: L10n.Units.detailTagsEmptyTitle),
                               message: String(localized: L10n.Songs.communityTagsEmpty),
                               actionTitle: permission.showEditAffordance ? String(localized: L10n.Units.detailTagsActionAdd) : nil,
                               action: permission.showEditAffordance ? { onIntent(.addTag) } : nil,
                               seed: seed)
            }
        }
    }

    /// 札を押すと票の付け外し (付ける / 自分の票を外す。外すときは確かめる)。
    /// 右の ↗ はタグのページ (記事が先に開く) へ。Android の札と同じ動き。
    private func tagChip(_ tag: SongTagEntry, isMine: Bool) -> some View {
        HStack(spacing: 0) {
            Button {
                if isMine {
                    removingTag = tag
                } else {
                    AppAnalytics.tap("song_detail.tag_vote")
                    onIntent(.voteTag(id: tag.id))
                }
            } label: {
                // 何人がこのタグを付けたか (票数) を常に表示。
                ImasChip(text: "\(tag.name) \(tag.voteCount)",
                         style: isMine ? .selected : .themed,
                         seed: seed)
            }
            .buttonStyle(.plain)
            .accessibilityHint(isMine ? String(localized: L10n.Songs.communityUnvoteHintA11y) : String(localized: L10n.Songs.communityVoteHintA11y))
            Button {
                AppAnalytics.tap("song_detail.tag_article")
                navigate(.tagDetail(tag))
            } label: {
                Image(systemName: "arrow.up.right")
                    .font(.imasFootnote.weight(.semibold))
                    .foregroundStyle(DS.ink2)
                    .frame(width: 28, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: L10n.Songs.communityTagArticleA11y(tag: tag.name)))
        }
        .contextMenu {
            if isMine {
                Button(role: .destructive) {
                    onIntent(.removeTag(id: tag.id))
                } label: { Label(String(localized: L10n.Units.detailTagsActionRemove), systemImage: "tag.slash") }
            }
            Button { navigate(.tagDetail(tag)) } label: { Label(String(localized: L10n.Songs.communityTagArticle), systemImage: "text.book.closed") }
        }
    }

    /// この曲が好きな人にはこれもおすすめ — タグが似ている楽曲 (サーバ算出)。
    private var similarByTags: some View {
        VStack(alignment: .leading, spacing: DS.sp3) {
            VStack(alignment: .leading, spacing: DS.sp1) {
                ImasSectionHeader(String(localized: L10n.Songs.communitySimilarTitle), style: .large)
                Text(String(localized: L10n.Songs.communitySimilarCaption)).imasText(.note)
            }
            ImasCardList {
                ForEach(Array(vm.similarTagSongs.enumerated()), id: \.element.id) { idx, s in
                    if idx > 0 { ImasRowDivider(inset: DS.sp5 + 44) }
                    Button { navigate(.song(s)) } label: {
                        RelatedSongRow(song: s, seed: seed,
                                       badge: vm.similarSharedTags[s.id].map { String(localized: L10n.Units.detailSimilarSharedTags(count: $0)) })
                    }
                    .buttonStyle(.imasRow)
                }
            }
        }
    }

    // MARK: - 参考動画

    @ViewBuilder
    private var videos: some View {
        VStack(alignment: .leading, spacing: DS.sp3) {
            header(title: String(localized: L10n.Components.videoTitle), actionLabel: String(localized: L10n.Songs.videoAddShort), systemImage: "play.fill") {
                AppAnalytics.tap("song_detail.video_action")
                onIntent(.createVideo)
            }
            if vm.songVideos.isEmpty {
                ImasEmptyState(systemImage: "play.rectangle", title: String(localized: L10n.Songs.videoEmptyTitle),
                               message: String(localized: L10n.Songs.videoEmptyMessage),
                               actionTitle: permission.showEditAffordance ? String(localized: L10n.Songs.videoPostShort) : nil,
                               action: permission.showEditAffordance ? { onIntent(.createVideo) } : nil,
                               seed: seed)
            } else {
                // 動画 id とサムネイルはコア (`youtubeVideoRefs`) が一覧ぶん 1 回で返す。
                let refs = youtubeVideoRefs(urls: vm.songVideos.map(\.youtubeUrl))
                ImasCardList {
                    ForEach(Array(vm.songVideos.enumerated()), id: \.element.id) { idx, video in
                        if idx > 0 { ImasRowDivider(inset: DS.sp5) }
                        videoRow(video, ref: refs.indices.contains(idx) ? refs[idx] : nil)
                    }
                }
            }
        }
    }

    private func videoRow(_ video: SongVideo, ref: YouTubeVideoRef?) -> some View {
        let videoID = ref?.videoId
        return VStack(alignment: .leading, spacing: DS.sp3) {
            if let ref, videoID != nil, let url = URL.safeHTTP(string: video.youtubeUrl) {
                // サムネを押すと小窓 (アプリの中の PiP) で再生する。曲の画面を閉じても流れ続ける。
                // 公式 MV のように埋め込みを止めている動画は YouTube の仕様で再生できないので、
                // 分かった時点で「YouTube で開く」案内に替える。
                if pip.unplayableVideoIDs.contains(video.id) {
                    YouTubeUnplayableNotice { openURL(url) }
                        .imasVideoFrame()
                        .contextMenu { videoMenu(url) }
                } else {
                    Button {
                        AppAnalytics.tap("song_detail.video_play")
                        if let player = youtubeEmbedPlayer(url: video.youtubeUrl) {
                            pip.play(.init(videoID: video.id, title: video.videoTitle, url: url, player: player))
                        } else {
                            openURL(url)
                        }
                    } label: {
                        videoThumbnail(ref)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(String(localized: L10n.Songs.videoPlaySmallA11y(title: video.videoTitle ?? String(localized: L10n.Components.videoTitle))))
                    .contextMenu { videoMenu(url) }
                }
            }
            if let title = video.videoTitle {
                Text(title).imasText(.value)
            }
            if videoID == nil, let url = URL.safeHTTP(string: video.youtubeUrl) {
                // YouTube 以外 (または ID 解析不可) は従来どおり外部リンク。
                Link(destination: url) {
                    Label(video.youtubeUrl, systemImage: "play.rectangle.fill")
                        .imasText(.meta, color: DS.danger)
                        .lineLimit(1).truncationMode(.middle)
                }
            }
            if let note = video.note, !note.isEmpty {
                Text(note).imasText(.meta).imasSelectableText()
            }
            HStack(spacing: DS.sp3) {
                if let author = video.authorDisplayName {
                    Text(String(localized: L10n.Songs.videoAuthor(name: author))).imasText(.meta, color: DS.ink3)
                }
                Spacer(minLength: 4)
                if videoID != nil, let url = URL.safeHTTP(string: video.youtubeUrl) {
                    // その場で再生するようになったので、YouTube アプリで見たい人の口を残す。
                    Button { openURL(url) } label: {
                        Image(systemName: "arrow.up.right.square").imasText(.meta)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(String(localized: L10n.Components.videoOpenYoutube))
                }
                if permission.showEditAffordance {
                    Button { onIntent(.editVideo(video)) } label: {
                        Image(systemName: "pencil").imasText(.meta)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, DS.sp5).padding(.vertical, DS.Space.rowV)
    }

    /// サムネの長押し: YouTube アプリで開く・リンクをコピー。
    @ViewBuilder
    private func videoMenu(_ url: URL) -> some View {
        Button {
            AppAnalytics.tap("song_detail.video_open_youtube")
            openURL(url)
        } label: { Label(String(localized: L10n.Components.videoOpenYoutube), systemImage: "arrow.up.right.square") }
        Button {
            UIPasteboard.general.string = url.absoluteString
            // コピーは画面に変化が出ないので、触覚で「入った」ことを返す。
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            AppAnalytics.tap("song_detail.video_copy_link")
        } label: { Label(String(localized: L10n.Songs.videoCopyLink), systemImage: "doc.on.doc") }
    }

    private func videoThumbnail(_ ref: YouTubeVideoRef) -> some View {
        ImasVideoThumbnail(url: ref.thumbnailUrl.flatMap(URL.init(string:)),
                           fallbackURL: ref.fallbackThumbnailUrl.flatMap(URL.init(string:)))
    }

    // MARK: - ペンライト投票

    @ViewBuilder
    private var penlight: some View {
        VStack(alignment: .leading, spacing: DS.sp3) {
            header(title: String(localized: L10n.Songs.penlightTitle), actionLabel: String(localized: L10n.Songs.penlightVote), systemImage: "sparkles") {
                AppAnalytics.tap("song_detail.penlight_action")
                onIntent(.votePenlight)
            }
            if let votes = vm.penlightVotes, !votes.topColorSets.isEmpty {
                ImasCardList {
                    ForEach(Array(votes.topColorSets.enumerated()), id: \.element.id) { idx, set in
                        if idx > 0 { ImasRowDivider(inset: DS.sp5) }
                        penlightRow(set, myKey: votes.myColorSet?.key, total: max(votes.totalVotes, 1))
                    }
                }
                ImasNote(String(localized: L10n.Songs.penlightTotal(count: votes.totalVotes)))
            } else {
                ImasEmptyState(systemImage: "lightspectrum.horizontal", title: String(localized: L10n.Songs.penlightEmptyTitle),
                               message: String(localized: L10n.Songs.penlightEmptyMessage),
                               actionTitle: permission.showEditAffordance ? String(localized: L10n.Songs.penlightVoteColor) : nil,
                               action: permission.showEditAffordance ? { onIntent(.votePenlight) } : nil,
                               seed: seed)
            }
        }
    }

    private func penlightRow(_ set: PenlightColorSet, myKey: String?, total: Int) -> some View {
        let isMine = myKey == set.key
        return VStack(spacing: DS.Space.gap) {
            HStack(spacing: DS.sp3) {
                ImasPenlightColorBar(colors: set.colors.map(\.rawValue), height: 22)
                    .frame(maxWidth: 120)
                if isMine {
                    Text(String(localized: L10n.Songs.penlightMine)).font(.imasCaption.weight(.semibold)).foregroundStyle(DS.pick)
                }
                Spacer(minLength: 4)
                ImasMetric(value: "\(set.count)", unit: String(localized: L10n.Songs.penlightVotesUnit), size: .small)
            }
            ImasProportionLine(fraction: Double(set.count) / Double(total))
        }
        .padding(.horizontal, DS.sp5).padding(.vertical, DS.Space.rowVCompact)
    }

    /// セクション見出し + 文脈投稿導線 (＋タグ / ▶動画 / ✦投票)。
    private func header(title: String, actionLabel: String, systemImage: String, action: @escaping () -> Void) -> some View {
        ImasSectionHeader(
            title,
            actionTitle: permission.showEditAffordance ? actionLabel : nil,
            actionSystemImage: permission.showEditAffordance ? systemImage : nil,
            onAction: permission.showEditAffordance ? action : nil
        )
    }
}
