import SwiftUI

/// 自分の投稿累計の内訳ビュー。プロデュースタブ「投稿」タイル → ここに飛ぶ。
/// 件数と内訳はサーバ (`GET /users/:id/badges`) の値をそのまま出す。端末には持たない。
/// 上には、サーバから取った手応え (届いた Good・先週セトリが見られた数) を出す。
/// 個別履歴 (どのライブのセトリ編集か等) は将来の拡張 — 今は累計表示で割り切る。
struct MyContributionsView: View {
    /// サーバの編集の件数と種類別の内訳。未ログイン・未取得は nil。
    @State private var badges: UserBadges?
    @State private var feedbackStore = ContributionFeedbackStore.shared
    /// 公開された歌詞の曲名 (端末のマスタから引く)。
    @State private var lyricSongTitles: [String: String] = [:]

    var body: some View {
        ImasPage {
            ImasStatTile(systemImage: "square.and.pencil", value: "\(badges?.editCount ?? 0)", unit: String(localized: L10n.Mypage.unitItems),
                         label: String(localized: L10n.Mypage.contributionsTotal))

            feedbackSections

            if !breakdown.isEmpty {
                ImasSection(String(localized: L10n.Mypage.contributionsBreakdown), style: .small,
                            footer: String(localized: L10n.Mypage.contributionsBreakdownNote)) {
                    ImasStatGrid(columns: 2) {
                        ForEach(breakdown, id: \.type) { item in
                            ImasStatTile(systemImage: EditFeedFormat.recordTypeIcon(item.type), value: "\(item.count)",
                                         unit: String(localized: L10n.Mypage.unitItems), label: EditFeedFormat.recordTypeLabel(item.type))
                        }
                    }
                }
            }

            // セトリ編集・動画追加・タグ追加等、サーバに記録される「編集」の履歴確認・取り消し導線。
            // 投稿履歴(このビュー)と近い機能のため、内訳の直下にリンクとして置く。
            NavigationLink {
                MyEditsView()
            } label: {
                ImasEntryCard(systemImage: "arrow.uturn.backward.circle",
                              title: String(localized: L10n.Mypage.contributionsOpenEdits),
                              preview: String(localized: L10n.Mypage.contributionsOpenEditsNote))
            }
            .buttonStyle(.plain)

            ImasNote(String(localized: L10n.Mypage.contributionsTotalNote))
        }
        .navigationTitle(String(localized: L10n.Mypage.contributionsTitle))
        .navigationBarTitleDisplayMode(.inline)
        .trackScreen("my_contributions")
        .task {
            badges = await BadgeService.shared.currentUserBadges(forceReload: true)
            await feedbackStore.refresh(force: true)
            let ids = feedbackStore.feedback?.lyrics?.published.map(\.songId) ?? []
            if !ids.isEmpty, let songs = try? await AppContainer.shared.songReading.songs(ids: ids) {
                lyricSongTitles = Dictionary(songs.map { ($0.id, $0.title) }, uniquingKeysWith: { a, _ in a })
            }
        }
        // 開いている間は NEW を見せたまま、閉じたときに既読にする。
        .onDisappear { feedbackStore.markGoodsSeen() }
    }

    /// 種類別の件数。多い順、同数は種類名の順。
    private var breakdown: [(type: String, count: Int)] {
        (badges?.categories ?? [:])
            .filter { $0.value > 0 }
            .map { (type: $0.key, count: $0.value) }
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.type < $1.type }
    }

    /// 届いた Good と、先週セトリが見られた数。ログインしていて取れたときだけ。
    @ViewBuilder
    private var feedbackSections: some View {
        if let feedback = feedbackStore.feedback {
            if let lyrics = feedback.lyrics, !lyrics.published.isEmpty {
                ImasSection(String(localized: L10n.Mypage.contributionsLyrics), style: .small,
                            footer: String(localized: L10n.Mypage.contributionsLyricsNote)) {
                    ImasCardList {
                        ForEach(Array(lyrics.published.enumerated()), id: \.element.id) { index, item in
                            if index > 0 { ImasRowDivider() }
                            ImasRecordRow(
                                systemImage: "text.quote", tone: .themed,
                                title: lyricSongTitles[item.songId] ?? String(localized: L10n.Mypage.favoritesSongs),
                                subtitle: String(localized: L10n.Mypage.contributionsLineLikes(number: item.likeCount)),
                                badges: item.isNew ? [ImasBadgeSpec(text: "NEW", kind: .new)] : []
                            )
                        }
                    }
                }
            }
            if feedback.setlistReach.viewers > 0 {
                ImasSection(String(localized: L10n.Mypage.contributionsLastWeek), style: .small,
                            footer: String(localized: L10n.Mypage.contributionsLastWeekNote)) {
                    ImasStatGrid(columns: 2) {
                        ImasStatTile(systemImage: "eye.fill", value: "\(feedback.setlistReach.viewers)", unit: String(localized: L10n.Mypage.unitPeople),
                                     label: String(localized: L10n.Mypage.contributionsViewers))
                        ImasStatTile(systemImage: "music.note.list", value: "\(feedback.setlistReach.shows)", unit: String(localized: L10n.Mypage.unitShows),
                                     label: String(localized: L10n.Mypage.contributionsViewedShows))
                    }
                }
            }
            if !feedback.goods.isEmpty {
                let times = EditFeedFormat.relativeTimes(feedback.goods.map {
                    ($0.batchId, Date(timeIntervalSince1970: TimeInterval($0.latestGoodAt) / 1000))
                })
                ImasSection(String(localized: L10n.Mypage.contributionsGoods), style: .small) {
                    ImasCardList {
                        ForEach(Array(feedback.goods.enumerated()), id: \.element.id) { index, good in
                            if index > 0 { ImasRowDivider() }
                            ImasRecordRow(
                                leading: .icon(EditFeedFormat.recordTypeIcon(good.recordType ?? ""), tone: .themed,
                                               seed: good.recordType),
                                title: good.summary ?? EditFeedFormat.recordTypeLabel(good.recordType ?? ""),
                                subtitle: "Good \(good.goodCount) ・ \(times[good.batchId] ?? "")",
                                badges: good.newGoodCount > 0 ? [ImasBadgeSpec(text: "NEW +\(good.newGoodCount)", kind: .new)] : []
                            )
                        }
                    }
                }
            }
        }
    }
}
