import os
import SwiftUI

/// 未回収曲の一覧 (回収ダッシュボードのブランド別の回収率のバー・「すべて見る」の先)。
///
/// 数え方は原曲単位 (imas-core `uncollected_songs`)。いま回収できる曲 (披露済み) と、
/// まだ披露されていない曲を分けて並べ、ver 違いは原曲の行の下にたたむ。
struct UncollectedSongsView: View {
    enum Scope: Hashable {
        /// ブランドを問わない全曲。
        case all
        /// 根の曲がこのブランドのもの。
        case brand(id: String, name: String, color: String?)
        /// 担当のオリ曲。
        case myPick

        @MainActor
        var core: CollectionScope {
            switch self {
            case .all: .all
            case let .brand(id, _, _): .brand(brandId: id)
            case .myPick: .myPick(idolIds: Array(UserMarkService.shared.allMarked(kind: .myPick, entity: .idol)))
            }
        }

        /// 題に出す名前 (「学マス」「担当のオリ曲」「全ブランド」)。
        var name: String {
            switch self {
            case .all: String(localized: L10n.Stats.scopeAllBrands)
            case let .brand(_, name, _): name
            case .myPick: String(localized: L10n.Stats.scopeMyPick)
            }
        }
    }

    let scope: Scope

    @Environment(AppDatabase.self) private var database
    @State private var list: UncollectedSongList?
    @State private var failed = false
    @State private var brands: [Brand] = []
    @State private var expanded: Set<String> = []
    @State private var selectedSong: Song?
    @State private var showShare = false

    var body: some View {
        ImasPage {
            if let list {
                summary(list)
                if list.uncollectedCount == 0 {
                    ImasCard {
                        ImasEmptyState(systemImage: "checkmark.seal", title: String(localized: L10n.Stats.uncollectedComplete),
                                       message: String(localized: L10n.Stats.uncollectedCompleteMessage))
                    }
                } else {
                    if !list.performed.isEmpty {
                        ImasSection(String(localized: L10n.Stats.uncollectedPerformed), count: String(localized: L10n.Stats.songCount(songs: list.performed.count)), style: .small,
                                    footer: String(localized: L10n.Stats.uncollectedPerformedFooter)) {
                            songList(list.performed)
                        }
                    }
                    if !list.unperformed.isEmpty {
                        ImasSection(String(localized: L10n.Stats.uncollectedUnperformed), count: String(localized: L10n.Stats.songCount(songs: list.unperformed.count)), style: .small,
                                    footer: String(localized: L10n.Stats.uncollectedUnperformedFooter)) {
                            songList(list.unperformed)
                        }
                    }
                }
            } else if failed {
                ImasCard {
                    ImasEmptyState(.failed, title: String(localized: L10n.Stats.uncollectedFailed), message: String(localized: L10n.Stats.uncollectedFailedMessage))
                }
            } else {
                ImasInlineLoading()
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .sheet(item: $selectedSong) { song in
            DetailSheetView(destination: .song(song))
                .environment(database)
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ImasToolbarButton(systemImage: "square.and.arrow.up", label: String(localized: L10n.Stats.shareTitle)) {
                    showShare = true
                }
                .disabled(list == nil)
            }
        }
        .sheet(isPresented: $showShare) {
            CollectionShareSheet(initialScope: scope)
        }
        .trackScreen("uncollected_songs")
    }

    // MARK: - 上の回収率

    private func summary(_ list: UncollectedSongList) -> some View {
        let p = list.progress
        return VStack(alignment: .leading, spacing: DS.Space.gap) {
            ImasBoard(cells: [
                .init(value: "\(p.collected)/\(p.total)", unit: String(localized: L10n.Stats.unitSongs), label: String(localized: L10n.Stats.uncollectedAllPercent(percent: Self.percent(p.fraction)))),
                .init(value: "\(p.performedCollected)/\(p.performedTotal)", unit: String(localized: L10n.Stats.unitSongs),
                      label: String(localized: L10n.Stats.uncollectedPerformedPercent(percent: Self.percent(p.performedFraction)))),
            ])
            ImasNote(String(localized: L10n.Stats.uncollectedVariantsNote))
            if scope == .myPick {
                // 担当のオリ曲の線引きはコア (`collection_dashboard` の pick_roots)。
                ImasNote(String(localized: L10n.Stats.uncollectedMyPickNote))
            }
        }
    }

    private static func percent(_ fraction: Double) -> Int { Int((fraction * 100).rounded()) }

    // MARK: - 曲の一覧

    private func songList(_ rows: [UncollectedSong]) -> some View {
        ImasCardList(rows) { item in
            VStack(alignment: .leading, spacing: 0) {
                Button {
                    selectedSong = item.song
                } label: {
                    ImasSongRow(
                        song: item.song,
                        subtitle: subtitle(item.song),
                        playsPreview: false,
                        trailing: .custom(AnyView(UncollectedFrequencyBadge(item: item)))
                    )
                }
                .buttonStyle(.imasRow)
                if !item.variants.isEmpty {
                    variants(item)
                }
            }
        }
    }

    @ViewBuilder
    private func variants(_ item: UncollectedSong) -> some View {
        let isExpanded = Binding(
            get: { expanded.contains(item.id) },
            set: { open in
                if open { expanded.insert(item.id) } else { expanded.remove(item.id) }
            }
        )
        ImasRowDivider(inset: DS.Space.rowH)
        ImasDisclosureRow(title: String(localized: L10n.Stats.variants), count: String(localized: L10n.Stats.variantsUncollected(count: item.variants.count)), isExpanded: isExpanded)
        if isExpanded.wrappedValue {
            ForEach(item.variants) { variant in
                Button {
                    selectedSong = variant.song
                } label: {
                    ImasSongRow(
                        song: variant.song,
                        playsPreview: false,
                        trailing: variant.playCount > 0
                            ? .metric("\(variant.playCount)", unit: String(localized: L10n.Stats.unitPerformed))
                            : .badge(ImasBadge(text: String(localized: L10n.Stats.unperformed), kind: .negative)),
                        density: .compact
                    )
                }
                .buttonStyle(.imasRow)
                .environment(\.imasRowPosition, .following)
            }
        }
    }

    /// 行の副題。ブランドで絞った一覧では歌唱者 (既定)、それ以外はブランド名。
    private func subtitle(_ song: Song) -> String? {
        if case .brand = scope { return nil }
        guard let brandId = song.brandId else { return nil }
        return brands.first(where: { $0.id == brandId })?.shortName
    }

    private var title: String {
        let name = scope.name
        guard let list else { return String(localized: L10n.Stats.uncollectedTitle(name: name)) }
        return String(localized: L10n.Stats.uncollectedTitleCount(name: name, count: list.uncollectedCount))
    }

    // MARK: - 読み込み

    private func load() async {
        do {
            brands = (try? await AppContainer.shared.brandReading.songBrands()) ?? []
            list = try await AppContainer.shared.statsReading.uncollectedSongs(
                collectedSongIds: UserMarkService.shared.autoCollectedSongIds(), scope: scope.core)
            failed = false
            #if DEBUG
            // シミュレータで ver 違いを開いた形を撮るため (`UNCOLLECTED_EXPAND_FIRST=1`)。
            if ProcessInfo.processInfo.environment["UNCOLLECTED_EXPAND_FIRST"] == "1",
               let first = list?.performed.first(where: { !$0.variants.isEmpty }) {
                expanded.insert(first.id)
            }
            #endif
        } catch {
            Logger.database.error("load_failed uncollected_songs: \(error.localizedDescription)")
            failed = true
        }
    }
}

/// 未回収曲の披露頻度の札と披露回数 (回収ダッシュボードと未回収一覧で共有)。
/// 定番=attention(墨の線)、ときどき=neutral(灰)、レア/未披露=negative(薄字)。
struct UncollectedFrequencyBadge: View {
    let item: UncollectedSong

    var body: some View {
        VStack(alignment: .trailing, spacing: DS.Space.gapTight) {
            ImasBadge(text: item.frequencyLabel, kind: kind)
            if item.playCount > 0 {
                ImasMetric(value: "\(item.playCount)", unit: String(localized: L10n.Stats.unitPerformed), size: .small)
            }
        }
    }

    private var kind: ImasBadge.Kind {
        switch item.frequency {
        case .staple: .attention
        case .sometimes: .neutral
        case .rare, .never: .negative
        }
    }
}
