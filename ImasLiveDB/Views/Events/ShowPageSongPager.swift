import SwiftUI

/// 1 曲ずつ振り返る画面を開く要求 (`fullScreenCover(item:)` 用)。押すたびに新しい id。
struct ShowSongPagerRequest: Identifiable {
    let id = UUID()
}

/// セトリの 1 曲を全画面に広げ、横にめくって 1 曲ずつ振り返る画面。
///
/// 公演の画面のセットリストで「1曲ずつ見る」か曲の行を押すと開く。この公演での披露・回収の回数、
/// 歌った人、Good、折った本数を 1 画面に出す。言葉と「披露」「回収」の段はコア
/// (`songPagerTexts` / `SetlistRowMetaRecord.recap`)、見た目は `ImasQuietSongPage`。
struct ShowPageSongPager: View {
    @Environment(AppDatabase.self) private var database
    @Environment(\.dismiss) private var dismiss

    let show: Show
    let items: [SetlistRow]
    let model: SetlistViewModel
    /// いま見ている曲 (行の並びの添字)。親が、閉じたときに戻る行を知るために持つ。
    @Binding var index: Int
    var performerName: PerformerNameMode = .idolOnly
    var myPickIdolIds: Set<String> = []
    /// 曲ごとのジャケットの地の色 (画像が無いとき)。
    let brandHex: (SetlistRow) -> String?

    @State private var likeBusy: Set<String> = []
    @State private var songDestination: DetailDestination?
    @State private var showLogin = false
    @State private var glowstickEdit: GlowstickEditTarget?
    @State private var pendingGlowsticks: (itemId: String, counts: [String: Int])?

    private let texts = songPagerTexts()

    /// 折った本数を残せるか (見た記録があり、始まった公演)。参加レポの「折ったサイリウム」と同じ条件。
    private var recordsGlowsticks: Bool {
        guard show.date <= JSTDay.today() else { return false }
        return seenKind(
            attendanceText: UserMarkService.shared.attendanceText(entity: .show, id: show.id),
            watched: UserMarkService.shared.bool(.watched, entity: .show, id: show.id)) != nil
    }

    private var safeIndex: Int { min(max(index, 0), max(items.count - 1, 0)) }

    var body: some View {
        VStack(spacing: 0) {
            ImasQuietSongBar(
                back: texts.back,
                counter: songPagerCounter(index: UInt32(safeIndex), total: UInt32(items.count)),
                onBack: { dismiss() }
            )
            GeometryReader { geo in
                TabView(selection: $index) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { offset, item in
                        ScrollView {
                            page(item: item, offset: offset, pageWidth: geo.size.width)
                                .frame(minHeight: geo.size.height, alignment: .top)
                        }
                        .scrollBounceBehavior(.basedOnSize)
                        .tag(offset)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            }
        }
        .background(DS.bg.ignoresSafeArea())
        .sheet(item: $songDestination) { dest in
            DetailSheetView(destination: dest)
                .environment(database)
        }
        .sheet(isPresented: $showLogin) { LoginToEditSheet() }
        .sheet(item: $glowstickEdit, onDismiss: applyPendingGlowsticks) { target in
            GlowstickEditSheet(target: target) { changed in
                pendingGlowsticks = (target.setlistItemId, changed)
            }
        }
        .trackScreen("show_page.song_pager")
    }

    // MARK: - 1 曲

    private func page(item: SetlistRow, offset: Int, pageWidth: CGFloat) -> some View {
        let meta = model.rowMetaByItemId[item.id]
        let performers = model.performersByItemId[item.id] ?? []
        let isFullCast = meta?.isFullCast ?? false
        let like = model.likesBySongId[item.songId]
        let previewURL = item.previewUrl.flatMap(URL.init(string:))
        let hasMyPick = performers.contains { $0.idolId.map { myPickIdolIds.contains($0) } ?? false }
        // 全員で歌う行と、歌った人が分からない行は 1 行で出す (1 人ずつ並べない)。
        let listsSingers = !isFullCast && !performers.isEmpty
        return ImasQuietSongPage(
            artwork: AnyView(
                ArtworkImageView(
                    url: item.artworkUrl.flatMap(URL.init(string:)),
                    size: ImasQuietSong.artworkSide(pageWidth: pageWidth),
                    songTitle: item.songTitle, songId: item.songId,
                    seed: brandHex(item)
                )
            ),
            section: meta?.sectionHeading ?? "",
            title: item.songTitle,
            titleNote: item.notes,
            pickLine: hasMyPick ? texts.pick : nil,
            unitLine: songUnitLine(
                unitNames: meta?.unitNames ?? [], isFullCast: isFullCast, lineupLabel: meta?.lineup?.label),
            singers: listsSingers ? performers.map(singer) : [],
            singersLine: listsSingers ? nil : showPagePerformerLine(
                label: meta?.performerLabel, unitNames: [], isFullCast: isFullCast,
                performerNames: performers.map { $0.displayName(performerName, isCharacterLive: show.isCharacterLive).joined }),
            facts: (meta?.recap ?? []).map(Self.fact),
            previewTitle: previewURL == nil ? nil : texts.preview,
            isPreviewing: MusicKitService.shared.isPlaying(songId: item.songId),
            onPreview: {
                if let previewURL { MusicKitService.shared.togglePreview(url: previewURL, songId: item.songId) }
            },
            likeCount: like?.likeCount ?? 0,
            isLiked: like?.hasUserLiked ?? false,
            likeBusy: likeBusy.contains(item.songId),
            onLike: { toggleLike(item) },
            glowstick: recordsGlowsticks && item.isSung ? glowstick(item) : nil,
            songPageTitle: texts.songPage,
            onSongPage: { openSong(item) },
            previous: neighbor(offset - 1, caption: texts.previous),
            next: neighbor(offset + 1, caption: texts.next)
        )
    }

    private static func fact(_ line: SongRecapLine) -> ImasQuietSongPage.Fact {
        let emphasis: ImasQuietSongPage.Fact.Emphasis = switch line.tone {
        case .debut, .mine: .strong
        case .missing, .detail: .muted
        case .value: .normal
        }
        return ImasQuietSongPage.Fact(label: line.label, value: line.value, emphasis: emphasis, since: line.since)
    }

    /// 歌った人 1 人。アイコンは設定した写真、無ければ判子 (アイコンを消さない)。
    private func singer(_ row: PerformerRow) -> ImasQuietSongPage.Singer {
        let idol = row.idolId.flatMap { model.idolsById[$0] }
        let name = row.displayName(performerName, isCharacterLive: show.isCharacterLive).joined
        return ImasQuietSongPage.Singer(
            id: row.id,
            name: name,
            avatar: AnyView(
                ImasAvatar(
                    label: idol?.shortName ?? String(name.prefix(1)),
                    seed: row.idolColor,
                    size: 20,
                    imageURL: row.idolId.flatMap { CustomImageService.shared.imageURL(for: $0) },
                    reservesPickRing: false
                )
            )
        )
    }

    private func neighbor(_ offset: Int, caption: String) -> ImasQuietSongPage.Neighbor? {
        guard items.indices.contains(offset) else { return nil }
        return ImasQuietSongPage.Neighbor(caption: caption, title: items[offset].songTitle) {
            AppAnalytics.tap("show_page.song_pager.neighbor")
            withAnimation { index = offset }
        }
    }

    // MARK: - 操作

    private func openSong(_ item: SetlistRow) {
        Task {
            if let song = try? await AppContainer.shared.songReading.song(id: item.songId) {
                songDestination = .song(song)
            }
        }
    }

    private func toggleLike(_ item: SetlistRow) {
        guard !likeBusy.contains(item.songId) else { return }
        let liked = model.likesBySongId[item.songId]?.hasUserLiked ?? false
        likeBusy.insert(item.songId)
        Task {
            defer { likeBusy.remove(item.songId) }
            switch await ShowPageLike.toggle(showId: show.id, songId: item.songId, liked: liked) {
            case .done(let result):
                model.setLike(songId: item.songId, likeCount: result.likeCount, hasUserLiked: result.liked)
            case .needsLogin:
                showLogin = true
            case .failed:
                break
            }
        }
    }

    /// 折った本数。押すと「押して足す色」(UO) を 1 本足す。減らす・消す・色ごとに直すは長押しのメニュー。
    private func glowstick(_ item: SetlistRow) -> ImasQuietSongPage.Glowstick {
        let counts = UserMarkService.shared.glowstickCounts(setlistItemId: item.id)
        let total = counts.reduce(0) { $0 + Int($1.count) }
        let quick = ShowGlowstick.quickKind
        let quickCount = counts.first { $0.kind.key == quick?.key }.map { Int($0.count) } ?? 0
        let edit = { glowstickEdit = GlowstickEditTarget(setlistItemId: item.id, songTitle: item.songTitle) }
        return ImasQuietSongPage.Glowstick(
            count: total,
            accessibilityLabel: glowstickHeading(),
            onAdd: {
                guard let quick, quickCount < ShowGlowstick.maxPerKind else { return }
                try? UserMarkService.shared.addGlowstick(setlistItemId: item.id, kind: quick.key, delta: 1)
            },
            lessTitle: texts.glowstickLess,
            onLess: {
                // 押して足す色が無く別の色だけなら、色ごとのシートで直す。
                guard let quick, quickCount > 0 else { edit(); return }
                try? UserMarkService.shared.addGlowstick(setlistItemId: item.id, kind: quick.key, delta: -1)
            },
            clearTitle: texts.glowstickClear,
            onClear: {
                for count in counts where count.count > 0 {
                    try? UserMarkService.shared.setGlowstick(setlistItemId: item.id, kind: count.kind.key, count: 0)
                }
            },
            editTitle: texts.glowstickEdit,
            onEdit: edit
        )
    }

    private func applyPendingGlowsticks() {
        guard let pending = pendingGlowsticks else { return }
        pendingGlowsticks = nil
        for (kind, count) in pending.counts {
            try? UserMarkService.shared.setGlowstick(
                setlistItemId: pending.itemId, kind: kind, count: UInt32(max(0, count)))
        }
    }
}

/// 折った本数を 1 押しで足す色と、1 色の上限 (どちらもコア)。
enum ShowGlowstick {
    static let quickKind: GlowstickKind? = {
        let key = glowstickQuickKind()
        return glowstickKinds().first { $0.key == key }
    }()
    static let maxPerKind = Int(glowstickMaxPerKind())
}

/// セトリの曲の Good を付ける・外す (行と、1 曲ずつ振り返る画面で同じ扱いにする)。
@MainActor
enum ShowPageLike {
    enum Outcome {
        case done(SetlistLikeService.LikeResult)
        /// 未ログイン。呼んだ側がログインの案内を出す (黙って失敗させない)。
        case needsLogin
        /// 通信など。黙る (次に読んだとき正しい状態に戻る)。
        case failed
    }

    static func toggle(showId: String, songId: String, liked: Bool) async -> Outcome {
        // bearerToken の事前チェックはしない (更新中の窓で nil になる瞬間があり、401 の自動更新を潰す)。
        guard AuthService.shared.isSignedIn else { return .needsLogin }
        do {
            let result = liked
                ? try await SetlistLikeService.shared.unlike(showId: showId, songId: songId)
                : try await SetlistLikeService.shared.like(showId: showId, songId: songId)
            return .done(result)
        } catch LikeError.unauthorized {
            return .needsLogin
        } catch APIClientError.notAuthorized {
            return .needsLogin
        } catch {
            return .failed
        }
    }
}
