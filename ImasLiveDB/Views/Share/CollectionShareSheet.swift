import OSLog
import SwiftUI

/// 回収をシェアする画面。回収率の 1 枚と未回収の一覧 (最大 3 枚) から画像を選び、
/// 一覧を Web で見られるリンクを付けて共有する。
///
/// リンクはログインしているときだけ。サーバーに置くのは未回収の曲と数だけで、参加した公演は送らない。
/// 名前は「名前を出す」をオンにしたときだけ、画像とリンク先に出る。
struct CollectionShareSheet: View {
    typealias Scope = UncollectedSongsView.Scope

    /// 開いたときに選んでおく範囲。無ければ担当のオリ曲 (担当がいなければ全ブランド)。
    var initialScope: Scope?

    @State private var stats: CollectionShareStats?
    @State private var scope: Scope = .all
    @State private var list: UncollectedShareList?
    @State private var failed = false
    /// 外した画像 (0 = 回収率、1〜 = 一覧の n 枚目)。
    @State private var unselected: Set<Int> = []
    @State private var withLink = true
    @State private var withName = false
    @State private var isSharing = false
    @State private var errorMessage: String?
    /// 同じ中身でもう一度押したときに、リンクを作り直さない。
    @State private var made: (json: String, link: CollectionShareLink)?

    private var auth: AuthService { .shared }
    private var userName: String? { auth.userName.flatMap { $0.isEmpty ? nil : $0 } }
    private var linkOn: Bool { withLink && auth.isSignedIn }
    private var cardCount: Int { 1 + (list?.layout.pages.count ?? 0) }
    private var selected: [Int] { (0..<cardCount).filter { !unselected.contains($0) } }

    private var scopes: [Scope] {
        guard let stats else { return [] }
        return (stats.picks.isEmpty ? [] : [.myPick]) + stats.brands.map { .brand(id: $0.id, name: $0.name, color: $0.color) } + [.all]
    }

    private var note: String {
        let date = Date.now.formatted(Date.FormatStyle(date: .long, time: .omitted, timeZone: TimeZone(identifier: "Asia/Tokyo") ?? .current))
        return [withName ? userName : nil, date].compactMap { $0 }.joined(separator: "　")
    }

    var body: some View {
        ShareCardSheet(title: String(localized: L10n.Stats.shareTitle), screenName: "collection_share") {
            if let stats, let list {
                VStack(spacing: DS.Space.section) {
                    tiles(stats: stats, list: list)
                    options
                    ImasButton(title: actionTitle, systemImage: "square.and.arrow.up", role: .primary, size: .large, isLoading: isSharing) {
                        Task { await share(stats: stats, list: list) }
                    }
                    .disabled(isSharing || (selected.isEmpty && !linkOn))
                }
            } else if failed {
                ImasEmptyState(.failed, title: String(localized: L10n.Stats.uncollectedFailed), message: String(localized: L10n.Stats.uncollectedFailedMessage))
            } else {
                ImasInlineLoading()
            }
        }
        .task { await start() }
        .task(id: scope) { if stats != nil { await loadList() } }
        .imasErrorAlert(String(localized: L10n.Stats.shareTitle), message: $errorMessage)
    }

    // MARK: - 画像

    private func tiles(stats: CollectionShareStats, list: UncollectedShareList) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: DS.Space.gapLoose) {
                ForEach(0..<cardCount, id: \.self) { i in
                    ImasYearShareTile(
                        title: i == 0 ? String(localized: L10n.Stats.shareImageRate) : String(localized: L10n.Stats.shareImageUncollected(name: list.name)),
                        isSelected: !unselected.contains(i),
                        onBoard: false,
                        canvas: CGSize(width: ShareCard.portrait.width, height: ShareCard.portrait.height),
                        onToggle: { toggle(i) },
                        onOpen: { toggle(i) }
                    ) {
                        card(i, stats: stats, list: list)
                    }
                    .containerRelativeFrame(.horizontal, count: 2, spacing: DS.Space.gapLoose)
                }
            }
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
    }

    @ViewBuilder
    private func card(_ i: Int, stats: CollectionShareStats, list: UncollectedShareList) -> some View {
        if i == 0 {
            CollectionRateCard(stats: stats, note: note)
        } else {
            UncollectedListCard(list: list, pageIndex: i - 1, note: note)
        }
    }

    private func toggle(_ i: Int) {
        if unselected.remove(i) == nil { unselected.insert(i) }
    }

    // MARK: - 選ぶもの

    private var options: some View {
        ImasCardList {
            ImasMenuRow(title: String(localized: L10n.Stats.shareScope), options: scopes, selection: $scope, label: \.name)
            ImasRowDivider(inset: DS.Space.rowH)
            if auth.isSignedIn {
                ImasToggleRow(title: String(localized: L10n.Stats.shareLink), subtitle: String(localized: L10n.Stats.shareLinkNote),
                              subtitleLineLimit: 4, isOn: $withLink)
                ImasRowDivider(inset: DS.Space.rowH)
                if userName != nil {
                    ImasToggleRow(title: String(localized: L10n.Stats.shareName), subtitle: String(localized: L10n.Stats.shareNameNote),
                                  subtitleLineLimit: 4, isOn: $withName)
                    ImasRowDivider(inset: DS.Space.rowH)
                }
                NavigationLink {
                    CollectionShareLinksView(names: Dictionary(uniqueKeysWithValues: (stats?.brands ?? []).map { ($0.id, $0.name) }))
                } label: {
                    ImasNavRow(title: String(localized: L10n.Stats.shareLinks))
                }
                .buttonStyle(.imasRow)
            } else {
                ImasNote(String(localized: L10n.Stats.shareLinkSignedOut))
                    .padding(.horizontal, DS.Space.rowH)
                    .padding(.vertical, DS.Space.gapLoose)
            }
        }
    }

    private var actionTitle: String {
        let n = selected.count
        if n == 0 { return String(localized: L10n.Stats.shareActionLink) }
        return linkOn ? String(localized: L10n.Stats.shareActionBoth(count: n)) : String(localized: L10n.Stats.shareActionImages(count: n))
    }

    // MARK: - 読み込み・共有

    private func start() async {
        guard stats == nil else { return }
        guard let loaded = await CollectionShareStats.load() else {
            failed = true
            return
        }
        stats = loaded
        let first = initialScope ?? (loaded.picks.isEmpty ? .all : .myPick)
        // 範囲が変わらないと下の `.task(id:)` が走らないので、ここで 1 回読む。
        if first == scope { await loadList() } else { scope = first }
    }

    private func loadList() async {
        do {
            let result = try await AppContainer.shared.statsReading.uncollectedSongs(
                collectedSongIds: UserMarkService.shared.autoCollectedSongIds(), scope: scope.core)
            guard !Task.isCancelled else { return }
            let colors: [String?] = if case let .brand(_, _, color) = scope { [color] } else { stats?.bandColors ?? [] }
            list = UncollectedShareList(name: scope.name, colors: colors, list: result)
            unselected = []
            failed = false
            #if DEBUG
            exportIfRequested()
            #endif
        } catch is CancellationError {
        } catch {
            Logger.database.error("load_failed collection_share: \(error.localizedDescription)")
            failed = true
        }
    }

    private func share(stats: CollectionShareStats, list: UncollectedShareList) async {
        isSharing = true
        defer { isSharing = false }
        AppAnalytics.tap("collection_share.share")
        let images = selected.compactMap { ShareCardRenderer.render(card($0, stats: stats, list: list)) }
        guard images.count == selected.count else {
            errorMessage = String(localized: L10n.Events.shareRenderFailedMessage)
            return
        }
        var text = "#アイドルライブDB"
        if linkOn {
            guard let url = await makeLink() else { return }
            text += "\n\(url)"
        }
        SystemShare.present(items: images.map { ShareCardImageSource($0) } + [text])
    }

    private func makeLink() async -> String? {
        do {
            let json = try await AppContainer.shared.statsReading.collectionShareJson(
                collectedSongIds: UserMarkService.shared.autoCollectedSongIds(), scope: scope.core, showName: withName)
            if let made, made.json == json { return made.link.url }
            let link = try await CollectionShareAPI.create(json: json)
            made = (json, link)
            return link.url
        } catch CollectionShareAPI.Failure.full {
            errorMessage = String(localized: L10n.Stats.shareLinkFull)
        } catch {
            errorMessage = String(localized: L10n.Stats.shareLinkFailed)
        }
        return nil
    }

    #if DEBUG
    /// 画像を Documents/collection_share/ に書き出す (`COLLECTION_SHARE_EXPORT=1`。シミュレータで見た目を確かめるため)。
    private func exportIfRequested() {
        guard ProcessInfo.processInfo.environment["COLLECTION_SHARE_EXPORT"] == "1", let stats, let list else { return }
        let dir = URL.documentsDirectory.appending(path: "collection_share")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for i in 0..<cardCount {
            try? ShareCardRenderer.render(card(i, stats: stats, list: list))?.pngData()?.write(to: dir.appending(path: "\(i + 1).png"))
        }
    }
    #endif
}

/// シェアしたリンクの一覧。ここから消せる。
struct CollectionShareLinksView: View {
    /// ブランドの id → 短い名前。
    let names: [String: String]

    @State private var links: [CollectionShareLink]?
    @State private var failed = false
    @State private var deleting: Set<String> = []
    @State private var asking: CollectionShareLink?
    @State private var errorMessage: String?

    var body: some View {
        ImasPage {
            if let links {
                if links.isEmpty {
                    ImasCard { ImasEmptyState(systemImage: "link", title: String(localized: L10n.Stats.shareLinksEmpty)) }
                } else {
                    ImasSection(String(localized: L10n.Stats.shareLinks), count: String(localized: L10n.Stats.shareLinksCount(count: links.count)),
                                style: .small, footer: String(localized: L10n.Stats.shareLinksNote)) {
                        ImasCardList(links) { row($0) }
                    }
                }
            } else if failed {
                ImasCard { ImasEmptyState(.failed, title: String(localized: L10n.Stats.shareLinksFailed)) }
            } else {
                ImasInlineLoading()
            }
        }
        .navigationTitle(String(localized: L10n.Stats.shareLinks))
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .confirmationDialog(asking.map(title) ?? "", isPresented: Binding(get: { asking != nil }, set: { if !$0 { asking = nil } }),
                            titleVisibility: .visible, presenting: asking) { link in
            Button(String(localized: L10n.Stats.shareLinksDelete), role: .destructive) { Task { await delete(link) } }
        } message: { _ in
            Text(String(localized: L10n.Stats.shareLinksNote))
        }
        .imasErrorAlert(String(localized: L10n.Stats.shareTitle), message: $errorMessage)
        .trackScreen("collection_share_links")
    }

    private func row(_ link: CollectionShareLink) -> some View {
        HStack(spacing: DS.Space.gap) {
            if let url = URL(string: link.url) {
                Link(destination: url) {
                    ImasNavRow(title: title(link), subtitle: subtitle(link), showsChevron: false)
                }
                .buttonStyle(.imasRow)
            }
            ImasButton(title: String(localized: L10n.Stats.shareLinksDelete), role: .destructive, size: .small,
                       isLoading: deleting.contains(link.id)) {
                asking = link
            }
            .padding(.trailing, DS.Space.rowH)
        }
    }

    private func title(_ link: CollectionShareLink) -> String {
        let name = switch link.scopeKind {
        case "all": String(localized: L10n.Stats.scopeAllBrands)
        case "myPick": String(localized: L10n.Stats.scopeMyPick)
        default: link.brandId.flatMap { names[$0] } ?? ""
        }
        return String(localized: L10n.Stats.uncollectedTitleCount(name: name, count: Int(link.uncollected)))
    }

    private func subtitle(_ link: CollectionShareLink) -> String {
        [link.date.replacingOccurrences(of: "-", with: "/"), link.showName ? String(localized: L10n.Stats.shareLinksNamed) : nil]
            .compactMap { $0 }.joined(separator: " ・ ")
    }

    private func load() async {
        do {
            links = try await CollectionShareAPI.mine()
        } catch {
            failed = true
        }
    }

    private func delete(_ link: CollectionShareLink) async {
        deleting.insert(link.id)
        defer { deleting.remove(link.id) }
        do {
            try await CollectionShareAPI.delete(id: link.id)
            links?.removeAll { $0.id == link.id }
        } catch {
            errorMessage = String(localized: L10n.Stats.shareLinksDeleteFailed)
        }
    }
}
