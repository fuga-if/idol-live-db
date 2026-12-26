import SwiftUI

/// 歌詞の投稿状況 (プロデュース → みんな → 歌詞の投稿状況)。
///
/// 歌詞が公開された曲が、投稿できる曲のうち何曲あるかを全体とブランド別に出して、投稿を呼びかける。
/// どの曲に歌詞があるかは端末に無いので、サーバの公開曲 id (`GET /lyrics/published`、本文なし) を取り、
/// 数えるのはコア (`lyric_coverage`) に任せる。
///
/// 「歌詞あり」の数とブランドの行を押すと、その歌詞のある曲の一覧が開く (一覧の母集合もコアの
/// `lyric_song_ids` で、出ている数と行数が一致する)。
struct LyricCoverageView: View {
    @Environment(AppDatabase.self) private var database

    @State private var coverage: LyricCoverageRecord?
    /// 直近に取れた公開曲 id。一覧を開くときに取り直さない。
    @State private var publishedIds: [String] = []
    @State private var loadFailed = false
    @State private var isLoading = true
    @State private var sheetDestination: DetailDestination?

    var body: some View {
        ImasPage {
            if isLoading && coverage == nil {
                ImasInlineLoading()
            } else if let coverage {
                summarySection(coverage)
                coverageSection(coverage)
                shareSection(coverage)
            }
            if !isLoading && loadFailed {
                ImasNotice(kind: .error, message: String(localized: L10n.Songs.coverageFailed),
                           actionTitle: String(localized: L10n.Common.actionRetry), actionSystemImage: "arrow.clockwise") { Task { await load() } }
            }
        }
        .navigationTitle(String(localized: L10n.Songs.coverageTitle))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $sheetDestination) { dest in
            DetailSheetView(destination: dest)
                .environment(database)
        }
        .task { await load() }
        .refreshable { await load() }
        .trackScreen("lyric_coverage")
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let ids = try await AppContainer.shared.lyricsQuizReading.publishedSongIds()
            coverage = try await AppContainer.shared.statsReading.lyricCoverage(publishedSongIds: ids)
            publishedIds = ids
            loadFailed = false
        } catch {
            loadFailed = true
        }
    }

    /// 歌詞のある曲の一覧を開く。`brand` が nil なら全ブランド (並びは 50 音)。
    private func openSongs(brand: BrandLyricCoverageRecord?) {
        AppAnalytics.tap(brand == nil ? "lyric_coverage.songs_all" : "lyric_coverage.songs_brand")
        Task {
            guard let ids = try? await AppContainer.shared.statsReading.lyricSongIds(
                publishedSongIds: publishedIds, brandId: brand?.brandId), !ids.isEmpty else { return }
            let title = brand.map { String(localized: L10n.Songs.coverageSongsBrand(brand: $0.shortName)) } ?? String(localized: L10n.Songs.coverageSongs)
            sheetDestination = .filteredSongs(.songIds(ids, title: title))
        }
    }

    private static func percent(_ ratio: Double) -> String {
        String(format: "%.1f%%", ratio * 100)
    }

    // MARK: - サマリ

    private func summarySection(_ c: LyricCoverageRecord) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.gap) {
            ImasStatGrid(columns: 3) {
                Button { openSongs(brand: nil) } label: {
                    ImasStatTile(systemImage: "text.quote", value: "\(c.published)", unit: String(localized: L10n.Songs.song), label: String(localized: L10n.Songs.coverageWithLyrics),
                                 tappable: c.published > 0)
                }
                .buttonStyle(.plain)
                .disabled(c.published == 0)
                ImasStatTile(systemImage: "music.note.list", value: "\(c.eligible)", unit: String(localized: L10n.Songs.song), label: String(localized: L10n.Songs.coverageEligible))
                ImasStatTile(systemImage: "chart.bar.fill", value: Self.percent(c.coverage), label: String(localized: L10n.Songs.coverageRate))
            }
            VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                Text(String(localized: L10n.Songs.coverageNotePost))
                Text(String(localized: L10n.Songs.coverageNoteEligible))
            }
            .imasText(.meta)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - ブランド別

    private func coverageSection(_ c: LyricCoverageRecord) -> some View {
        ImasSection(String(localized: L10n.Songs.coverageByBrand), style: .small,
                    footer: String(localized: L10n.Songs.coverageByBrandNote)) {
            ImasCard {
                VStack(spacing: 0) {
                    ForEach(c.brands, id: \.brandId) { b in
                        Button { openSongs(brand: b) } label: {
                            ImasStatBar(label: b.shortName, value: "\(b.published)/\(b.eligible)",
                                        percent: b.coverage * 100, seed: b.color, valueWidth: 64,
                                        tappable: b.published > 0)
                        }
                        .buttonStyle(.plain)
                        .disabled(b.published == 0)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func shareSection(_ c: LyricCoverageRecord) -> some View {
        if c.published > 0 {
            ImasSection(String(localized: L10n.Songs.coverageShare), style: .small, footer: String(localized: L10n.Songs.coverageShareNote(total: Int(c.published)))) {
                ImasCard {
                    VStack(spacing: 0) {
                        ForEach(c.brands.filter { $0.published > 0 }, id: \.brandId) { b in
                            ImasStatBar(label: b.shortName, value: Self.percent(b.share),
                                        percent: b.share * 100, seed: b.color, valueWidth: 64)
                        }
                    }
                }
            }
        }
    }
}
