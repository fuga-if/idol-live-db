import os
import SwiftUI
import PhotosUI

/// アイドル詳細 (新デザインシステム / 内部セグメント版)。
/// ヒーロー (アバター + 名前 + ブランド + CV + 担当/お気に入りアクション) を固定し、
/// その下のボディを ImasSegmented で [ライブ][楽曲][プロフィール][コミュニティ] に切り替える。
struct IdolDetailView: View {
    @Environment(AppDatabase.self) private var database
    let idol: Idol
    /// DetailSheetView の NavigationStack 内で表示された時に渡される push クロージャ。
    /// 非 nil なら子遷移は自前 sheet ではなく共有 path に push する (sheet 多重化回避)。
    /// nil (一覧からの standalone push) のときは自前 sheet で遷移する。
    var navigate: ((DetailDestination) -> Void)? = nil
    /// 初めに開くタブ (0 = ライブ、2 = プロフィール)。見た目の確認用のハーネスが使う。
    var initialSegment = 0

    @State private var vm = IdolDetailViewModel()
    @State private var showEmptyUnits = false
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var imageService = CustomImageService.shared
    @State private var markService = UserMarkService.shared
    @State private var sheetDestination: DetailDestination?
    @State private var editIdol: Idol?
    @State private var showLoginPrompt = false
    @State private var segment = 0
    /// プロフィールの「見た目」で選んでいる版 (基本 / セカンドヘア …) の添字。
    @State private var lookVersion = 0
    /// ライブで歌った曲: まだ生で聴いていない曲だけを出しているか・全部開いているか。
    @State private var songsFilter: LiveSongsFilter = .all
    @State private var showsAllLiveSongs = false
    @State private var showsMoreUpcoming = false
    /// 楽曲タブの小タブ (節) の選択。節の heading を選択値に使う (節ごとに一意)。
    @State private var selectedSongSection: String?
    /// コミュニティタブ: このアイドルに付いたタグ (自分が付けたタグ含む)。
    @State private var idolTagData: IdolTagListResponse?
    @State private var showIdolTagPicker = false
    /// コミュニティタブ: タグが似ているアイドル (サーバ算出、共有タグ数の降順を維持)。
    @State private var similarTagIdols: [Idol] = []
    @State private var similarSharedTags: [String: Int] = [:]
    @State private var showCommunityLoginPrompt = false
    @State private var personalTagService = PersonalTagService.shared
    @State private var newPersonalTagName = ""
    /// 「タグが似ているアイドル」横スクロールの名札 1 枚の幅。
    @ScaledMetric(relativeTo: .caption) private var similarIdolCellWidth: CGFloat = 84

    @Environment(\.colorScheme) private var scheme

    private enum LiveSongsFilter: Hashable { case all, uncollected }

    // MARK: - Theme / derived

    private var seed: String? { idol.color }
    private var brandColor: String? { vm.brand?.color }

    private var isPick: Bool { markService.bool(.myPick, entity: .idol, id: idol.id) }

    /// 次の出演 (選ぶのはコア)。無ければ nil。
    private var nextShow: CastShowRow? {
        guard let id = vm.liveBoard?.nextShowId else { return nil }
        return vm.castShows.first { $0.showId == id }
    }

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
                // 名札と印は一緒にスクロールし、タブだけを上に貼り付ける
                // (名札ごと貼り付けると画面の半分が動かず、シートを畳むときも重い)。
                LazyVStack(spacing: 0, pinnedViews: [.sectionHeaders]) {
                    heroHeader
                    // タブの見出しの直前の印 (見出しは上に貼り付くので、流れたかはこの印で見る)。
                    Color.clear.frame(height: 0)
                        .id("idol_detail_top")
                        .imasTracksScrolledPast(in: "idol_detail_scroll", $tabsScrolledPast)
                    Section {
                        segmentBody(for: segment)
                            .padding(.bottom, DS.sp7)
                    } header: {
                        segmentedBar
                            .background(DS.bg)
                    }
                }
            }
            // タブ切替時にスクロールを先頭へリセット。
            // 共通 ScrollView を使っているとタブ間で offset が引き継がれてしまうため、
            // 切り替え時にヒーロー直下へ戻す (アニメーション無しで即時)。
            .coordinateSpace(name: "idol_detail_scroll")
            .onChange(of: segment) { _, _ in
                // 前のタブで下まで流していたら、次のタブは頭 (タブの見出しの下) から見せる。
                if tabsScrolledPast { proxy.scrollTo("idol_detail_top", anchor: .top) }
            }
            // タブを指定して開いたときは、名札を流してタブの頭から見せる (読み込みが終わってから)。
            .task {
                guard initialSegment != 0 else { return }
                try? await Task.sleep(for: .milliseconds(900))
                #if DEBUG
                // 見た目確認のハーネス (PREVIEW_SCROLL=extras) は見た目・話し方・呼び方まで流す。
                if ProcessInfo.processInfo.environment["PREVIEW_SCROLL"] == "extras" {
                    proxy.scrollTo("idol_profile_extras", anchor: .top)
                    return
                }
                #endif
                proxy.scrollTo("idol_detail_top", anchor: .top)
            }
        }
        .background(DS.bg)
        .scrollContentBackground(.hidden)
        .navigationTitle(idol.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbarMenu }
        .sheet(item: $sheetDestination) { dest in
            DetailSheetView(destination: dest)
                .environment(database)
        }
        .sheet(item: $editIdol) { i in
            IdolEditView(idol: i).environment(database)
        }
        .sheet(isPresented: $showLoginPrompt) {
            LoginToEditSheet(onSignedIn: { if EditPermission.canEdit { editIdol = idol } })
        }
        .onChange(of: selectedPhoto) { _, item in
            Task {
                if let data = try? await item?.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    _ = try? await imageService.addImage(image, for: idol.id)
                    await WidgetImageBridge.sync(database: database)
                }
                selectedPhoto = nil
            }
        }
        .imasLoadAfterTransition { await vm.loadDetails(idol: idol) }
        .onAppear { if initialSegment != 0 { segment = initialSegment } }
        .trackScreen("idol_detail")
    }

    // MARK: - Fixed header (hero + segmented)

    private var heroHeader: some View {
        VStack(spacing: DS.Space.gap) {
            heroView
            UserMarkBar(entity: .idol, entityId: idol.id, kinds: [.myPick, .favorite, .note], seed: seed, brand: brandColor)
                .padding(.horizontal, DS.Space.screen)
        }
        .padding(.bottom, DS.Space.gap)
        .background(DS.bg)
    }

    /// CV と誕生日 (誕生日の整形はコア `idolProfileRowsFromSource` の行を借りる。
    /// 見出し文字列ではなく、誕生日の行だけが持つ構造上の action (`filterByBirthMonth`) で拾う)。
    private var heroFacts: String? {
        let birthday = profileRowModels.first {
            if case .filterByBirthMonth = $0.action { return true }
            return false
        }?.value
        let parts = [VoiceActorDirectory.shared.current(for: idol.id).map { "CV \($0)" }, birthday]
            .compactMap { $0 }.filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " ・ ")
    }

    /// ブランド › ユニット。ユニットは 1 つに決まる人だけ (決め方はコア)。
    private var heroCrumbs: [ImasQuietBreadcrumb.Crumb] {
        var crumbs: [ImasQuietBreadcrumb.Crumb] = []
        if let brand = vm.brand {
            crumbs.append(.init(id: "brand", label: brand.shortName) {
                go(.filteredIdols(.brand(id: brand.id, label: brand.shortName)))
            })
        }
        if let unit = vm.homeUnit {
            crumbs.append(.init(id: "unit", label: unit.name) { go(.unit(unit)) })
        }
        return crumbs
    }

    private var heroView: some View {
        ImasIdolHead(
            crumbs: heroCrumbs,
            name: idol.name,
            kana: idol.nameKana,
            facts: heroFacts,
            seed: seed,
            brand: brandColor,
            iconLabel: idol.shortName,
            imageURL: imageService.imageURL(for: idol.id),
            isPick: isPick,
            copyItems: [
                CopyItem(String(localized: L10n.Idols.copyName), idol.name, key: "idol_name"),
                CopyItem(String(localized: L10n.Idols.copyKana), idol.nameKana, key: "kana"),
                CopyItem(String(localized: L10n.Idols.copyCv), VoiceActorDirectory.shared.current(for: idol.id), key: "voice_actor"),
            ]
        ) {
            // PhotosPicker の label は Sendable の closure なので、MainActor の値は先に取り出して渡す。
            let badgeSeed = seed
            let badgeBrand = brandColor
            PhotosPicker(selection: $selectedPhoto, matching: .images) {
                ImasIconBadge(systemImage: "camera.fill", label: String(localized: L10n.Idols.pickPhotoA11y), seed: badgeSeed, brand: badgeBrand)
            }
        }
    }

    private var segmentedBar: some View {
        ImasTabs(
            labels: [String(localized: L10n.Nav.destinationEvents), String(localized: L10n.Nav.destinationSongs), String(localized: L10n.Idols.tabProfile), String(localized: L10n.Mypage.menuPolls), String(localized: L10n.Units.detailTabCommunity)],
            selection: $segment,
            seed: seed,
            brand: brandColor
        )
        .padding(.horizontal, DS.sp5)
        .padding(.top, DS.sp3)
        .padding(.bottom, DS.sp3)
    }

    // MARK: - Body switch

    @ViewBuilder
    private func segmentBody(for segment: Int) -> some View {
        switch segment {
        case 0: liveBody
        case 1: songsBody
        case 2: profileBody
        case 3: pollsBody
        default: communityBody
        }
    }

    // MARK: - ライブ

    private var liveBody: some View {
        LazyVStack(spacing: DS.sp7) {
            upcomingSection
            if !vm.performedSongs.isEmpty { liveSongsSection }
            pastSection
            // 読み込みが終わるまでは「ありません」と言わない。
            if vm.hasLoadedDetails, vm.performedSongs.isEmpty, vm.castShows.isEmpty {
                ImasEmptyState(
                    systemImage: "music.mic",
                    title: String(localized: L10n.Idols.liveEmptyTitle),
                    message: String(localized: L10n.Idols.liveEmptyMessage),
                    seed: seed,
                    brand: brandColor
                )
            }
        }
        .padding(.top, DS.sp4)
        // 公演の画面で参加を付けて戻ってきたときに、見た印と参加予定を出し直す。
        .task { if vm.hasLoadedDetails { await vm.loadLiveBoard(idolId: idol.id) } }
    }

    /// 次の出演は紙のチケット、そのあとは近い順に 3 行。残りは開いて見る。
    @ViewBuilder
    private var upcomingSection: some View {
        let rows = vm.liveBoard?.upcoming ?? []
        let shown = showsMoreUpcoming ? rows : Array(rows.prefix(Self.upcomingShown))
        if nextShow != nil || !rows.isEmpty {
            VStack(spacing: DS.sp4) {
                if let next = nextShow {
                    upcomingCard(next).padding(.horizontal, ImasQuiet.groupInset)
                }
                if !rows.isEmpty { liveGroup(rows: shown) }
                if rows.count > Self.upcomingShown {
                    ImasDisclosureRow(title: String(localized: L10n.Idols.liveMoreUpcoming),
                                      count: "\(rows.count - Self.upcomingShown)", isExpanded: $showsMoreUpcoming)
                        .padding(.horizontal, ImasQuiet.headInset)
                }
            }
        }
    }

    private static let upcomingShown = 3
    private static let liveSongsShown = 6

    /// ライブで歌った曲。回数の多い順に 6 曲まで出し、あとはその場で開く。
    private var liveSongsSection: some View {
        let songs = songsFilter == .all ? vm.performedSongs
            : vm.performedSongs.filter { !markService.bool(.collected, entity: .song, id: $0.song.id) }
        let shown = showsAllLiveSongs ? songs : Array(songs.prefix(Self.liveSongsShown))
        return VStack(alignment: .leading, spacing: ImasQuiet.captionGap) {
            HStack(spacing: 0) {
                ImasQuietSectionHeader(String(localized: L10n.Idols.liveSung), trailing: Text("\(songs.count)"))
                ImasSegmented(options: [LiveSongsFilter.all, .uncollected], selection: $songsFilter, seed: seed, brand: brandColor) {
                    $0 == .all ? String(localized: L10n.Design.all) : String(localized: L10n.Songs.filterUncollected)
                }
                .fixedSize(horizontal: true, vertical: false)
                .padding(.trailing, DS.sp4)
            }
            if songs.isEmpty {
                Text(String(localized: L10n.Idols.liveUncollectedEmpty)).imasQuiet(15, color: DS.ink2)
                    .padding(.horizontal, ImasQuiet.captionInset)
                    .padding(.vertical, DS.sp4)
            } else {
                ImasCardList {
                    ForEach(Array(shown.enumerated()), id: \.element.id) { idx, item in
                        if idx > 0 { ImasRowDivider(inset: 66) }
                        songRow(song: item.song, detailLabel: item.song.unitName ?? "", performCount: item.performCount) {
                            go(.idolSongHistory(idol, item.song))
                        }
                    }
                }
                .padding(.horizontal, ImasQuiet.groupInset)
                if songs.count > shown.count {
                    ImasButton(title: String(localized: L10n.Design.seeAll), role: .plain, size: .small, fillsWidth: true) {
                        withAnimation(.imasStandard) { showsAllLiveSongs = true }
                    }
                }
            }
        }
    }

    /// 出演したライブ。年の見出しごと。最初の見出しに「出演したライブ」と公演の数を添える。
    @ViewBuilder
    private var pastSection: some View {
        if let board = vm.liveBoard {
            ForEach(Array(board.years.enumerated()), id: \.element.year) { index, year in
                liveGroup(
                    heading: index == 0 ? "\(String(localized: L10n.Idols.livePast))　\(year.year)" : year.year,
                    trailing: index == 0 ? Text(String(localized: L10n.Idols.livePastShows(count: Int(board.pastCount)))) : nil,
                    rows: year.rows)
            }
        }
    }

    /// ライブの行。主演・ゲストの札を添える (一部の公演だけならその公演も)。
    private func liveGroup(heading: String? = nil, trailing: Text? = nil, rows: [IdolLiveRow]) -> some View {
        let roles = Dictionary(rows.map { ($0.live.id, $0) }, uniquingKeysWith: { first, _ in first })
        return LiveBoardGroup(heading: heading, trailing: trailing, rows: rows.map(\.live), badges: { row in
            guard let entry = roles[row.id], let role = entry.role else { return [] }
            let label = role == .lead ? String(localized: L10n.Events.castLead) : String(localized: L10n.Events.castGuest)
            return [ImasBadgeSpec(text: [entry.roleShows, label].compactMap { $0 }.joined(separator: " "),
                                  kind: role == .lead ? .lead : .guest)]
        }, onOpen: openShow)
    }

    private func openShow(_ showId: String) {
        AppAnalytics.tap("idol_detail.live")
        Task {
            if let show = try? await AppContainer.shared.showReading.show(id: showId) { go(.show(show)) }
        }
    }

    /// 次の出演。紙のチケットで見せる。
    private func upcomingCard(_ row: CastShowRow) -> some View {
        ImasTicket(
            label: String(localized: L10n.Idols.nextShow),
            imprint: nil,
            title: eventDisplayName(row.eventName),
            metaImprint: dateLabel(date: row.date, today: JSTDay.today()),
            meta: [row.venue, row.showName].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "),
            seed: seed,
            brand: brandColor
        ) { openShow(row.showId) }
    }

    // MARK: - 楽曲

    /// 選択中の小タブに対応する節。選択が節の並びから外れていたら先頭に落ちる
    /// (再読み込みで節の顔ぶれが変わった場合の保険)。
    private var currentSongSection: IdolSongSection? {
        vm.originalSongSections.first { $0.heading == selectedSongSection } ?? vm.originalSongSections.first
    }

    /// `ImasSegmented` の選択値 (String)。この Binding は節が 2 つ以上あるときだけ使われるので、
    /// フォールバックの既定値 (先頭節の見出し) は常に存在する。
    private var songSectionSelectionBinding: Binding<String> {
        Binding<String>(
            get: { selectedSongSection ?? vm.initialSongSectionHeading ?? "" },
            set: { selectedSongSection = $0 }
        )
    }

    /// 小タブに出す文言 (「ソロ 12」のように短い見出し + 件数)。
    private func songSectionTabLabel(forHeading heading: String) -> String {
        guard let section = vm.originalSongSections.first(where: { $0.heading == heading }) else {
            return heading
        }
        return "\(section.shortHeading) \(section.songs.count)"
    }

    @ViewBuilder
    private var songsBody: some View {
        VStack(spacing: DS.sp4) {
            if !vm.originalSongSections.isEmpty {
                // 枠が 1 つしか無いときは小タブを出さず一覧だけを出す。
                if vm.originalSongSections.count > 1 {
                    ImasSegmented(
                        options: vm.originalSongSections.map(\.heading),
                        selection: songSectionSelectionBinding,
                        seed: seed,
                        brand: brandColor,
                        label: songSectionTabLabel(forHeading:)
                    )
                    .padding(.horizontal, DS.sp5)
                }
                if let section = currentSongSection {
                    ImasCardList {
                        ForEach(Array(section.songs.enumerated()), id: \.element.id) { idx, song in
                            if idx > 0 { ImasRowDivider(inset: 66) }
                            songRow(
                                song: song,
                                detailLabel: song.unitName ?? "",
                                performCount: nil
                            ) {
                                go(.song(song))
                            }
                        }
                    }
                    .padding(.horizontal, DS.sp5)
                }
            } else {
                ImasEmptyState(
                    systemImage: "music.note.list",
                    title: String(localized: L10n.Idols.songsEmptyTitle),
                    message: String(localized: L10n.Idols.songsEmptyMessage),
                    seed: seed,
                    brand: brandColor
                )
            }
        }
        .padding(.top, DS.sp4)
        // 節の顔ぶれが変わったら (初回読み込み・再読み込み)、選択が無効なら先頭節に戻す。
        .onChange(of: vm.originalSongSections.map(\.heading)) { _, headings in
            if let selectedSongSection, headings.contains(selectedSongSection) { return }
            selectedSongSection = vm.initialSongSectionHeading
        }
    }

    // MARK: - プロフィール

    @ViewBuilder
    private var profileBody: some View {
        VStack(spacing: DS.sp6) {
            if !vm.unitsWithSongs.isEmpty {
                VStack(alignment: .leading, spacing: DS.sp3) {
                    ImasSectionHeader(title: String(localized: L10n.Idols.units), count: "\(vm.unitsWithSongs.count)", tight: true)
                    FlowChips(units: vm.unitsWithSongs, seed: seed, brand: brandColor) { unit in
                        go(.unit(unit))
                    }
                }
                .padding(.horizontal, DS.sp5)
            }

            if !vm.unitsWithoutSongs.isEmpty {
                VStack(alignment: .leading, spacing: DS.sp3) {
                    Button {
                        withAnimation(.imasStandard) { showEmptyUnits.toggle() }
                    } label: {
                        HStack(spacing: DS.Space.gapTight) {
                            Text(String(localized: L10n.Idols.unitsWithoutSongs)).imasText(.sectionLabel)
                            Text("\(vm.unitsWithoutSongs.count)").imasText(.meta)
                            Spacer(minLength: DS.Space.gapTight)
                            ImasRowChevron()
                                .rotationEffect(.degrees(showEmptyUnits ? 90 : 0))
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if showEmptyUnits {
                        FlowChips(units: vm.unitsWithoutSongs, seed: seed, brand: brandColor) { unit in
                            go(.unit(unit))
                        }
                    }
                }
                .padding(.horizontal, DS.sp5)
            }

            ImasCardList {
                profileRows
            }
            .padding(.horizontal, DS.sp5)

            if let desc = idol.description, !desc.isEmpty {
                Text(desc)
                    .font(.imasSubhead)
                    .foregroundStyle(DS.ink2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, DS.sp5)
            }

            // 見た目・話し方・呼び方はプロフィールの下の方 (所属ユニット・項目の後) に置く (オーナー 2026-10-12)。
            VStack(spacing: DS.sp6) {
                lookSection
                speechSection
                callSection
            }
            .id("idol_profile_extras")

            gallerySection
        }
        .padding(.top, DS.sp4)
    }

    // MARK: - プロフィール: 見た目・話し方・呼び方 (組み立てはコア `idol_profile_extras`)

    /// 見た目。髪型が複数あるときは上で版を切り替える。髪型の札を押すと同じ髪型のアイドルへ。
    @ViewBuilder
    private var lookSection: some View {
        if let versions = vm.extras?.look.versions, !versions.isEmpty {
            let current = versions[min(lookVersion, versions.count - 1)]
            VStack(alignment: .leading, spacing: DS.sp3) {
                ImasSectionHeader(title: String(localized: L10n.Idols.look), count: versions.count == 1 && !current.label.isEmpty ? String(localized: L10n.Idols.lookHairstyle(label: current.label)) : nil, tight: true)
                if versions.count > 1 {
                    ImasSegmented(options: Array(versions.indices), selection: $lookVersion) { versions[$0].label }
                }
                ImasLookStub(
                    swatches: current.swatches.map { ImasLookStub.Swatch(hex: $0.hex, name: $0.name) },
                    swatchCaption: current.swatchCaption,
                    items: current.items.map { ImasLookStub.Item(label: $0.label, values: $0.values, opensList: $0.opensIdolList) },
                    onSelect: { _, value in go(.filteredIdols(.hairStyle(value))) }
                )
                .imasTabSwipe(selection: $lookVersion, options: Array(versions.indices))
            }
            .padding(.horizontal, DS.sp5)
        }
    }

    /// 話し方。一人称 (場面つき) と P の呼び方を掲示板に、下に性格と話し方の要約。
    @ViewBuilder
    private var speechSection: some View {
        if let speech = vm.extras?.speech {
            let columns = [
                ImasSpeechBoard.Column(title: String(localized: L10n.Common.callMatrixLegendFirstPerson), forms: speech.firstPerson.map { .init(text: $0.form, scene: $0.scene) }),
                ImasSpeechBoard.Column(title: String(localized: L10n.Idols.speechProducer), forms: speech.producerCall.map { .init(text: $0.form, scene: $0.scene) }),
            ].filter { !$0.forms.isEmpty }
            VStack(alignment: .leading, spacing: DS.sp3) {
                ImasSectionHeader(title: String(localized: L10n.Idols.speechTitle), tight: true)
                if !columns.isEmpty { ImasSpeechBoard(columns: columns) }
                if let notes = speech.toneNotes { ImasNote(notes) }
            }
            .padding(.horizontal, DS.sp5)
        }
    }

    /// 呼び方。双方向の先頭の数行 (ユニットの仲間が先) と「全員」。
    @ViewBuilder
    private var callSection: some View {
        if let calls = vm.extras?.calls, calls.total > 0 {
            VStack(alignment: .leading, spacing: DS.sp3) {
                ImasSectionHeader(String(localized: L10n.Idols.callsTitle), count: "\(calls.total)", style: .small, seeAllTitle: String(localized: L10n.Idols.callsSeeAll),
                                  seeAll: { go(.idolCalls(idol)) })
                ImasCardList {
                    ImasCallPairHeader(outgoingTitle: String(localized: L10n.Idols.callsOutgoingHeader(name: idol.shortName)), incomingTitle: String(localized: L10n.Idols.callsIncomingHeader(name: idol.shortName)))
                    ForEach(calls.preview, id: \.otherId) { pair in
                        ImasRowDivider(inset: DS.Space.gapLoose)
                        let other = vm.callPartners[pair.otherId]
                        Button {
                            if let other { go(.idol(other)) }
                        } label: {
                            ImasCallPairRow(
                                label: other?.shortName ?? pair.otherName,
                                name: pair.otherName,
                                seed: other?.color,
                                imageURL: imageService.imageURL(for: pair.otherId),
                                outgoing: pair.outgoing,
                                incoming: pair.incoming,
                                selfName: idol.name
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, DS.sp5)
        }
    }

    // MARK: - お題 (このアイドルが主役のみんなの投票)

    private var pollsBody: some View {
        PollSubjectSection(subjects: [PollSubject(kind: .idol, id: idol.id)])
            .padding(.top, DS.sp4)
            .padding(.horizontal, DS.sp5)
    }

    // MARK: - コミュニティ (投票の優勝経験 + タグ)

    @ViewBuilder
    private var communityBody: some View {
        VStack(spacing: DS.sp5) {
            PollAchievementBadges(entityId: idol.id)
            ImasSignInPrompt(message: String(localized: L10n.Idols.tagsSignIn))
            ArticleReadingSection(targetType: "idol", targetId: idol.id, title: idol.name, navigate: { go($0) })
            communityIdolTags
            personalIdolTags
            if !similarTagIdols.isEmpty { communitySimilarIdols }
        }
        .padding(.top, DS.sp4)
        .padding(.horizontal, DS.sp5)
        .task {
            await loadIdolTags()
            await loadSimilarIdols()
        }
        .sheet(isPresented: $showIdolTagPicker, onDismiss: { Task { await loadIdolTags() } }) {
            IdolTagPicker(idol: idol)
        }
        .sheet(isPresented: $showCommunityLoginPrompt) {
            LoginToEditSheet(onSignedIn: { if EditPermission.canEdit { showIdolTagPicker = true } })
        }
    }

    @ViewBuilder
    private var communityIdolTags: some View {
        VStack(alignment: .leading, spacing: DS.sp3) {
            HStack(alignment: .firstTextBaseline) {
                Text(String(localized: L10n.Songs.tag)).font(.imasTitle3.weight(.bold)).foregroundStyle(DS.ink)
                Spacer(minLength: 12)
                if EditPermission.showEditAffordance {
                    Button {
                        AppAnalytics.tap("idol_detail.tag_action")
                        startCommunityEdit { showIdolTagPicker = true }
                    } label: {
                        Label(String(localized: L10n.Songs.tag), systemImage: "plus")
                    }
                    .buttonStyle(.imas(.plain, size: .small))
                }
            }
            if let tagData = idolTagData, !tagData.tags.isEmpty {
                FlowLayout(spacing: DS.sp3) {
                    ForEach(tagData.tags) { tag in
                        let isMine = Set(tagData.myTagIds).contains(tag.id)
                        Button { sheetDestination = .idolTagDetail(tag) } label: {
                            ImasChip(text: "\(tag.name) \(tag.voteCount)",
                                     style: isMine ? .selected : .themed,
                                     seed: seed)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            if isMine {
                                Button(role: .destructive) {
                                    Task {
                                        try? await AppContainer.shared.communityTagWriting.removeIdolTag(idolId: idol.id, tagId: tag.id)
                                        await loadIdolTags()
                                    }
                                } label: { Label(String(localized: L10n.Idols.tagsRemove), systemImage: "tag.slash") }
                            }
                            Button { sheetDestination = .idolTagDetail(tag) } label: { Label(String(localized: L10n.Idols.tagsOpen), systemImage: "tag") }
                        }
                    }
                }
            } else {
                ImasEmptyState(systemImage: "tag", title: String(localized: L10n.Idols.tagsEmptyTitle),
                               message: String(localized: L10n.Idols.tagsEmptyMessage),
                               actionTitle: EditPermission.showEditAffordance ? String(localized: L10n.Idols.tagsAdd) : nil,
                               action: EditPermission.showEditAffordance ? { startCommunityEdit { showIdolTagPicker = true } } : nil,
                               seed: seed)
            }
        }
    }

    /// マイタグ (個人用タグ)。コミュニティタグと違いローカル専用・サーバー非送信。
    /// 見た目もコミュニティタグ (themed/selected の彩色チップ) とはっきり区別し、
    /// グレー系 + 鍵アイコンの neutral チップで「自分だけに見える」ことを示す。
    @ViewBuilder
    private var personalIdolTags: some View {
        let tags = personalTagService.tags(for: "idol", entityId: idol.id)
        VStack(alignment: .leading, spacing: DS.sp3) {
            VStack(alignment: .leading, spacing: DS.sp1) {
                HStack(spacing: DS.Space.gapTight) {
                    Image(systemName: "lock.fill").imasText(.note)
                    Text(String(localized: L10n.Units.detailPersonalTagsHeader)).imasText(.cardTitle)
                }
                Text(String(localized: L10n.Units.detailPersonalTagsCaption)).imasText(.note)
            }
            if !tags.isEmpty {
                FlowLayout(spacing: DS.sp3) {
                    ForEach(tags) { tag in
                        ImasChip(text: tag.tagName, systemImage: "lock.fill", style: .neutral)
                            .contextMenu {
                                Button(role: .destructive) {
                                    personalTagService.removeTag(entityType: "idol", entityId: idol.id, name: tag.tagName)
                                } label: { Label(String(localized: L10n.Units.detailPersonalTagsActionRemove), systemImage: "trash") }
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
        if personalTagService.addTag(entityType: "idol", entityId: idol.id, name: newPersonalTagName) {
            newPersonalTagName = ""
        }
    }

    /// 投稿/編集導線の共通ゲート (DetailSheet.startCommunityEdit と同じ方針)。
    private func startCommunityEdit(_ present: () -> Void) {
        if EditPermission.canEdit {
            present()
        } else if EditPermission.shouldPromptLogin {
            showCommunityLoginPrompt = true
        }
    }

    private func loadIdolTags() async {
        idolTagData = try? await AppContainer.shared.communityTagReading.idolTags(idolId: idol.id)
    }

    /// このアイドルが好きな人にはこれもおすすめ — タグが似ているアイドル (サーバ算出)。
    @ViewBuilder
    private var communitySimilarIdols: some View {
        VStack(alignment: .leading, spacing: DS.sp3) {
            VStack(alignment: .leading, spacing: DS.sp1) {
                Text(String(localized: L10n.Idols.similarTitle)).imasText(.cardTitle)
                Text(String(localized: L10n.Idols.similarCaption)).imasText(.note)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: DS.Space.gapLoose) {
                    ForEach(similarTagIdols) { other in
                        Button {
                            go(.idol(other))
                        } label: {
                            // metric の枠を借りて「タグ N 個一致」を名札の下段に出す。
                            ImasIdolCell(idol: other, isPick: false,
                                        metric: similarSharedTags[other.id].map { String(localized: L10n.Units.detailSimilarSharedTags(count: $0)) })
                                .frame(width: similarIdolCellWidth)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    /// タグ類似のおすすめアイドルをサーバから取得し、ローカル DB で Idol に解決する。
    /// 返却順 (共有タグ数の降順) を維持する。
    private func loadSimilarIdols() async {
        // サーバ (D1) には idols が無く外部ゲストを除けないので多めに頼み (件数はコア)、
        // 手元で除いて表示する数だけ選ぶ (選び方もコア)。
        guard let response = try? await AppContainer.shared.communityTagReading.similarIdolsByTags(
            idolId: idol.id, limit: Int(similarIdolsFetchLimit())
        ) else { return }
        let candidates = response.idols.map {
            SimilarIdolCandidate(idolId: $0.idolId, sharedTags: UInt32(clamping: $0.sharedTags))
        }
        guard !candidates.isEmpty,
              let picked = try? await AppContainer.shared.idolReading.similarIdols(from: candidates) else { return }
        similarSharedTags = Dictionary(response.idols.map { ($0.idolId, $0.sharedTags) }) { a, _ in a }
        similarTagIdols = picked
    }

    // MARK: - 画像ギャラリー (ユーザーがローカルに持たせる複数画像)

    private var gallerySection: some View {
        // Unit 詳細と共通の `GallerySectionView` (写真1枚目がアイコンになる・スライドショー対象の
        // 切り替えも idol kind では引き続き出す)。
        GallerySectionView(kind: .idol, entityId: idol.id, onChange: syncWidget)
    }

    /// ギャラリー変更後にウィジェットへ反映する (App Group ミラー + タイムライン再読込)。
    private func syncWidget() {
        Task { await WidgetImageBridge.sync(database: database) }
    }

    /// プロフィール行は整形 (「4月3日」「160cm」) も並べる判断も共有コアが持つ
    /// (`idolProfileRowsFromSource`)。ここは生の値を渡すだけ。
    ///
    /// 1 画面 = 1 呼び出し。行ごとに FFI を跨がない。
    private var profileRowModels: [ScreenRow] {
        idolProfileRowsFromSource(source: IdolProfileSource(
            nameKana: idol.nameKana,
            nameRomaji: idol.nameRomaji,
            birthday: idol.birthday,
            age: idol.age.map(Int64.init),
            height: idol.height,
            weight: idol.weight,
            bust: idol.bust,
            waist: idol.waist,
            hip: idol.hip,
            bloodType: idol.bloodType,
            constellation: idol.constellation,
            birthPlace: idol.birthPlace,
            handedness: idol.handedness,
            hobbies: idol.hobbies,
            talents: idol.talents,
            color: idol.color,
            attribute: idol.attribute,
            subAttribute: idol.subAttribute
        ))
    }

    /// コアの `RowAction` を iOS の操作に落とす。**遷移/複写の実行はこちらの責務**。
    ///
    /// `navigates` は「押せる見た目」(accent 文字色 + chevron) を出すか。
    /// 複写は押せるが行先が無いので、矢印を出すと嘘になる。
    private func profileRowTap(_ row: ScreenRow) -> (navigates: Bool, run: (() -> Void)?) {
        switch row.action {
        case let .filterByBirthMonth(month):
            return (true, { go(.filteredIdols(.birthMonth(Int(month)))) })
        // 属性の行は、サブ属性が分かるとき同じサブ属性のアイドル一覧へ。
        case let .filterBySubAttribute(subAttribute):
            return (true, { go(.filteredIdols(.subAttribute(id: subAttribute, label: idolSubAttributeFullName(subAttribute: subAttribute) ?? subAttribute))) })
        // カラーは押すと写せる (配信や実況で色コードを使う人が居る)。
        case RowAction.copyValue:
            return (false, { UIPasteboard.general.string = row.value })
        // 展開は ImasLabeledRow が自前の状態で行うので、行の action としては持たせない。
        case RowAction.toggleExpansion, RowAction.none:
            return (false, nil)
        }
    }

    @ViewBuilder
    private var profileRows: some View {
        let models = profileRowModels
        // label はコアが返す固定の見出しで重複しないため、そのまま同一性に使える。
        ForEach(Array(models.enumerated()), id: \.element.label) { idx, row in
            if idx > 0 { ImasRowDivider() }
            let tap = profileRowTap(row)
            let content = ImasLabeledRow(
                key: row.label,
                value: row.value,
                showChevron: tap.navigates,
                showSwatch: row.style == .colorSwatch,
                // 色コードは桁を揃えたいので ColorSwatch も等幅で出す。
                mono: row.style == .monospaced || row.style == .colorSwatch,
                tappable: tap.navigates,
                // 遷移/複写を持たない行 (よみ/趣味・特技 等) はタップで全文展開できるようにする。
                expandable: tap.run == nil,
                seed: seed,
                brand: brandColor
            )
            if let run = tap.run {
                Button(action: run) { content }.buttonStyle(.plain)
            } else {
                content
            }
        }
    }

    // MARK: - Shared rows

    /// 楽曲行 (現地回収✓ / 披露回数バッジ付き)。歌唱者アバターはこの画面では本人なので省略し、
    /// リードバー + ジャケ + 曲名 + ユニット名 + 回収マーク に集約する。
    /// 試聴 (タップで再生・停止) は `ArtworkImageView` 固有の機能で `ImasArtwork` にまだ無いため、
    /// ここは `ImasRow` の先頭を `.custom` で差し替えて組む (曲一覧領域の GAP 解消を待つ)。
    private func songRow(
        song: Song,
        detailLabel: String,
        performCount: Int?,
        action: @escaping () -> Void
    ) -> some View {
        let collected = markService.bool(.collected, entity: .song, id: song.id)
        let artURL = song.artworkUrl.flatMap { URL(string: $0) }
        let prevURL = song.previewUrl.flatMap { URL(string: $0) }
        return Button(action: action) {
            ImasRow(
                title: song.title,
                subtitle: detailLabel.isEmpty ? nil : detailLabel,
                leading: .custom(AnyView(
                    ArtworkImageView(url: artURL, size: 44, previewURL: prevURL, songTitle: song.title,
                                     songId: song.id, seed: seed ?? brandColor)
                ), width: 44),
                leadBar: ImasRowLeadBar(seed: seed, brand: brandColor),
                density: .compact
            ) {
                if let performCount {
                    HStack(spacing: DS.Space.gap) {
                        ImasMetric(value: "\(performCount)", unit: String(localized: L10n.Songs.timesUnit), size: .small)
                        // 聴いていない曲でも幅を取る (回数の位置がそろうように)。
                        ImasCheckSlot(isOn: collected, label: String(localized: L10n.Idols.collected))
                    }
                } else if collected {
                    ImasBadge(text: String(localized: L10n.Idols.collected), kind: .positive)
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarMenu: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                if EditPermission.showEditAffordance {
                    Button { startEdit() } label: {
                        Label(String(localized: L10n.Common.actionEdit), systemImage: "pencil")
                    }
                }
                NavigationLink {
                    EditHistoryView(recordType: "Idol", recordName: idol.id, title: idol.name)
                } label: {
                    Label(String(localized: L10n.Articles.bodyActionHistory), systemImage: "clock.arrow.circlepath")
                }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
        }
    }

    /// 編集導線。ログイン済みなら編集 sheet、未ログインならログイン誘導。
    private func startEdit() {
        if EditPermission.canEdit {
            editIdol = idol
        } else {
            showLoginPrompt = true
        }
    }

}

// MARK: - ユニット chips (折返しレイアウト)

/// 所属ユニットを themed チップで折返し表示。タップでユニット詳細シートへ。
private struct FlowChips: View {
    let units: [Unit]
    var seed: String?
    var brand: String?
    let onTap: (Unit) -> Void

    var body: some View {
        IdolFlowLayout(spacing: DS.sp2) {
            ForEach(units) { unit in
                Button { onTap(unit) } label: {
                    ImasChip(text: unit.displayName, style: .themed, seed: seed, brand: brand)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// 単純な折返しレイアウト (iOS16+ Layout)。
private struct IdolFlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0
        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x + size.width > maxWidth, x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: maxWidth == .infinity ? x : maxWidth, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        let maxWidth = bounds.width
        var x: CGFloat = bounds.minX, y: CGFloat = bounds.minY, rowHeight: CGFloat = 0
        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x + size.width > bounds.minX + maxWidth, x > bounds.minX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            sub.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
