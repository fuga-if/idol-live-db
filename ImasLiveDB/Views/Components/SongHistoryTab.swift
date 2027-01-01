import SwiftUI

/// 楽曲詳細の「披露履歴」タブ。歌唱者が全員出るこれからのライブ、披露したライブ (年ごと)、
/// 披露実績から出した歌唱者と共起曲。
///
/// 開いて最初に見たいのは「次にどこで・これまでどこで歌われたか」なので、ライブの並びを先に置く。
/// 同じ会場の続きの日は 1 行にまとめる (まとめ方・見出し・状態の文はコアの `song_live_board`)。
/// 披露の回数は頭に出ているので、ここには数のますを置かない。
///
/// 親の状態は一切触らない。公演/曲/アイドルへの遷移だけ `navigate` で返す。
struct SongHistoryTab: View {
    /// 歌唱者行から「このアイドル × この曲」の履歴へ飛ぶために要る。
    let song: Song
    let seed: String?
    let vm: DetailSheetViewModel
    let navigate: (DetailDestination) -> Void

    /// 公演が 2 つ以上ある行を押したとき、どれを開くか選んでもらう。
    @State private var picking: SongLiveRow?

    var body: some View {
        VStack(alignment: .leading, spacing: DS.sp7) {
            if let board = vm.liveBoard {
                if let heading = board.upcomingHeading {
                    liveGroup(heading, rows: board.upcoming)
                }
                ForEach(board.years, id: \.year) { year in
                    liveGroup(year.year, rows: year.rows)
                }
            }
            if vm.history.isEmpty {
                ImasEmptyState(
                    systemImage: "mic",
                    title: String(localized: L10n.Songs.historyEmptyTitle),
                    message: String(localized: L10n.Songs.historyEmptyMessage),
                    seed: seed
                )
            } else {
                // 披露実績がまだ 1 度も無い曲でだけ中身が空になり、節ごと消える
                // (空の見出しだけが残らないよう if は節の外側に置く)。
                singersSection
                coOccurringSection
            }
        }
        .padding(.top, DS.sp6)
        // 公演の画面で参加を付けて戻ってきたときに、見た印と参加予定を出し直す。
        .task { await vm.loadLiveBoard(songId: song.id) }
        .sheet(item: $picking) { row in
            ShowPickSheet(title: title(of: row), shows: row.shows) { open(showId: $0) }
        }
    }

    // MARK: - ライブの並び

    private func liveGroup(_ heading: String, rows: [SongLiveRow]) -> some View {
        VStack(alignment: .leading, spacing: ImasQuiet.captionGap) {
            ImasQuietSectionHeader(heading)
            ImasStubGroup(rows, id: \.id) { liveRow($0) }
                .padding(.horizontal, ImasQuiet.groupInset)
        }
    }

    private func liveRow(_ row: SongLiveRow) -> some View {
        Button {
            AppAnalytics.tap("song_detail.history_live")
            if row.shows.count > 1 { picking = row } else if let show = row.shows.first { open(showId: show.showId) }
        } label: {
            ImasStubRow(
                date: ImasStubDate(row.date),
                title: title(of: row),
                subtitle: row.place,
                brand: BrandColors.hex(for: row.brandId),
                status: row.status.map { ImasStubStatus(text: $0.text, isUrgent: $0.isUrgent) },
                seen: row.seen,
                banner: EventBannerService.shared.bannerURL(for: row.eventId),
                badges: row.isFirst ? [ImasBadgeSpec(text: String(localized: L10n.Songs.historyFirst), kind: .themed)] : [],
                rainbow: row.isJoint,
                spokenDate: row.shows.count == 1 ? row.shows.first?.dateLine : nil,
                subtitleLineLimit: 2
            )
        }
        .buttonStyle(.imasRow)
    }

    private func title(of row: SongLiveRow) -> String {
        [eventDisplayName(row.eventName), row.legName].compactMap { $0 }.joined(separator: " ")
    }

    private func open(showId: String) {
        Task { if let show = await vm.resolveShow(id: showId) { navigate(.show(show)) } }
    }

    // MARK: - 歌唱者 (披露実績の集計)

    /// この曲を歌った人を回数の多い順に。行タップで「そのアイドル × この曲」の履歴へ。
    @ViewBuilder
    private var singersSection: some View {
        let rows = vm.performanceEvidence.singers
        if !rows.isEmpty {
            VStack(alignment: .leading, spacing: DS.sp3) {
                ImasSectionHeader(title: String(localized: L10n.Songs.historySingers), tight: true)
                // 分母 (全 N 回) は頭の「披露」と同じ数え方。同じ画面に
                // 単位の違う数字 (共起節は公演数) が並ぶので、どちらなのかを言っておく。
                ImasNote(String(localized: L10n.Songs.historySingersTimesNote))
                ImasCardList {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { idx, row in
                        if idx > 0 { ImasRowDivider(inset: DS.sp5 + 36) }
                        Button {
                            AppAnalytics.tap("song_detail.singer_tally")
                            navigate(.idolSongHistory(row.idol, song))
                        } label: {
                            // 副題が根拠。「よく歌う人」ではなく「何回歌ったか」を出す。
                            IdolNameRow(idol: row.idol, subtitle: String(localized: L10n.Songs.historySingerTimes(times: row.times, total: row.total)))
                        }
                        .buttonStyle(.imasRow)
                    }
                }
            }
            .padding(.horizontal, DS.sp5)
        }
    }

    // MARK: - 共起曲 (披露実績の集計)

    /// この曲と同じ公演で歌われた曲を、一緒に来た**公演数**の多い順に。
    @ViewBuilder
    private var coOccurringSection: some View {
        let rows = vm.performanceEvidence.coOccurring
        if !rows.isEmpty {
            VStack(alignment: .leading, spacing: DS.sp3) {
                ImasSectionHeader(title: String(localized: L10n.Songs.historyTogether), tight: true)
                // ⚠️ ここだけ単位が「公演」。1 公演で 2 回演奏されても 1 と数えるため、
                // 相手の曲を開いた先の「披露 N 回」(セトリ行数) より小さい数になる
                // (同梱 master で 48 曲がこのズレを持つ。例: 初 = 39 公演 / 64 回)。
                // 単位を書かないと「どちらが本当の回数か」が読み手に判断できない。
                ImasNote(String(localized: L10n.Songs.historyTogetherNote))
                ImasCardList {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { idx, row in
                        if idx > 0 { ImasRowDivider(inset: DS.sp5 + 44) }
                        Button {
                            AppAnalytics.tap("song_detail.co_occurring")
                            navigate(.song(row.song))
                        } label: {
                            coOccurringRow(row)
                        }
                        .buttonStyle(.imasRow)
                    }
                }
            }
            .padding(.horizontal, DS.sp5)
        }
    }

    /// 共起曲の 1 行。`RelatedSongRow` と同じ形だが、副題は歌唱表記ではなく**根拠の回数**。
    /// この行が並んでいる理由そのものが回数なので、歌唱表記よりそちらを副題の位置に置く。
    private func coOccurringRow(_ row: CoOccurringSong) -> some View {
        ImasSongRow(
            title: row.song.title,
            subtitle: String(localized: L10n.Songs.historyTogetherCount(together: row.together, total: row.performances)),
            artworkURL: URL.safeHTTP(string: row.song.artworkUrl),
            brandHex: seed,
            trailing: .chevron,
            density: .compact
        ) {
            EmptyView()
        }
    }
}

extension SongLiveRow: Identifiable {}

/// 1 行にまとめた公演から、開く公演を選ぶ小さなシート。
private struct ShowPickSheet: View {
    let title: String
    let shows: [SongLiveShow]
    let onPick: (String) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: ImasQuiet.captionGap) {
                    ImasQuietSectionHeader(title)
                    ImasQuietGroup {
                        ForEach(Array(shows.enumerated()), id: \.element.showId) { index, show in
                            ImasQuietNavCell(title: show.label == show.dateLine ? show.label : "\(show.label)　\(show.dateLine)") {
                                dismiss()
                                onPick(show.showId)
                            }
                            .imasQuietDivider(index > 0, leading: ImasQuiet.cellInset)
                        }
                    }
                }
                .padding(.vertical, DS.sp5)
            }
            .background(DS.bg)
            .navigationTitle(String(localized: L10n.Songs.historyPickShow))
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.read(onClose: { dismiss() }))
        }
        .presentationDetents([.medium])
    }
}
