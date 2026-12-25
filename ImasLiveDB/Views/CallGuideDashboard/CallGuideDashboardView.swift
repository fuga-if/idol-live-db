import SwiftUI

/// コールガイドの整備状況を 1 枚にまとめた画面 (プロデュース → コールガイド)。
///
/// 3 セクション:
/// 1. コールガイドがある曲 (読みに行く導線)
/// 2. 最近の編集 (誰が書いているかを見せる)
/// 3. 「コール曲」タグが付いているのに未整備 (書き手を募る導線)
///
/// どの行も歌詞タブ (`DetailDestination.songLyrics`) を開くところまでで、編集モードへは
/// 自動で入らない。編集意図を `DetailDestination` に持たせると、DEBUG 限定の
/// `debugStartsEditing` (スクショ検証用) と境界が曖昧になる。
struct CallGuideDashboardView: View {
    @Environment(AppDatabase.self) private var database

    @State private var vm = CallGuideDashboardViewModel()
    @State private var sheetDestination: DetailDestination?
    @State private var showLoginPrompt = false

    var body: some View {
        ImasPage {
            summarySection
            if vm.isLoading && vm.withCalls.isEmpty && vm.wanted.isEmpty {
                ImasInlineLoading()
            } else {
                if let message = vm.loadError { errorBanner(message) }
                withCallsSection
                recentEditsSection
                wantedSection
            }
        }
        .navigationTitle(String(localized: L10n.Nav.destinationCallGuide))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $sheetDestination) { dest in
            DetailSheetView(destination: dest)
                .environment(database)
        }
        .sheet(isPresented: $showLoginPrompt) {
            LoginToEditSheet()
        }
        .task { await vm.load() }
        .refreshable { await vm.load() }
        .trackScreen("call_guide_dashboard")
    }

    // MARK: - サマリ

    @ViewBuilder
    private var summarySection: some View {
        VStack(alignment: .leading, spacing: DS.Space.gap) {
            ImasStatGrid(columns: 3) {
                ImasStatTile(systemImage: "hands.clap.fill", value: "\(vm.withCalls.count)",
                             unit: String(localized: L10n.Songs.song), label: String(localized: L10n.CallGuide.statWithGuide))
                ImasStatTile(systemImage: "tag.fill", value: "\(vm.tag?.tagged ?? 0)",
                             unit: String(localized: L10n.Songs.song), label: String(localized: L10n.CallGuide.statTagged))
                ImasStatTile(systemImage: "square.and.pencil", value: "\(vm.tag?.writable ?? 0)",
                             unit: String(localized: L10n.Songs.song), label: String(localized: L10n.CallGuide.statWanted))
            }
            VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                Text(String(localized: L10n.CallGuide.about))
                if let generatedAt = vm.generatedAt {
                    // 全端末で共有するキャッシュ (最大 30 分) 越しなので「今」ではない。
                    // 自分が書いた直後に出てこない理由が、ここを見れば分かるようにする。
                    Text(String(localized: L10n.CallGuide.asOf(time: EditFeedFormat.relativeTime(generatedAt))))
                }
                if vm.droppedCount > 0 {
                    // 派生曲・「その他」ブランド・手元に未同期の曲。曲一覧と同じ母集合に
                    // 揃えている以上ここには出せないので、数だけ正直に出す。
                    Text(String(localized: L10n.CallGuide.dropped(count: vm.droppedCount)))
                }
            }
            .imasText(.meta)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func errorBanner(_ message: String) -> some View {
        ImasNotice(kind: .warning, message: String(localized: L10n.CallGuide.loadFailed(reason: message)))
    }

    // MARK: - ① コールガイドがある曲

    @ViewBuilder
    private var withCallsSection: some View {
        VStack(alignment: .leading, spacing: DS.sp3) {
            // 件数は見出しの文字列に入れる (`ImasSectionHeader` の `count` は tight では出ない)。
            ImasSectionHeader(title: String(localized: L10n.CallGuide.withCallsTitle(count: vm.withCalls.count)), tight: true)
            if vm.withCalls.isEmpty {
                ImasEmptyState(
                    systemImage: "music.mic",
                    title: String(localized: L10n.CallGuide.withCallsEmptyTitle),
                    message: String(localized: L10n.CallGuide.withCallsEmptyMessage)
                )
            } else {
                let times = EditFeedFormat.relativeTimes(
                    vm.withCalls.compactMap { row in row.updatedAt.map { (row.id, $0) } })
                ImasCardList {
                    ForEach(Array(vm.withCalls.enumerated()), id: \.element.id) { idx, row in
                        if idx > 0 { ImasRowDivider(inset: DS.sp4) }
                        songRow(row.song, subtitle: subtitle(for: row, time: times[row.id])) {
                            open(row.song, from: "with_calls")
                        }
                    }
                }
                if vm.withCallsTruncated {
                    Text(String(localized: L10n.CallGuide.withCallsTruncated))
                        .imasText(.meta)
                }
            }
        }
    }

    private func subtitle(for row: CallGuideSongRow, time: String?) -> String {
        var parts = [row.detailLabel]
        if let time { parts.append(time) }
        parts.append(row.updatedBy)
        return parts.joined(separator: " ・ ")
    }

    // MARK: - ② 最近の編集

    @ViewBuilder
    private var recentEditsSection: some View {
        VStack(alignment: .leading, spacing: DS.sp3) {
            ImasSectionHeader(title: String(localized: L10n.CallGuide.recentTitle), tight: true)
            if vm.recentEdits.isEmpty {
                ImasEmptyState(
                    systemImage: "square.and.pencil",
                    title: String(localized: L10n.CallGuide.recentEmptyTitle),
                    message: String(localized: L10n.CallGuide.recentEmptyMessage)
                )
            } else {
                let times = EditFeedFormat.relativeTimes(vm.recentEdits.map { ($0.id, $0.at) })
                ImasCardList {
                    ForEach(Array(vm.recentEdits.enumerated()), id: \.element.id) { idx, row in
                        if idx > 0 { ImasRowDivider(inset: DS.sp4) }
                        songRow(row.song,
                                subtitle: "\(row.label) ・ \(times[row.id] ?? "") ・ \(row.by)") {
                            open(row.song, from: "recent_edit")
                        }
                    }
                }
            }
        }
    }

    // MARK: - ③ タグはあるのに未整備

    @ViewBuilder
    private var wantedSection: some View {
        VStack(alignment: .leading, spacing: DS.sp3) {
            // 件数はサーバの内訳から出す (一覧は上限 100 件で打ち切られるため、行数とは一致しない)。
            ImasSectionHeader(title: wantedSectionTitle, tight: true)
            if vm.wanted.isEmpty {
                ImasEmptyState(
                    systemImage: "checkmark.seal",
                    title: String(localized: L10n.CallGuide.wantedEmptyTitle),
                    message: String(localized: L10n.CallGuide.wantedEmptyMessage)
                )
            } else {
                ImasCardList {
                    ForEach(Array(vm.wanted.enumerated()), id: \.element.id) { idx, row in
                        if idx > 0 { ImasRowDivider(inset: DS.sp4) }
                        wantedRow(row)
                    }
                }
            }
            wantedFooter
        }
    }

    private var wantedSectionTitle: String {
        guard let tag = vm.tag else { return String(localized: L10n.CallGuide.wantedTitle) }
        return String(localized: L10n.CallGuide.wantedTitleCount(count: tag.writable))
    }

    private func wantedRow(_ row: CallGuideWantedRow) -> some View {
        // 未ログインでも押せる。押すとログイン導線へ行き、ログイン後に自分で曲を開き直せる
        // (行き止まりにせず「なぜ書けないか」をその場で解消する)。
        let signedIn = AuthService.shared.isSignedIn
        return Button {
            if signedIn {
                open(row.song, from: "wanted")
            } else {
                AppAnalytics.tap("call_guide_dashboard.login")
                showLoginPrompt = true
            }
        } label: {
            ImasSongRow(
                song: row.song,
                subtitle: "",
                // 行全体がシートを開くボタンなので、ジャケは試聴ではなくそのまま押せるようにする。
                playsPreview: false,
                // ボタンは縮ませない。曲名の方を省略する
                // (「ログイン…」まで潰れると、何のボタンか読めなくなる)。
                trailing: .custom(AnyView(
                    ImasChip(text: signedIn ? String(localized: L10n.CallGuide.write) : String(localized: L10n.CallGuide.signInToWrite),
                             systemImage: "square.and.pencil", style: .selected)
                        .fixedSize(horizontal: true, vertical: false)
                        .layoutPriority(1)
                )),
                density: .compact
            )
        }
        .buttonStyle(.imasRow)
    }

    @ViewBuilder
    private var wantedFooter: some View {
        VStack(alignment: .leading, spacing: DS.Space.gapTight) {
            if let tag = vm.tag, tag.withoutLyrics > 0 {
                Text(String(localized: L10n.CallGuide.wantedWithoutLyrics(count: tag.withoutLyrics)))
            }
            if vm.wantedTruncated {
                Text(String(localized: L10n.CallGuide.wantedTruncated))
            }
            if let tag = vm.tag {
                NavigationLink {
                    TagDetailView(tagId: tag.tagId, tagName: tag.tagName)
                } label: {
                    Text(String(localized: L10n.CallGuide.openTag(tag: tag.tagName)))
                        .font(.imasCaption.weight(.semibold))
                }
                .buttonStyle(.plain)
            }
        }
        .imasText(.meta)
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - 共通行

    private func songRow(_ song: Song, subtitle: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ImasSongRow(song: song, subtitle: subtitle, playsPreview: false, trailing: .chevron, density: .compact)
        }
        .buttonStyle(.imasRow)
    }

    private func open(_ song: Song, from source: String) {
        AppAnalytics.tap("call_guide_dashboard.\(source)")
        sheetDestination = .songLyrics(song)
    }
}
