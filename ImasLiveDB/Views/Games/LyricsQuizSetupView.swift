import SwiftUI

/// 歌詞クイズの出題形式 (保存値)。コアの `LyricsQuizMode` と 1:1。
/// rawValue は AppStorage の永続値なので変更しない。
enum LyricsQuizModeSetting: String, CaseIterable, Identifiable {
    case title
    case nextLine

    var id: String { rawValue }

    var core: LyricsQuizMode {
        switch self {
        case .title:    return .title
        case .nextLine: return .nextLine
        }
    }

    var label: String {
        switch self {
        case .title:    return String(localized: L10n.Games.lyricsModeTitle)
        case .nextLine: return String(localized: L10n.Games.lyricsModeNext)
        }
    }

    var blurb: String {
        switch self {
        case .title:    return String(localized: L10n.Games.lyricsModeTitleNote)
        case .nextLine: return String(localized: L10n.Games.lyricsModeNextNote)
        }
    }

    var systemImage: String {
        switch self {
        case .title:    return "music.note"
        case .nextLine: return "text.line.first.and.arrowtriangle.forward"
        }
    }
}

/// 同梱 SQLite の曲 → 歌詞クイズの母集団に渡す射影。出題設定画面の見積りとゲーム本体が
/// 同じ母集団を見るよう、変換はこの 1 か所に置く。どの曲に歌詞があるかはサーバの
/// 公開曲 id と突き合わせてコアが決める。
func lyricsQuizSongRefs(_ songs: [SongWithArtists]) -> [LyricsQuizSongRef] {
    songs.map { LyricsQuizSongRef(id: $0.song.id, brandId: $0.song.brandId ?? "") }
}

/// 歌詞クイズの出題設定画面。形式とブランドを選んでから開始する。設定は AppStorage で保持する。
///
/// 母集団は「歌詞を公開している曲」なので、サーバの公開曲一覧 (`GET /lyrics/published`、
/// 本文は含まない) が要る。オフラインでは始められないので、その旨を出して再試行させる。
struct LyricsQuizSetupView: View {

    @AppStorage("lyricsQuizBrandIds") private var brandIdsRaw: String = ""
    @AppStorage("lyricsQuizMode") private var modeRaw: String = LyricsQuizModeSetting.title.rawValue

    @State private var brands: [Brand] = []
    @State private var selectedBrandIds: Set<String> = []
    @State private var songs: [SongWithArtists] = []
    @State private var publishedIds: [String]?
    @State private var loadFailed = false
    @State private var estimate = LyricsQuizPoolEstimate(songCount: 0, isSufficient: false)
    @State private var isLoading = true
    @State private var navigateToGame = false

    private var mode: LyricsQuizModeSetting {
        get { LyricsQuizModeSetting(rawValue: modeRaw) ?? .title }
        nonmutating set { modeRaw = newValue.rawValue }
    }
    private var canStart: Bool { !isLoading && publishedIds != nil && estimate.isSufficient }

    var body: some View {
        ImasPage {
            ImasSetupHeader(systemImage: "text.quote", title: String(localized: L10n.Games.lyricsTitle),
                            message: String(localized: L10n.Games.lyricsLead))
            modeSection
            ImasSection(String(localized: L10n.Games.setupBrands), style: .small, footer: String(localized: L10n.Games.setupBrandsFooter),
                       actionTitle: selectedBrandIds.isEmpty ? nil : String(localized: L10n.Games.setupBrandsReset),
                       onAction: selectedBrandIds.isEmpty ? nil : {
                           withAnimation(.easeInOut(duration: 0.15)) { selectedBrandIds = [] }
                       }) {
                ImasBrandPicker(brands: brands, selection: $selectedBrandIds)
            }
            ImasCandidateCount(count: publishedIds == nil ? nil : Int(estimate.songCount),
                               unit: String(localized: L10n.Games.unitSongs), label: String(localized: L10n.Games.setupPool), note: String(localized: L10n.Games.lyricsPoolNote),
                               isLoading: isLoading, loadingText: String(localized: L10n.Games.lyricsCounting))
            if !isLoading && loadFailed {
                ImasNotice(kind: .error, message: String(localized: L10n.Games.lyricsLoadFailed),
                           actionTitle: String(localized: L10n.Common.actionRetry), actionSystemImage: "arrow.clockwise") { Task { await load() } }
            } else if !isLoading && !estimate.isSufficient {
                ImasNotice(kind: .warning,
                           message: String(localized: L10n.Games.lyricsNeedMore(count: Int(lyricsQuizMinimumPool()))))
            }
            ImasButton(title: String(localized: L10n.Games.setupStart), systemImage: "play.fill", role: .primary, size: .large) {
                AppAnalytics.tap("lyrics_quiz_setup.start_\(mode.rawValue)")
                navigateToGame = true
            }
            .disabled(!canStart)
            JASRACLicenseNotice(placement: .lyrics)
                .frame(maxWidth: .infinity)
        }
        .navigationTitle(String(localized: L10n.Games.lyricsTitle))
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $navigateToGame) {
            LyricsQuizView(mode: mode.core, songs: songs, publishedSongIds: publishedIds ?? [],
                           selectedBrandIds: selectedBrandIds)
        }
        .task {
            selectedBrandIds = Set(quizBrandIdsDecode(raw: brandIdsRaw))
            await load()
        }
        .onChange(of: selectedBrandIds) { _, newValue in
            brandIdsRaw = quizBrandIdsEncode(brandIds: Array(newValue))
            refreshEstimate()
        }
        .trackScreen("lyrics_quiz_setup")
    }

    // MARK: - 形式

    private var modeSection: some View {
        VStack(alignment: .leading, spacing: DS.Space.header) {
            ImasSectionHeader(title: String(localized: L10n.Games.setupFormat), tight: true)
            ImasChoiceCards(
                choices: LyricsQuizModeSetting.allCases.map {
                    .init(value: $0, title: $0.label, systemImage: $0.systemImage, subtitle: $0.blurb)
                },
                selection: Binding(
                    get: { mode },
                    set: { newValue in
                        AppAnalytics.tap("lyrics_quiz_setup.mode_\(newValue.rawValue)")
                        mode = newValue
                    }
                )
            )
        }
    }

    // MARK: - Data

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        loadFailed = false
        if brands.isEmpty {
            brands = (try? await AppContainer.shared.brandReading.brands()) ?? []
        }
        if songs.isEmpty {
            songs = (try? await AppContainer.shared.songReading.songs(
                filter: SongSearchFilter(), sortOrder: .titleKana, ascending: nil)) ?? []
        }
        do {
            publishedIds = try await AppContainer.shared.lyricsQuizReading.publishedSongIds()
        } catch {
            publishedIds = nil
            loadFailed = true
        }
        refreshEstimate()
    }

    private func refreshEstimate() {
        estimate = lyricsQuizPoolEstimate(songs: lyricsQuizSongRefs(songs),
                                          publishedSongIds: publishedIds ?? [],
                                          selectedBrandIds: Array(selectedBrandIds))
    }
}
