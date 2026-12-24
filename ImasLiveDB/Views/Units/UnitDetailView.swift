import SwiftUI

/// ユニット詳細 (IdolDetailView と同じ内部セグメント方式)。
/// ヒーロー (アバター + 名前 + ブランド) を固定し、その下のボディを ImasTabs で
/// [楽曲][メンバー][呼称表][コミュニティ] に切り替える (呼称表はメンバーどうしの呼び方があるユニットだけ)。ユニットには横断的な出演履歴クエリが無いため
/// 「ライブ」タブは無く、担当/お気に入り/メモも UserMark が unit を扱わないため無い。
struct UnitDetailView: View {
    @Environment(AppDatabase.self) private var database
    let unit: Unit
    /// DetailSheetView の NavigationStack 内で表示された時に渡される push クロージャ。
    /// 非 nil なら子遷移は自前 sheet ではなく共有 path に push する (sheet 多重化回避)。
    /// nil (一覧からの standalone push) のときは自前 sheet で遷移する。
    var navigate: ((DetailDestination) -> Void)? = nil
    /// 初めに開くタブ。見た目の確認用のハーネスが使う (呼称表は読み込みが終わってから出る)。
    var initialTab: UnitDetailTab = .songs

    @State private var vm = UnitDetailViewModel()
    @State private var markService = UserMarkService.shared
    @State private var sheetDestination: DetailDestination?
    @State private var tab: UnitDetailTab = .songs
    /// 呼称表で選んでいる組 (行 = 呼ぶ人・列 = 呼ばれる人)。
    @State private var callSelection = ImasCallMatrix.Selection(row: 0, column: 1)
    @State private var imageService = CustomImageService.shared
    /// コミュニティタブ: このユニットに付いたタグ (自分が付けたタグ含む)。
    @State private var unitTagData: UnitTagListResponse?
    @State private var showUnitTagPicker = false
    @State private var showCommunityLoginPrompt = false
    /// コミュニティタブ: タグが似ているユニット (サーバ算出、共有タグ数の降順を維持)。
    @State private var similarTagUnits: [Unit] = []
    @State private var similarSharedTags: [String: Int] = [:]
    @State private var personalTagService = PersonalTagService.shared
    @State private var newPersonalTagName = ""
    /// 「タグが似ているユニット」横スクロールの名札 1 枚の幅。
    @ScaledMetric(relativeTo: .caption) private var similarUnitCellWidth: CGFloat = 84

    private var brandColor: String? { vm.brand?.color }

    /// 子遷移の単一窓口。sheet 内 (navigate 非 nil) は共有 path に push、standalone は自前 sheet。
    private func go(_ dest: DetailDestination) {
        if let navigate {
            navigate(dest)
        } else {
            sheetDestination = dest
        }
    }

    // MARK: - Body

    @State private var tabsScrolledPast = false

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                // 名札は一緒にスクロールし、タブだけを上に貼り付ける (アイドル詳細と同じ)。
                LazyVStack(spacing: 0, pinnedViews: [.sectionHeaders]) {
                    heroView
                        .background(DS.bg)
                    Color.clear.frame(height: 0)
                        .id("unit_detail_top")
                        .imasTracksScrolledPast(in: "unit_detail_scroll", $tabsScrolledPast)
                    Section {
                        segmentBody(for: tab)
                            .padding(.bottom, DS.sp7)
                    } header: {
                        segmentedBar
                            .background(DS.bg)
                    }
                }
            }
            .coordinateSpace(name: "unit_detail_scroll")
            .onChange(of: tab) { _, _ in
                // 前のタブで下まで流していたら、次のタブは頭 (タブの見出しの下) から見せる。
                if tabsScrolledPast { proxy.scrollTo("unit_detail_top", anchor: .top) }
            }
        }
        .background(DS.bg)
        .scrollContentBackground(.hidden)
        .navigationTitle(unit.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $sheetDestination) { dest in
            DetailSheetView(destination: dest)
                .environment(database)
        }
        .imasLoadAfterTransition { await vm.loadDetails(unit: unit) }
        .onChange(of: tabs) { _, now in
            // 初めに開くタブの指定 (ハーネス) だけ。既定 (楽曲) では、読み込み中に選んだタブを戻さない。
            if initialTab != .songs, tab == .songs, now.contains(initialTab) { tab = initialTab }
        }
        .trackScreen("unit_detail")
    }

    // MARK: - Fixed header (hero + segmented)

    private var heroView: some View {
        ImasHero(
            layout: .leading,
            eyebrow: vm.brand?.shortName,
            onEyebrowTap: vm.brand.map { brand in { go(.filteredIdols(.brand(id: brand.id, label: brand.shortName))) } },
            title: unit.displayName
        ) {
            ImasUnitAvatar(unit: unit, size: 72)
        }
        // 表示は 2〜3 行に省略されうるので、コピーは原文 (displayName) を渡す。
        .imasCopyable([CopyItem(String(localized: L10n.Units.detailCopyName), unit.displayName, key: "unit_name"),
                       CopyItem(String(localized: L10n.Units.detailCopyNameAlt), unit.nameAlt, key: "unit_name_alt")])
    }

    /// 呼称表はメンバーどうしの呼び方があるユニットだけ (読み込みが終わってから足す)。
    private var tabs: [UnitDetailTab] {
        vm.callMatrix == nil ? [.songs, .members, .community] : [.songs, .members, .calls, .community]
    }

    private var segmentedBar: some View {
        ImasTabs(options: tabs, selection: $tab, seed: nil, brand: brandColor) { $0.label }
        .padding(.horizontal, DS.sp5)
        .padding(.top, DS.sp3)
        .padding(.bottom, DS.sp3)
    }

    // MARK: - Body switch

    @ViewBuilder
    private func segmentBody(for tab: UnitDetailTab) -> some View {
        switch tab {
        case .songs: songsBody
        case .members: membersBody
        case .calls: callsBody
        case .community: communityBody
        }
    }

    // MARK: - 呼称表

    /// メンバー × (メンバー + P) のマス目。対角線は一人称。マスを押すと下に双方向の呼び方。
    @ViewBuilder
    private var callsBody: some View {
        if let matrix = vm.callMatrix {
            let byId = Dictionary(vm.members.map { ($0.id, $0) }) { a, _ in a }
            let members = matrix.memberIds.map { id in
                let idol = byId[id]
                return ImasCallMatrix.Member(id: id, label: idol?.shortName ?? id, name: idol?.name ?? id,
                                             seed: idol?.color, imageURL: imageService.imageURL(for: id))
            }
            let rows = matrix.rows.map { row in
                row.map { cell in
                    ImasCallMatrix.Cell(kind: cell.kind.matrixKind, text: cell.text)
                }
            }
            let sel = callSelection
            VStack(alignment: .leading, spacing: DS.sp4) {
                ImasSectionHeader(String(localized: L10n.Units.detailCallsHeader),
                                  count: String(localized: L10n.Units.detailCallsDirection), style: .small)
                ImasCallMatrix(members: members, rows: rows, selection: $callSelection)
                if sel.row < members.count, sel.column < members.count, sel.row != sel.column {
                    ImasCallPairCard(
                        forwardTitle: "\(members[sel.row].label) → \(members[sel.column].label)",
                        forward: rows[sel.row][sel.column].text,
                        backwardTitle: "\(members[sel.column].label) → \(members[sel.row].label)",
                        backward: rows[sel.column][sel.row].text
                    )
                }
                ImasNote(String(localized: L10n.Units.detailCallsSource))
            }
            .padding(.horizontal, DS.sp5)
            .padding(.top, DS.sp4)
        }
    }

    // MARK: - 楽曲

    @ViewBuilder
    private var songsBody: some View {
        VStack(spacing: DS.sp6) {
            if vm.isLoading {
                ImasListSkeleton(rows: 5, thumb: .square)
            } else if let loadError = vm.loadError {
                ImasEmptyState(
                    systemImage: "exclamationmark.triangle",
                    title: String(localized: L10n.Units.detailLoadErrorTitle),
                    message: loadError.resolved,
                    actionTitle: String(localized: L10n.Common.actionRetry),
                    action: { Task { await vm.loadDetails(unit: unit) } },
                    brand: brandColor
                )
            } else if !vm.songs.isEmpty {
                VStack(spacing: DS.sp3) {
                    ImasSectionHeader(title: String(localized: L10n.Units.detailSongsHeader), count: "\(vm.songs.count)", tight: true)
                    ImasCardList {
                        ForEach(Array(vm.songs.enumerated()), id: \.element.id) { idx, song in
                            if idx > 0 { ImasRowDivider(inset: 66) }
                            songRow(song) {
                                go(.song(song))
                            }
                        }
                    }
                }
                .padding(.horizontal, DS.sp5)
            } else {
                ImasEmptyState(
                    systemImage: "music.note.list",
                    title: String(localized: L10n.Units.detailSongsEmptyTitle),
                    message: String(localized: L10n.Units.detailSongsEmptyMessage),
                    brand: brandColor
                )
            }
        }
        .padding(.top, DS.sp4)
    }

    /// 楽曲行。試聴 (タップで再生・停止) は `ArtworkImageView` 固有の機能で `ImasArtwork` に
    /// まだ無いため、ここは `ImasRow` の先頭を `.custom` で差し替えて組む (IdolDetailView.songRow と同型)。
    private func songRow(_ song: Song, action: @escaping () -> Void) -> some View {
        let collected = markService.bool(.collected, entity: .song, id: song.id)
        let artURL = song.artworkUrl.flatMap { URL(string: $0) }
        let prevURL = song.previewUrl.flatMap { URL(string: $0) }
        return Button(action: action) {
            ImasRow(
                title: song.title,
                leading: .custom(AnyView(
                    ArtworkImageView(url: artURL, size: 44, previewURL: prevURL, songTitle: song.title,
                                     songId: song.id, seed: brandColor)
                ), width: 44),
                leadBar: ImasRowLeadBar(brand: brandColor),
                density: .compact
            ) {
                if collected { ImasBadge(text: String(localized: L10n.Units.detailSongsCollected), kind: .positive) }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - メンバー

    @ViewBuilder
    private var membersBody: some View {
        VStack(spacing: DS.sp6) {
            GallerySectionView(kind: .unit, entityId: unit.id, entityLabel: "アイコン")
                .padding(.top, DS.sp2)

            if vm.isLoading {
                ImasListSkeleton(rows: 5, thumb: .circle)
            } else if let loadError = vm.loadError {
                ImasEmptyState(
                    systemImage: "exclamationmark.triangle",
                    title: String(localized: L10n.Units.detailLoadErrorTitle),
                    message: loadError.resolved,
                    actionTitle: String(localized: L10n.Common.actionRetry),
                    action: { Task { await vm.loadDetails(unit: unit) } },
                    brand: brandColor
                )
            } else if !vm.members.isEmpty {
                VStack(spacing: DS.sp3) {
                    ImasSectionHeader(title: String(localized: L10n.Units.detailMembersHeader), count: "\(vm.members.count)", tight: true)
                    ImasCardList {
                        ForEach(Array(vm.members.enumerated()), id: \.element.id) { idx, member in
                            if idx > 0 { ImasRowDivider(inset: 66) }
                            memberRow(member)
                        }
                    }
                }
                .padding(.horizontal, DS.sp5)
            } else {
                ImasEmptyState(
                    systemImage: "person.3",
                    title: String(localized: L10n.Units.detailMembersEmptyTitle),
                    message: String(localized: L10n.Units.detailMembersEmptyMessage),
                    brand: brandColor
                )
            }
        }
        .padding(.top, DS.sp4)
    }

    private func memberRow(_ member: Idol) -> some View {
        Button { go(.idol(member)) } label: {
            ImasIdolRow(
                idol: member,
                subtitle: VoiceActorDirectory.shared.current(for: member.id).map { "CV \($0)" },
                isPick: markService.bool(.myPick, entity: .idol, id: member.id),
                trailing: .chevron,
                density: .compact
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - コミュニティ (投票の優勝経験 + タグ)。IdolDetailView.communityBody と同型。

    @ViewBuilder
    private var communityBody: some View {
        VStack(spacing: DS.sp5) {
            PollAchievementBadges(entityId: unit.id)
            ImasSignInPrompt(message: String(localized: L10n.Units.detailCommunityLoginPrompt))
            PollSubjectSection(subjects: [PollSubject(kind: .unit, id: unit.id)])
            ArticleReadingSection(targetType: "unit", targetId: unit.id, title: unit.name, navigate: { go($0) })
            communityUnitTags
            personalUnitTags
            if !similarTagUnits.isEmpty { communitySimilarUnits }
        }
        .padding(.top, DS.sp4)
        .padding(.horizontal, DS.sp5)
        .task {
            await loadUnitTags()
            await loadSimilarUnits()
        }
        .sheet(isPresented: $showUnitTagPicker, onDismiss: { Task { await loadUnitTags() } }) {
            UnitTagPicker(unit: unit)
        }
        .sheet(isPresented: $showCommunityLoginPrompt) {
            LoginToEditSheet(onSignedIn: { if EditPermission.canEdit { showUnitTagPicker = true } })
        }
    }

    @ViewBuilder
    private var communityUnitTags: some View {
        VStack(alignment: .leading, spacing: DS.sp3) {
            HStack(alignment: .firstTextBaseline) {
                Text(L10n.Units.detailTagsHeader).font(.imasTitle3.weight(.bold)).foregroundStyle(DS.ink)
                Spacer(minLength: 12)
                if EditPermission.showEditAffordance {
                    Button {
                        AppAnalytics.tap("unit_detail.tag_action")
                        startCommunityEdit { showUnitTagPicker = true }
                    } label: {
                        Label(L10n.Units.detailTagsAddButton, systemImage: "plus")
                    }
                    .buttonStyle(.imas(.plain, size: .small))
                }
            }
            if let tagData = unitTagData, !tagData.tags.isEmpty {
                FlowLayout(spacing: DS.sp3) {
                    ForEach(tagData.tags) { tag in
                        let isMine = Set(tagData.myTagIds).contains(tag.id)
                        Button { sheetDestination = .unitTagDetail(tag) } label: {
                            ImasChip(text: "\(tag.name) \(tag.voteCount)",
                                     style: isMine ? .selected : .themed,
                                     brand: brandColor)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            if isMine {
                                Button(role: .destructive) {
                                    Task {
                                        try? await CommunityAPI.shared.removeUnitTag(unitId: unit.id, tagId: tag.id)
                                        await loadUnitTags()
                                    }
                                } label: { Label(L10n.Units.detailTagsActionRemove, systemImage: "tag.slash") }
                            }
                            Button { sheetDestination = .unitTagDetail(tag) } label: { Label(L10n.Units.detailTagsActionShowDetail, systemImage: "tag") }
                        }
                    }
                }
            } else {
                ImasEmptyState(systemImage: "tag", title: String(localized: L10n.Units.detailTagsEmptyTitle),
                               message: String(localized: L10n.Units.detailTagsEmptyMessage),
                               actionTitle: EditPermission.showEditAffordance ? String(localized: L10n.Units.detailTagsActionAdd) : nil,
                               action: EditPermission.showEditAffordance ? { startCommunityEdit { showUnitTagPicker = true } } : nil,
                               brand: brandColor)
            }
        }
    }

    /// マイタグ (個人用タグ)。コミュニティタグと違いローカル専用・サーバー非送信。
    @ViewBuilder
    private var personalUnitTags: some View {
        let tags = personalTagService.tags(for: "unit", entityId: unit.id)
        VStack(alignment: .leading, spacing: DS.sp3) {
            VStack(alignment: .leading, spacing: DS.sp1) {
                HStack(spacing: DS.Space.gapTight) {
                    Image(systemName: "lock.fill").imasText(.note)
                    Text(L10n.Units.detailPersonalTagsHeader).imasText(.cardTitle)
                }
                Text(L10n.Units.detailPersonalTagsCaption).imasText(.note)
            }
            if !tags.isEmpty {
                FlowLayout(spacing: DS.sp3) {
                    ForEach(tags) { tag in
                        ImasChip(text: tag.tagName, systemImage: "lock.fill", style: .neutral)
                            .contextMenu {
                                Button(role: .destructive) {
                                    personalTagService.removeTag(entityType: "unit", entityId: unit.id, name: tag.tagName)
                                } label: { Label(L10n.Units.detailPersonalTagsActionRemove, systemImage: "trash") }
                            }
                    }
                }
            }
            ImasChipInputField(text: $newPersonalTagName, prompt: String(localized: L10n.Units.detailPersonalTagsPlaceholder), limit: 30,
                              isEnabled: canAddPersonalTag, submitAccessibilityLabel: String(localized: L10n.Units.detailPersonalTagsAddA11y),
                              onSubmit: addPersonalTag)
        }
    }

    private var canAddPersonalTag: Bool {
        !newPersonalTagName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func addPersonalTag() {
        guard canAddPersonalTag else { return }
        if personalTagService.addTag(entityType: "unit", entityId: unit.id, name: newPersonalTagName) {
            newPersonalTagName = ""
        }
    }

    /// 投稿/編集導線の共通ゲート (IdolDetailView.startCommunityEdit と同じ方針)。
    private func startCommunityEdit(_ present: () -> Void) {
        if EditPermission.canEdit {
            present()
        } else if EditPermission.shouldPromptLogin {
            showCommunityLoginPrompt = true
        }
    }

    private func loadUnitTags() async {
        unitTagData = try? await CommunityAPI.shared.unitTags(unitId: unit.id)
    }

    /// このユニットが好きな人にはこれもおすすめ — タグが似ているユニット (サーバ算出)。
    @ViewBuilder
    private var communitySimilarUnits: some View {
        VStack(alignment: .leading, spacing: DS.sp3) {
            VStack(alignment: .leading, spacing: DS.sp1) {
                Text(L10n.Units.detailSimilarHeader).imasText(.cardTitle)
                Text(L10n.Units.detailSimilarCaption).imasText(.note)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: DS.Space.gapLoose) {
                    ForEach(similarTagUnits) { other in
                        Button {
                            go(.unit(other))
                        } label: {
                            // metric の枠を借りて「タグ N 個一致」を名札の下段に出す。
                            ImasUnitCell(unit: other, metric: similarSharedTags[other.id].map { String(localized: L10n.Units.detailSimilarSharedTags(count: $0)) })
                                .frame(width: similarUnitCellWidth)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    /// タグ類似のおすすめユニットをサーバから取得し、ローカル DB で Unit に解決する。
    /// 返却順 (共有タグ数の降順) を維持する。ユニットには is_external 相当の概念が無いため
    /// アイドルの similarIdolsByTags と異なり除外フィルタは不要。
    private func loadSimilarUnits() async {
        guard let response = try? await CommunityAPI.shared.similarUnitsByTags(unitId: unit.id) else { return }
        let ids = response.units.map(\.unitId)
        guard !ids.isEmpty,
              let index = try? await AppContainer.shared.unitReading.unitIndex() else { return }
        let byId = Dictionary(index.units.map { ($0.id, $0) }) { a, _ in a }
        similarSharedTags = Dictionary(response.units.map { ($0.unitId, $0.sharedTags) }) { a, _ in a }
        similarTagUnits = ids.compactMap { byId[$0] }
    }
}

/// ユニット詳細のタブ。
enum UnitDetailTab: Hashable {
    case songs, members, calls, community

    var label: String {
        switch self {
        case .songs: String(localized: L10n.Units.detailTabSongs)
        case .members: String(localized: L10n.Units.detailTabMembers)
        case .calls: String(localized: L10n.Units.detailTabCalls)
        case .community: String(localized: L10n.Units.detailTabCommunity)
        }
    }
}

private extension UnitCallCellKind {
    var matrixKind: ImasCallMatrix.CellKind {
        switch self {
        case .firstPerson: .firstPerson
        case .member: .member
        case .producer: .producer
        }
    }
}
