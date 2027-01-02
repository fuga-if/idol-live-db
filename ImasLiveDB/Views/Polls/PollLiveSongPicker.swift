import SwiftUI

// =============================================================================
// 披露 (公演 × 曲) を、ライブ → セトリの順に選ぶ (docs/POLLS-V2.md「披露をライブから選ぶ」)
//
// PollLiveSongPicker   投票の選ぶ画面。「ライブから｜曲から」を上で切り替える。
// PollLiveSetlistView  ライブ 1 本のセトリから投票する。公演は上で切り替え、続けて入れられる。
// PollShowsPickerView  お題を作る画面で、候補の公演を選ぶ。ライブまるごとか公演ごと。
// PollLiveSongsEditor  選んだライブから曲を外す (戻す)。
//
// 選べるライブ・公演の名前・曲の並びは共有コア (`PollLiveReading`) が決める。
// =============================================================================

extension PollLive: Identifiable {
    public var id: String { event.id }

    /// 「2公演 · 59曲」。
    var countLabel: String {
        "\(String(localized: L10n.Polls.liveShowCount(count: shows.count))) · \(String(localized: L10n.Polls.liveSongCount(count: Int(songCount))))"
    }

    /// 「DAY1・DAY2 · 59曲」(候補の公演のカード)。
    var showsLabel: String {
        "\(shows.map(\.label).joined(separator: "・")) · \(String(localized: L10n.Polls.liveSongCount(count: Int(songCount))))"
    }
}

extension PollDetail {
    /// 候補を公演で決めたか (平均して 1 公演 2 曲以上、規則はコア)。1 曲を公演ごとに比べるお題は今までの一覧のまま。
    var isGroupedByShow: Bool {
        poll.targetType == .performance && poll.scope == .manual && pollGroupsByShow(entityIds: entries.map(\.entityId))
    }

    /// ランキングに出す候補。公演で決めたお題は候補が多いので、票の入ったもの (伏せているときは自分の票) だけ。
    /// `unplaced` は「候補の公演」に出せなかった候補 (端末のマスタに公演がまだ無いなど)。投票できるよう必ず並べる。
    func rankedEntries(unplaced: Set<String> = []) -> [PollEntry] {
        guard isGroupedByShow else { return entries }
        return entries.filter { (isVotesHidden ? $0.hasUserVoted : $0.voteCount > 0) || unplaced.contains($0.entityId) }
    }
}

/// 選べるライブの一覧。参加したライブを先頭に、その下にすべて (新しい順)。名前・会場で絞る。
struct PollLiveList<Row: View>: View {
    var restrictedBrandIds: Set<String>? = nil
    @ViewBuilder let row: (PollLive) -> Row

    @State private var lives: [PollLive] = []
    @State private var attendedShowIds: Set<String> = []
    @State private var catalog: TextSearchCatalog?
    @State private var query = ""
    @State private var isLoading = true

    var body: some View {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        let shown = trimmed.isEmpty ? lives : (catalog?.filter(lives, needle: trimmed) ?? lives)
        let attended = shown.filter { $0.shows.contains { attendedShowIds.contains($0.showId) } }
        Group {
            if isLoading {
                ImasLoadingState()
            } else if shown.isEmpty {
                ImasEmptyState(.noResults, title: String(localized: L10n.Polls.liveNoResults))
            } else {
                List {
                    if !attended.isEmpty {
                        ImasListSection(String(localized: L10n.Polls.liveAttendedEvents), count: "\(attended.count)") {
                            ForEach(attended) { row($0) }
                        }
                    }
                    ImasListSection(String(localized: L10n.Polls.liveAllEvents), count: "\(shown.count)") {
                        ForEach(shown) { row($0) }
                    }
                }
                .imasList()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .searchable(text: $query, prompt: String(localized: L10n.Polls.livePickPrompt))
        .task {
            guard lives.isEmpty else { return }
            attendedShowIds = Set(UserMarkService.shared.allMarked(kind: .attended, entity: .show))
            lives = (try? await AppContainer.shared.pollLiveReading.pollLives(brandIds: restrictedBrandIds)) ?? []
            catalog = TextSearchCatalog(fieldsPerItem: lives.map(\.searchFields))
            isLoading = false
        }
    }
}

/// 披露の投票の選ぶ画面 (シート)。ライブを押すと、そのセトリへ進む。
struct PollLiveSongPicker: View {
    let vm: PollDetailViewModel
    /// ブランド限定のお題のときの許可ブランド (nil なら全部)。
    var restrictedBrandIds: Set<String>? = nil
    /// 「曲から」で曲を決めた (このあと、その曲の披露を選ぶ画面が開く)。
    let onPickSong: (Song) -> Void

    @Environment(\.dismiss) private var dismiss
    /// 0 = ライブから、1 = 曲から。
    @State private var way = 0
    @State private var opened: PollLive?

    var body: some View {
        if way == 0 {
            NavigationStack {
                PollLiveList(restrictedBrandIds: restrictedBrandIds) { live in
                    ImasEventPickCard(title: eventDisplayName(live.event.name), brandId: live.event.brandId,
                                      banner: EventBannerService.shared.bannerURL(for: live.event.id),
                                      period: live.dateRange, detail: live.countLabel) {
                        AppAnalytics.tap("poll_live_song_picker.open_live")
                        opened = live
                    }
                }
                .safeAreaInset(edge: .top, spacing: 0) { ways }
                .background(DS.bg)
                .navigationTitle(String(localized: L10n.Polls.livePickTitle))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        ImasToolbarButton(systemImage: "xmark", label: String(localized: L10n.Common.actionClose)) { dismiss() }
                    }
                }
                .navigationDestination(item: $opened) { live in
                    PollLiveSetlistView(live: live, vm: vm, canVote: true)
                }
                .trackScreen("poll_live_song_picker")
            }
        } else {
            SongSearchPickerView(restrictedBrandIds: restrictedBrandIds, header: AnyView(ways)) { songs in
                if let song = songs.first { onPickSong(song) }
            }
        }
    }

    private var ways: some View {
        ImasSegmented(labels: [String(localized: L10n.Polls.liveFromLive), String(localized: L10n.Polls.liveFromSong)], selection: $way)
            .padding(.horizontal, DS.Space.screen)
            .padding(.vertical, DS.Space.gapTight)
            .background(DS.bg)
    }
}

/// ライブ 1 本のセトリから投票する。票を入れても閉じない (1 つのお題に続けて入れられる)。
/// 渡した公演と曲だけを出すので、候補を公演で決めたお題では候補に無い DAY は出ない。
struct PollLiveSetlistView: View {
    let live: PollLive
    let vm: PollDetailViewModel
    /// 投票できるか (開催中でログイン済み)。できないときは曲だけを見せる。
    let canVote: Bool

    @State private var showId = ""
    @State private var songs: [PollLiveSong] = []
    @State private var votingEntityId: String?
    /// はじめての投票で 1 度だけ聞くシート。閉じたら `pendingVote` を続ける。
    @State private var showsVotePrompt = false
    @State private var pendingVote: (() -> Void)?

    private var votedIds: Set<String> { Set(vm.detail?.entries.filter(\.hasUserVoted).map(\.entityId) ?? []) }

    var body: some View {
        let voted = votedIds
        let rows = pollLiveRows(songs, of: live, showId: showId)
        List {
            ForEach(Array(rows.enumerated()), id: \.element.entityId) { index, song in
                PollLiveSongRow(song: song, trailing: canVote ? .custom(AnyView(voteButton(song, voted: voted.contains(song.entityId)))) : .none)
                    .imasStubListRow(index: index, count: rows.count)
            }
        }
        .imasList()
        .safeAreaInset(edge: .top, spacing: 0) { PollLiveDays(live: live, selection: $showId) }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if canVote, let tray = vm.tray {
                ImasVoteTray(total: Int(tray.total), used: Int(tray.used), remainingLabel: tray.remainingLabel,
                             isBusy: vm.isVoting, message: vm.errorMessage)
            }
        }
        .background(DS.bg)
        .navigationTitle(eventDisplayName(live.event.name))
        .navigationBarTitleDisplayMode(.inline)
        .task(id: live.id) {
            if showId.isEmpty { showId = pollLiveInitialShow(live) }
            songs = (try? await AppContainer.shared.pollLiveReading.songs(entityIds: live.shows.flatMap(\.entityIds))) ?? []
        }
        .sheet(isPresented: $showsVotePrompt, onDismiss: {
            let next = pendingVote
            pendingVote = nil
            next?()
        }) {
            VoterAttributesPromptSheet {}
        }
        .trackScreen("poll_live_setlist")
    }

    private func voteButton(_ song: PollLiveSong, voted: Bool) -> some View {
        ImasButton(title: voted ? String(localized: L10n.Polls.voteDone) : String(localized: L10n.Polls.voteAction),
                   systemImage: voted ? "checkmark" : nil, role: voted ? .primary : .secondary, size: .small,
                   isLoading: votingEntityId == song.entityId) {
            toggle(song.entityId, voted: voted)
        }
        .disabled((!voted && vm.remaining <= 0) || (vm.isVoting && votingEntityId != song.entityId))
        .accessibilityLabel("\(song.title)、\(voted ? String(localized: L10n.Polls.voteUndo) : String(localized: L10n.Polls.voteNoun))")
    }

    private func toggle(_ entityId: String, voted: Bool) {
        guard !vm.isVoting else { return }
        AppAnalytics.tap(voted ? "poll_live_setlist.unvote" : "poll_live_setlist.vote")
        let send = {
            votingEntityId = entityId
            Task {
                if voted { await vm.unvote(entityId: entityId) } else { await vm.vote(entityId: entityId) }
                votingEntityId = nil
            }
        }
        guard !voted else { _ = send(); return }
        // はじめての投票で 1 度だけ属性を聞いてから続ける (`PollDetailView.guarded` と同じ)。
        Task {
            await VoterAttributesStore.shared.ensureLoaded()
            if VoterAttributesStore.shared.needsFirstPrompt {
                pendingVote = { _ = send() }
                showsVotePrompt = true
            } else {
                _ = send()
            }
        }
    }
}

/// 候補の公演を選ぶ (お題を作る画面のシート)。ライブを押すとまるごと、下の行で公演ごとに選ぶ。
struct PollShowsPickerView: View {
    /// いまの候補 (`show_id|song_id`、選んだ順)。
    let selected: [String]
    let onDone: ([String]) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var ids: [String]
    @State private var overLimit = false

    init(selected: [String], onDone: @escaping ([String]) -> Void) {
        self.selected = selected
        self.onDone = onDone
        _ids = State(initialValue: selected)
    }

    var body: some View {
        let picked = Set(ids)
        NavigationStack {
            PollLiveList { live in
                let count = live.shows.reduce(0) { $0 + $1.entityIds.filter(picked.contains).count }
                let state = ImasPickState(picked: count, total: Int(live.songCount))
                ImasEventPickCard(title: eventDisplayName(live.event.name), brandId: live.event.brandId,
                                  banner: EventBannerService.shared.bannerURL(for: live.event.id),
                                  period: live.dateRange, detail: live.countLabel, trailing: .check(state),
                                  days: state == .off || live.shows.count < 2 ? [] : live.shows.map { day($0, picked: picked) }) {
                    toggle(live.shows.flatMap(\.entityIds))
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                let shows = Set(ids.compactMap { pollPerformanceParts(key: $0)?.showId }).count
                ImasPickTray(
                    text: "\(String(localized: L10n.Polls.liveShowCount(count: shows))) · \(String(localized: L10n.Polls.createCandidateSongs(count: ids.count, max: Int(pollManualMax()))))",
                    message: overLimit ? String(localized: L10n.Polls.createOverLimit(max: Int(pollManualMax()))) : nil)
            }
            .background(DS.bg)
            .navigationTitle(String(localized: L10n.Polls.createShowsTitle))
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.select(onCancel: { dismiss() }, onFinish: {
                AppAnalytics.tap("poll_shows_picker.done")
                onDone(ids)
                dismiss()
            }))
            .trackScreen("poll_shows_picker")
        }
    }

    private func day(_ show: PollLiveShow, picked: Set<String>) -> ImasEventPickCard.Day {
        let count = show.entityIds.filter(picked.contains).count
        return .init(id: show.showId, label: show.label, date: show.dateLabel,
                     value: String(localized: L10n.Polls.liveSongCount(count: show.entityIds.count)),
                     state: ImasPickState(picked: count, total: show.entityIds.count)) { toggle(show.entityIds) }
    }

    private func toggle(_ group: [String]) {
        let next = pollToggleCandidates(selected: ids, group: group)
        ids = next.ids
        overLimit = next.overLimit
    }
}

/// 選んだライブのセトリから、候補の曲を外す・戻す (お題を作る画面から押して進む)。
struct PollLiveSongsEditor: View {
    let live: PollLive
    @Binding var ids: [String]

    @State private var showId = ""
    @State private var songs: [PollLiveSong] = []
    @State private var overLimit = false

    var body: some View {
        let picked = Set(ids)
        let rows = pollLiveRows(songs, of: live, showId: showId)
        let show = live.shows.first { $0.showId == showId }
        let count = show?.entityIds.filter(picked.contains).count ?? 0
        let total = show?.entityIds.count ?? 0
        List {
            HStack {
                Text(String(localized: L10n.Polls.createPickedSongs(picked: count, total: total))).imasText(.meta, color: DS.ink)
                Spacer(minLength: DS.Space.gap)
                ImasButton(title: count == 0 ? String(localized: L10n.Polls.createSelectAll) : String(localized: L10n.Polls.createClearAll),
                           role: .secondary, size: .small) {
                    guard let show else { return }
                    // 一部だけ選んでいるときは「すべて外す」。足すのは 1 曲も無いときだけ。
                    toggle(count == 0 ? show.entityIds : show.entityIds.filter(picked.contains))
                }
            }
            .listRowInsets(EdgeInsets(top: DS.sp2, leading: DS.Space.screen, bottom: DS.sp2, trailing: DS.Space.screen))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
            if overLimit {
                ImasNote(String(localized: L10n.Polls.createOverLimit(max: Int(pollManualMax()))), systemImage: "exclamationmark.circle")
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }
            ForEach(Array(rows.enumerated()), id: \.element.entityId) { index, song in
                let on = picked.contains(song.entityId)
                Button { toggle([song.entityId]) } label: {
                    PollLiveSongRow(song: song, trailing: .custom(AnyView(ImasSelectionMark(isSelected: on, size: 22))))
                        .opacity(on ? 1 : 0.45)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
                .imasStubListRow(index: index, count: rows.count)
            }
        }
        .imasList()
        .safeAreaInset(edge: .top, spacing: 0) { PollLiveDays(live: live, selection: $showId) }
        .background(DS.bg)
        .navigationTitle(eventDisplayName(live.event.name))
        .navigationBarTitleDisplayMode(.inline)
        .task(id: live.id) {
            if showId.isEmpty {
                // 候補のある公演から開く。
                showId = live.shows.first { $0.entityIds.contains(where: picked.contains) }?.showId ?? live.shows.first?.showId ?? ""
            }
            songs = (try? await AppContainer.shared.pollLiveReading.songs(entityIds: live.shows.flatMap(\.entityIds))) ?? []
        }
        .trackScreen("poll_live_songs_editor")
    }

    private func toggle(_ group: [String]) {
        let next = pollToggleCandidates(selected: ids, group: group)
        ids = next.ids
        overLimit = next.overLimit
    }
}

// MARK: - 部品

/// 公演の切り替え。1 公演だけのライブは、何の公演かを 1 行で出す。
private struct PollLiveDays: View {
    let live: PollLive
    @Binding var selection: String

    var body: some View {
        Group {
            if live.shows.count > 1, !selection.isEmpty {
                ImasQuietDays(items: live.shows.map { .init(id: $0.showId, label: $0.label, date: $0.dateLabel) }, selection: $selection)
            } else if let show = live.shows.first {
                Text([show.label, show.dateLabel].filter { !$0.isEmpty }.joined(separator: " "))
                    .imasText(.meta)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, DS.Space.screen)
            }
        }
        .padding(.vertical, DS.Space.gapTight)
        .background(DS.bg)
    }
}

/// セトリの曲の行 (曲順・ジャケ・曲名・名義)。
private struct PollLiveSongRow: View {
    let song: PollLiveSong
    let trailing: ImasRowTrailing

    var body: some View {
        ImasRow(title: song.title, subtitle: song.credit.isEmpty ? nil : song.credit,
                leading: .numberedArtwork(number: String(format: "%02d", Int(song.position)), title: song.title,
                                          brand: BrandColors.hex(for: song.brandId),
                                          imageURL: song.artworkUrl.flatMap(URL.init(string:))),
                trailing: trailing, density: .compact)
    }
}

/// 公演 1 つの曲の行 (候補に入っているものだけ、セトリの順)。
private func pollLiveRows(_ songs: [PollLiveSong], of live: PollLive, showId: String) -> [PollLiveSong] {
    let ids = Set(live.shows.first { $0.showId == showId }?.entityIds ?? [])
    return songs.filter { ids.contains($0.entityId) }
}

/// はじめに開く公演。参加した公演があればそれ、無ければ先頭。
@MainActor
private func pollLiveInitialShow(_ live: PollLive) -> String {
    let attended = Set(UserMarkService.shared.allMarked(kind: .attended, entity: .show))
    return (live.shows.first { attended.contains($0.showId) } ?? live.shows.first)?.showId ?? ""
}
