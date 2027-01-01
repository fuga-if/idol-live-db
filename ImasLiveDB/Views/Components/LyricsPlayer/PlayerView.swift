import SwiftUI

/// 再生画面 (全画面)。歌詞がある曲もない曲も、30 秒の試聴も、この 1 つで見せる。
///
/// 頭と下の操作は共通で、真ん中だけを 歌詞 / ジャケット / 次の曲 で切り替える。
/// 何を出すかの決まり (曲が替わったとき・切り替えを押したとき) はコアの `player_page`。
///
/// - 歌詞タブから開いたときは、その曲 (`opening`) を出して鳴らし始める。曲送りで替わったら付いていく。
/// - 再生中の欄から開いたときは、鳴っているものをそのまま出す。
///
/// ⚠️ 歌詞の本文にテキスト選択・コピー・共有の口を付けないこと (`SongLyricsTab` 冒頭)。
struct PlayerView: View {
    /// 歌詞タブから開いた曲と、その操作の繋ぎ。
    struct Opening {
        let entry: LyricsSession.Entry
        let playback: LyricsPlayback
    }

    /// 画面に出している曲。
    struct Item {
        let song: Song
        let seed: String?
        let artistLine: String?
        let artworkURL: URL?
        let lyrics: Lyrics?
        let cast: LyricPartCast
    }

    var opening: Opening? = nil
    /// みんなの「ここ好き」の人数 (付け外しの後にサーバが返した値)。歌詞タブと共有する。
    var likeCounts: Binding<[String: Int]>? = nil
    /// 時刻とパートの編集を開く (編集の画面は曲の詳細の歌詞タブが持つ)。
    let onEditTimings: (Song) -> Void
    /// 曲の詳細を開く。nil なら出さない (曲の詳細から開いているとき)。
    var onOpenSong: ((Song) -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var clock = PlayerClock()
    @State private var page: PlayerPage = .jacket
    /// 利用者がジャケットに切り替えた (歌詞がある曲に替わっても、ジャケットのままにする)。
    @State private var choseJacket = false
    /// 歌詞タブから開いた曲が鳴り始めた。ここから先は、鳴っている曲に付いていく。
    @State private var hasFollowed = false
    /// 鳴り終わった (手放した) 後も、最後の曲を出しておく。
    @State private var lastItem: Item?
    @State private var startFailed = false
    @State private var ownLikeCounts: [String: Int] = [:]
    @State private var likeToken = 0
    @State private var callPulse = 0
    /// コールのタイミングで震わせるか (端末の設定。既定はオン)。
    @AppStorage("lyrics.call_haptics") private var callHaptics = true
    @State private var showsAddToPlaylist = false
    @State private var showsKaraoke = false
    @State private var showsLyricSubmission = false
    @State private var showsSubmissionLogin = false
    /// 下へ引いている量 (畳む手前で画面ごと付いてくる)。
    @State private var pullOffset: CGFloat = 0

    private var player: MusicKitService { MusicKitService.shared }

    // MARK: - 何を出すか

    private var usesOpening: Bool {
        guard let opening else { return false }
        return !hasFollowed || player.nowPlayingSongId == opening.entry.song.id
    }

    /// 鳴っている曲。歌詞を預かっていればそれを、まだ・無い曲は曲の情報だけで組む。
    private var nowPlayingItem: Item? {
        guard let id = player.nowPlayingSongId else { return nil }
        if let entry = LyricsSession.shared.entry(forSongId: id) { return Self.item(entry) }
        guard let song = NowPlayingModel.shared.song, song.id == id else { return nil }
        let bar = NowPlayingModel.shared.bar
        return Item(song: song, seed: BrandColors.hex(for: song.brandId), artistLine: bar?.subtitle,
                    artworkURL: (bar?.artworkUrl ?? song.artworkUrl).flatMap(URL.init(string:)),
                    lyrics: nil, cast: .empty)
    }

    private static func item(_ entry: LyricsSession.Entry) -> Item {
        Item(song: entry.song, seed: entry.seed, artistLine: entry.artistLine, artworkURL: entry.artworkURL,
             lyrics: entry.lyrics.hasContent ? entry.lyrics : nil, cast: entry.cast)
    }

    private var item: Item? {
        if usesOpening, let opening { return Self.item(opening.entry) }
        return nowPlayingItem ?? lastItem
    }

    private var playback: LyricsPlayback {
        if usesOpening, let opening { return opening.playback }
        return .nowPlaying(startFull: { await replay() })
    }

    private var counts: Binding<[String: Int]> { usesOpening ? (likeCounts ?? $ownLikeCounts) : $ownLikeCounts }

    /// 真ん中を選び直す契機 (曲・歌詞の有無・試聴かどうか)。
    private struct PageKey: Equatable {
        let songId: String?
        let hasLyrics: Bool
        let isPreview: Bool
    }

    // MARK: - 画面

    var body: some View {
        let item = item
        let playback = playback
        let key = PageKey(songId: item?.song.id, hasLyrics: item?.lyrics != nil, isPreview: playback.isPreview)
        VStack(spacing: 0) {
            head(item, playback: playback)
                .modifier(PullsDownToDismiss(offset: $pullOffset) { dismiss() })
            if let item {
                center(item, playback: playback)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                foot(item, playback: playback)
                    .modifier(PullsDownToDismiss(offset: $pullOffset) { dismiss() })
            } else {
                Spacer(minLength: 0)
            }
        }
        .background(DS.bg.ignoresSafeArea())
        .offset(y: pullOffset)
        .imasTheme(seed: item?.seed)
        .onChange(of: key, initial: true) { old, new in
            if let now = nowPlayingItem { lastItem = now }
            // 曲が替わったら、くり返しと行の印を外す。
            if old.songId != new.songId { clock.reset() }
            page = playerPageForSong(hasLyrics: new.hasLyrics, isPreview: new.isPreview,
                                     current: page, choseJacket: choseJacket)
        }
        .onChange(of: player.playbackKey, initial: true) { _, _ in
            guard let opening, player.isFullPlayback, player.nowPlayingSongId == opening.entry.song.id else { return }
            hasFollowed = true
            LyricsSession.shared.register(opening.entry)
        }
        .task { await startIfNeeded() }
        // 開いたまま鳴らしてホームへ出たら、歌詞が小窓で浮かぶ。
        .onAppear { LyricsPictureInPicture.shared.setPlayerVisible(true) }
        .onDisappear { LyricsPictureInPicture.shared.setPlayerVisible(false) }
        .task(id: key) { await follow() }
        .sensoryFeedback(.impact(weight: .light), trigger: likeToken)
        .sensoryFeedback(.impact(weight: .heavy), trigger: callPulse)
        .sheet(isPresented: $showsAddToPlaylist) { if let item { AddToPlaylistSheet(song: item.song) } }
        .sheet(isPresented: $showsLyricSubmission) { if let item { LyricSubmissionSheet(song: item.song) } }
        .sheet(isPresented: $showsSubmissionLogin) {
            LoginToEditSheet(onSignedIn: { if EditPermission.canEdit { showsLyricSubmission = true } })
        }
        .fullScreenCover(isPresented: $showsKaraoke) {
            if let item, let lyrics = item.lyrics {
                KaraokeModeView(song: item.song, seed: item.seed, artistLine: item.artistLine,
                                artworkURL: item.artworkURL, lyrics: lyrics, cast: item.cast)
            }
        }
    }

    /// 頭。ジャケットの表示では、曲名とお気に入りが真ん中にあるので閉じるだけにする。
    private func head(_ item: Item?, playback: LyricsPlayback) -> some View {
        ImasPlayerHead(title: page == .jacket ? nil : item?.song.title, subtitle: item?.artistLine) {
            if let item {
                ImasArtwork(title: item.song.title, seed: item.seed, size: 44, imageURL: item.artworkURL)
                    // 小窓の元の層 (浮かぶときにジャケの所から縮む)。
                    .background { LyricsPiPSource() }
            }
        } trailing: {
            if let item, page != .jacket { PlayerFavoriteButton(song: item.song) }
            ImasIconButton(systemImage: "chevron.down", label: String(localized: L10n.Common.actionClose), style: .plain) { dismiss() }
        }
    }

    @ViewBuilder
    private func center(_ item: Item, playback: LyricsPlayback) -> some View {
        switch page {
        case .lyrics:
            if let lyrics = item.lyrics {
                PlayerLyricsPage(item: item, lyrics: lyrics, playback: playback, clock: clock, likeCounts: counts,
                                 startFailed: startFailed,
                                 onLike: { like($0, song: item.song) },
                                 onEditTimings: { onEditTimings(item.song) },
                                 onDismiss: { dismiss() })
                    .id(item.song.id)
            }
        case .jacket:
            PlayerJacketPage(item: item, clock: clock, lyricsState: lyricsState(item, playback: playback),
                             onOpenLyrics: { select(.lyrics) },
                             onSubmitLyrics: { submitLyrics() })
                .contentShape(Rectangle())
                .modifier(PullsDownToDismiss(offset: $pullOffset) { dismiss() })
        case .queue:
            PlayerQueuePage()
        }
    }

    private func foot(_ item: Item, playback: LyricsPlayback) -> some View {
        VStack(spacing: DS.sp4) {
            if page == .lyrics, let lyrics = item.lyrics, lyrics.hasTiming {
                PlayerSectionRow(song: item.song, lyrics: lyrics, clock: clock, playback: playback,
                                 onLike: { like($0, song: item.song) })
            }
            PlayerControls(item: item, clock: clock, playback: playback, likeCounts: counts.wrappedValue,
                           onPlay: { Task { await play(playback) } })
            switches(item, playback: playback)
        }
        .padding(.horizontal, DS.sp6)
        .padding(.top, DS.sp4)
        .padding(.bottom, DS.sp3)
    }

    // MARK: - 切り替え

    private func switches(_ item: Item, playback: LyricsPlayback) -> some View {
        let hasLyrics = item.lyrics != nil && !playback.isPreview
        let hasTiming = hasLyrics && (item.lyrics?.hasTiming ?? false)
        let pip = LyricsPictureInPicture.shared
        return HStack(alignment: .top, spacing: 0) {
            Button { select(.lyrics) } label: {
                ImasPlayerSwitch(systemImage: "quote.bubble", title: String(localized: L10n.Songs.playerPageLyrics), isOn: page == .lyrics)
            }
            .disabled(!hasLyrics)
            Button { select(.queue) } label: {
                ImasPlayerSwitch(systemImage: "list.bullet", title: String(localized: L10n.Songs.playerPageQueue),
                                 label: String(localized: L10n.Songs.queueTitle), isOn: page == .queue)
            }
            .disabled(!playback.isFullLoaded)
            Button {
                AppAnalytics.tap("karaoke.open_from_player")
                showsKaraoke = true
            } label: {
                ImasPlayerSwitch(systemImage: "music.mic", title: String(localized: L10n.Songs.lyricsTabKaraoke))
            }
            .disabled(!hasTiming)
            Button { pip.toggle() } label: {
                ImasPlayerSwitch(systemImage: pip.isActive ? "pip.exit" : "pip.enter",
                                 title: String(localized: L10n.Songs.playerPagePip),
                                 label: pip.isActive ? String(localized: L10n.Songs.playerPipStop) : String(localized: L10n.Songs.playerPipStart),
                                 isOn: pip.isActive)
            }
            .disabled(!(hasTiming && playback.isFullLoaded && LyricsPictureInPicture.isSupported))
            Menu { moreMenu(item) } label: {
                ImasPlayerSwitch(systemImage: "ellipsis", title: String(localized: L10n.Songs.playerPageMore))
            }
        }
        .buttonStyle(.imasPress)
    }

    @ViewBuilder
    private func moreMenu(_ item: Item) -> some View {
        Button {
            AppAnalytics.tap("lyrics_player.add_to_playlist")
            showsAddToPlaylist = true
        } label: { Label(String(localized: L10n.Songs.playerAddToPlaylist), systemImage: "text.badge.plus") }
        if let lyrics = item.lyrics {
            if lyrics.hasCalls {
                Toggle(isOn: $callHaptics) {
                    Label(String(localized: L10n.Songs.playerHaptics), systemImage: "iphone.radiowaves.left.and.right")
                }
            }
            if AuthService.shared.isSignedIn {
                Button { onEditTimings(item.song) } label: {
                    Label(String(localized: L10n.Songs.timingEditMenu), systemImage: "metronome")
                }
            }
        }
        if let onOpenSong {
            Button { onOpenSong(item.song) } label: {
                Label(String(localized: L10n.Songs.playerOpenSong), systemImage: "info.circle")
            }
        }
    }

    private func select(_ tapped: PlayerPage) {
        AppAnalytics.tap(tapped == .queue ? "lyrics_player.open_queue" : "lyrics_player.page_lyrics")
        let next = playerPageAfterTap(current: page, tapped: tapped)
        choseJacket = next == .jacket
        withAnimation(.easeOut(duration: 0.2)) { page = next }
    }

    // MARK: - 歌詞が無いとき

    private func lyricsState(_ item: Item, playback: LyricsPlayback) -> PlayerJacketPage.LyricsState {
        if let lyrics = item.lyrics { return .ready(lyrics) }
        // 試聴と、歌詞を閉じているビルドでは何も言わない。
        guard !playback.isPreview, LyricsFeature.isAvailable else { return .unknown }
        guard AuthService.shared.isSignedIn else { return .needsSignIn }
        let session = LyricsSession.shared
        let isAbsent = session.absentSongId == item.song.id
            || session.entry(forSongId: item.song.id)?.lyrics.hasContent == false
        guard isAbsent else { return .unknown }
        let canSubmit = LyricsFeature.acceptsSubmissions
            && lyricSubmissionAllowed(brandId: item.song.brandId ?? "", songType: item.song.songType,
                                      singerLabel: item.song.singerLabel)
        return .absent(canSubmit: canSubmit)
    }

    private func submitLyrics() {
        AppAnalytics.tap("player.submit_lyrics")
        if EditPermission.canEdit { showsLyricSubmission = true } else { showsSubmissionLogin = true }
    }

    // MARK: - 再生

    /// 歌詞タブから開いたとき、この曲がフル尺で鳴っていなければ鳴らす (再生画面を開く = 聴く)。
    private func startIfNeeded() async {
        guard let opening, !opening.playback.isFullLoaded else { return }
        startFailed = !(await opening.playback.startFull())
    }

    private func play(_ playback: LyricsPlayback) async {
        if playback.isFullLoaded || playback.isPreview {
            playback.togglePlay()
        } else {
            startFailed = !(await playback.startFull())
        }
    }

    /// 鳴り終わって手放した曲を、もう一度鳴らす。フル尺で鳴らせなければ試聴。
    private func replay() async -> Bool {
        guard let song = item?.song else { return false }
        if player.nowPlayingSongId == song.id {
            player.resume()
            return true
        }
        let info = await player.fetchSongInfo(appleMusicId: song.appleMusicId)
        await player.toggleSong(songId: song.id, appleMusicId: song.appleMusicId, previewURL: info?.previewURL)
        return player.nowPlayingSongId == song.id
    }

    /// 再生位置を周期で読み、今の行・コール・区切りを決める。
    private func follow() async {
        while !Task.isCancelled {
            let playback = playback
            let wasCall = clock.activeCallIndex
            clock.tick(positionMs: playback.positionMs(), durationMs: playback.durationMs(),
                       lyrics: playback.isPreview ? nil : item?.lyrics, seek: playback.seek)
            // コール練習: 次のコールに入った瞬間だけ震わせる (コールが切れたときは震わせない)。
            if let call = clock.activeCallIndex, call != wasCall, callHaptics, player.isPlaying { callPulse += 1 }
            try? await Task.sleep(for: .milliseconds(150))
        }
    }

    private func like(_ line: LyricLine, song: Song) {
        likeToken += 1
        let counts = counts
        Task {
            if let count = await LyricLikeAction.toggle(songId: song.id, lineId: line.id) {
                counts.wrappedValue[line.id] = count
            }
        }
    }
}

/// 再生画面のお気に入り。
struct PlayerFavoriteButton: View {
    let song: Song
    @State private var version = 0

    var body: some View {
        let _ = version
        let isOn = UserMarkService.shared.bool(.favorite, entity: .song, id: song.id)
        ImasMarkButton(kind: .favorite, isOn: isOn) {
            AppAnalytics.tap("player.toggle_favorite")
            do {
                try UserMarkService.shared.toggle(.favorite, entity: .song, id: song.id)
                version += 1
            } catch {
                LocalWriteFailure.report(error, action: String(localized: L10n.Songs.writeFavorite))
            }
        }
    }
}

// MARK: - 閉じる指の動き

/// 指でスクロールしている間と離して数秒は、歌詞の追従で引き戻さない (iOS 18 から)。
struct PausesLyricsFollow: ViewModifier {
    @Binding var until: Date

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.onScrollPhaseChange { _, phase in
                if phase == .interacting || phase == .decelerating {
                    until = Date().addingTimeInterval(4)
                }
            }
        } else {
            content
        }
    }
}

/// 画面を下へスワイプして畳む (頭と下の操作の上で)。指に付いて下がり、引き切るか勢いよく払うと閉じる。
/// 横の動きが勝つとき (つまみを横になぞる等) は取らない。
struct PullsDownToDismiss: ViewModifier {
    @Binding var offset: CGFloat
    let onDismiss: () -> Void

    func body(content: Content) -> some View {
        content.simultaneousGesture(
            DragGesture(minimumDistance: 24)
                .onChanged { value in
                    guard value.translation.height > 0,
                          value.translation.height > abs(value.translation.width) * 1.5 else { return }
                    offset = value.translation.height
                }
                .onEnded { value in
                    if offset > 140 || (offset > 40 && value.predictedEndTranslation.height > 360) {
                        onDismiss()
                    } else {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { offset = 0 }
                    }
                }
        )
    }
}

/// 歌詞を一番上からさらに引き下げたら畳む (Apple Music と同じ)。iOS 18 未満は何もしない。
struct OverscrollDismiss: ViewModifier {
    let onDismiss: () -> Void
    @State private var isInteracting = false
    @State private var fired = false

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content
                .onScrollPhaseChange { _, phase in
                    isInteracting = phase == .interacting
                    if phase == .idle { fired = false }
                }
                .onScrollGeometryChange(for: CGFloat.self) { geo in
                    geo.contentOffset.y + geo.contentInsets.top
                } action: { _, pulled in
                    guard isInteracting, !fired, pulled < -120 else { return }
                    fired = true
                    onDismiss()
                }
        } else {
            content
        }
    }
}
