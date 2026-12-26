import SwiftUI
import MusicKit

struct IntroGameSetupView: View {
    @Environment(AppDatabase.self) private var database

    /// 曲一覧の絞り込みをそのまま出題プールにする場合のプリセット (nil ならブランド選択)。
    var presetPool: [Song]? = nil
    var presetLabel: String? = nil

    /// 設定画面内で「絞り込んで出題」から曲一覧を開いて選び直したプリセット。
    @State private var pickedPool: [Song]? = nil
    @State private var pickedLabel: String? = nil

    /// 遷移中か。子が dismiss() したときに route を倒すための橋渡し。
    private var isPushingRoute: Binding<Bool> {
        Binding(
            get: { pushedRoute != nil },
            set: { if !$0 { pushedRoute = nil } }
        )
    }

    /// 実際に使う出題範囲 (アプリ内で選び直したものを優先)。
    private var effectivePool: [Song]? { pickedPool ?? presetPool }
    private var effectiveLabel: String? { pickedLabel ?? presetLabel }

    @State private var session = IntroGameSession()
    @State private var partySession = IntroPartySession()
    /// 結果画面の「ホームに戻る」を Game 経由で受け取るシグナル。
    @State private var exitSignal = IntroDonExitSignal()
    @Environment(\.dismiss) private var dismiss
    @State private var brands: [Brand] = []
    @State private var selectedBrandIds: Set<String> = []
    @State private var mode: IntroGameMode = .normal
    @State private var answerMode: IntroAnswerMode = .choices
    @AppStorage("introPlaybackMode") private var playbackRaw: String = IntroPlaybackMode.full.rawValue
    private var playback: IntroPlaybackMode { IntroPlaybackMode(rawValue: playbackRaw) ?? .full }
    @State private var questionCount: Int = 10
    @State private var introDuration: TimeInterval = 5.0
    @State private var rushTimeLimit: TimeInterval = 60
    @State private var isLoading = false
    @State private var showAdvanced = false
    /// 設定画面から進む先 (navigationDestination は下の 1 つだけで捌く)。
    private enum PushedRoute { case game, songFilter, party }
    @State private var pushedRoute: PushedRoute? = nil
    @State private var errorMessage: String? = nil
    @State private var authStatus: MusicAuthorization.Status = MusicKitService.shared.authorizationStatus

    private let questionCounts = [5, 10, 20]
    private let rushTimes: [TimeInterval] = [30, 60, 120]
    private let durations: [(seconds: String, sub: String, value: TimeInterval)] = [
        ("0.2", String(localized: L10n.Introdon.setupSuperIntro), 0.2),
        ("2", String(localized: L10n.Introdon.setupPlay), 2.0),
        ("5", String(localized: L10n.Introdon.setupPlay), 5.0),
        ("10", String(localized: L10n.Introdon.setupPlay), 10.0),
    ]

    var body: some View {
        ImasPage {
            // ① モード (先に決める)
            ImasSectionHeader(title: String(localized: L10n.Introdon.setupMode), tight: true)
            modeSection

            // ② 出題範囲: プリセット(曲一覧の絞り込み) があればそれを表示、無ければブランド選択。
            ImasSectionHeader(title: String(localized: L10n.Introdon.setupRange), count: effectivePool == nil ? String(localized: L10n.Introdon.setupRangeByBrand) : nil, tight: true)
            if let pool = effectivePool {
                presetRangeCard(count: IntroGameSession.playable(pool).count)
                refineButton(title: String(localized: L10n.Introdon.setupRangeChange))
            } else {
                ImasBrandPicker(brands: brands, selection: $selectedBrandIds)
                refineButton(title: String(localized: L10n.Introdon.setupRangeRefine))
            }

            // ③ モード別の設定 (必要な項目だけ出す)
            modeSpecificSection

            // ④ 詳細設定 (折りたたみ): 再生方式・難易度
            advancedSection

            if authStatus != .authorized {
                ImasNotice(kind: .warning, message: String(localized: L10n.Introdon.authNeeded),
                           actionTitle: String(localized: L10n.Introdon.authAllow)) {
                    AppAnalytics.tap("intro_game_setup.music_auth")
                    Task {
                        await MusicKitService.shared.requestAuthorization(includingMediaLibrary: true)
                        authStatus = MusicKitService.shared.authorizationStatus
                    }
                }
            }

            if let err = errorMessage {
                ImasNotice(kind: .error, message: err)
            }

            ImasButton(title: isLoading ? String(localized: L10n.Introdon.loading) : String(localized: L10n.Introdon.setupStart),
                      systemImage: isLoading ? nil : "play.fill",
                      role: .primary, size: .large, isLoading: isLoading) {
                AppAnalytics.tap("intro_game_setup.start")
                Task { await startGame() }
            }
        }
        .navigationTitle(String(localized: L10n.Introdon.setupTitle))
        .navigationBarTitleDisplayMode(.inline)
        // **遷移先はここ 1 つだけ。** 同じ View に navigationDestination(isPresented:) を
        // 複数重ねるのは Apple が非サポートとしている書き方で、どれが使われるか保証がない
        // (ゲーム / 曲フィルター / パーティの 3 つを並べていた)。**ここに 2 つ目を足さず、
        // PushedRoute に case を足すこと。**
        .navigationDestination(isPresented: isPushingRoute) {
            switch pushedRoute {
            case .game:
                IntroGameView(session: session, exitSignal: exitSignal)
            case .songFilter:
                // 曲一覧でタグ/担当/検索などで絞り込み →「この範囲で出題」で設定に戻りプール反映。
                SongListView(
                    selectionMode: true,
                    onSelectPool: { pool, label in
                        pickedPool = pool
                        pickedLabel = label
                        pushedRoute = nil
                    }
                )
                .environment(database)
            case .party:
                IntroPartyGameView(session: partySession)
            case nil:
                EmptyView()
            }
        }
        // 「ホームに戻る」: Game が自分を pop してここが見えるようになった後に届く。
        // (隠れている間は SwiftUI が onChange を走らせないので、Game 側で拾わせない)
        .onChange(of: exitSignal.exitToHomeToken) { _, _ in
            dismiss()
        }
        .task {
            brands = (try? await AppContainer.shared.brandReading.brands()) ?? []
        }
        .trackScreen("intro_game_setup")
    }

    // MARK: - Count / Duration Sections

    private var countSection: some View {
        ImasChoiceCards(
            choices: questionCounts.map { .init(value: $0, title: "\($0)", subtitle: String(localized: L10n.Introdon.unitQuestions)) },
            selection: Binding(get: { questionCount }, set: { questionCount = $0 }),
            style: .numeral
        )
    }

    private var durationSection: some View {
        VStack(spacing: DS.Space.gapLoose) {
            ImasChoiceCards(
                choices: durations.map { .init(value: $0.value, title: String(localized: L10n.Introdon.setupSeconds(seconds: $0.seconds)), subtitle: $0.sub) },
                selection: Binding(get: { introDuration }, set: { introDuration = $0 }),
                style: .numeral
            )

            // 細かく秒数を決めるスライダー (0.2〜10秒)。超イントロ(1秒未満)も自由に。
            VStack(spacing: DS.Space.gap) {
                HStack {
                    Text(introDuration < 1.0 ? String(localized: L10n.Introdon.setupSuperIntro) : String(localized: L10n.Introdon.setupDuration))
                        .imasText(.sectionLabel, color: introDuration < 1.0 ? DS.favorite : DS.ink2)
                    Spacer()
                    Text(String(localized: L10n.Introdon.setupSeconds(seconds: String(format: "%.1f", introDuration))))
                        .imasText(.value)
                        .monospacedDigit()
                }
                Slider(value: Binding(
                    get: { introDuration },
                    // 0.1 刻みへ丸めてから入れる。浮動小数の誤差が残ると、プリセット値
                    // (例: 5.0) ぴったりに乗っても札の選択表示 (`==` 比較) と噛み合わなくなる。
                    set: { introDuration = (($0 * 10).rounded()) / 10 }
                ), in: 0.2...10.0, step: 0.1)
                    .tint(DS.favorite)
            }
        }
    }

    /// タグ・担当・検索で細かく絞って出題したい時に曲一覧へ飛ぶボタン。
    private func refineButton(title: String) -> some View {
        Button {
            AppAnalytics.tap("intro_game_setup.refine")
            pushedRoute = .songFilter
        } label: {
            ImasNavRow(title: title, systemImage: "line.3.horizontal.decrease.circle")
        }
        .buttonStyle(.imasRow)
    }

    /// 出題範囲: 曲一覧の絞り込みプリセットの表示カード。
    private func presetRangeCard(count: Int) -> some View {
        ImasCard(padding: 0) {
            ImasRow(title: effectiveLabel ?? String(localized: L10n.Introdon.setupPreset), subtitle: String(localized: L10n.Introdon.setupPresetCount(songs: count)),
                    leading: .icon("line.3.horizontal.decrease.circle.fill", tone: .themed))
        }
    }

    // MARK: - Section layout helpers

    /// 見出し付きセクション (見出し + 中身)。
    @ViewBuilder
    private func labeledSection<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        ImasSectionHeader(title: title, tight: true)
        content()
    }

    /// ③ モード別に必要な設定だけ出す。
    @ViewBuilder
    private var modeSpecificSection: some View {
        switch mode {
        case .normal:
            labeledSection(String(localized: L10n.Introdon.setupAnswerMode)) { answerModeSection }
            labeledSection(String(localized: L10n.Introdon.setupCount)) { countSection }
        case .rush:
            labeledSection(String(localized: L10n.Introdon.setupTimeLimit)) { rushTimeSection }
        case .allSongs:
            allSongsNote
        case .party:
            labeledSection(String(localized: L10n.Introdon.setupRounds)) { countSection }
        }
    }

    private var allSongsNote: some View {
        ImasNotice(kind: .info, message: String(localized: L10n.Introdon.setupAllNote),
                   systemImage: "infinity")
    }

    /// ④ 詳細設定 (折りたたみ): 再生方式・難易度。
    private var advancedSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.imasStandard) { showAdvanced.toggle() }
            } label: {
                HStack {
                    Text(String(localized: L10n.Introdon.setupAdvanced)).imasText(.sectionLabel)
                    Spacer()
                    Image(systemName: showAdvanced ? "chevron.up" : "chevron.down")
                        .font(.imasCaption.weight(.bold))
                        .foregroundStyle(DS.ink3)
                }
            }
            .buttonStyle(.plain)

            if showAdvanced {
                VStack(alignment: .leading, spacing: DS.Space.section) {
                    advancedBlock(String(localized: L10n.Introdon.setupPlayback)) { playbackSection }
                    if mode == .normal || mode == .party {
                        advancedBlock(String(localized: L10n.Introdon.setupLevel)) { durationSection }
                    }
                }
                .padding(.top, DS.Space.gapLoose)
            }
        }
    }

    @ViewBuilder
    private func advancedBlock<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.header) {
            ImasSectionHeader(title: title, tight: true)
            content()
        }
    }

    // MARK: - Mode / Answer Mode

    private var modeSection: some View {
        ImasChoiceCards(
            choices: [
                .init(value: IntroGameMode.normal, title: String(localized: L10n.Introdon.modeNormal), systemImage: "list.number", subtitle: String(localized: L10n.Introdon.modeNormalNote)),
                .init(value: .rush, title: String(localized: L10n.Introdon.modeRush), systemImage: "timer", subtitle: String(localized: L10n.Introdon.modeRushNote)),
                .init(value: .allSongs, title: String(localized: L10n.Introdon.modeAll), systemImage: "infinity", subtitle: String(localized: L10n.Introdon.modeAllNote)),
                .init(value: .party, title: String(localized: L10n.Introdon.modeParty), systemImage: "person.2.fill", subtitle: String(localized: L10n.Introdon.modePartyNote)),
            ],
            selection: Binding(get: { mode }, set: { mode = $0 }),
            style: .row
        )
    }

    private var answerModeSection: some View {
        ImasChoiceCards(
            choices: [
                .init(value: IntroAnswerMode.choices, title: String(localized: L10n.Introdon.answerChoices), systemImage: "square.grid.2x2.fill", subtitle: String(localized: L10n.Introdon.answerChoicesNote)),
                .init(value: .voice, title: String(localized: L10n.Introdon.answerVoice), systemImage: "mic.fill", subtitle: String(localized: L10n.Introdon.answerVoiceNote)),
            ],
            selection: Binding(get: { answerMode }, set: { answerMode = $0 })
        )
    }

    private var playbackSection: some View {
        ImasChoiceCards(
            choices: [
                .init(value: IntroPlaybackMode.full, title: String(localized: L10n.Introdon.playbackFull), systemImage: "music.note", subtitle: String(localized: L10n.Introdon.playbackFullNote)),
                .init(value: .preview, title: String(localized: L10n.Introdon.playbackPreview), systemImage: "bolt.fill", subtitle: String(localized: L10n.Introdon.playbackPreviewNote)),
            ],
            selection: Binding(get: { playback }, set: { playbackRaw = $0.rawValue })
        )
    }

    private var rushTimeSection: some View {
        ImasChoiceCards(
            choices: rushTimes.map { .init(value: $0, title: "\(Int($0))", subtitle: String(localized: L10n.Introdon.unitSeconds)) },
            selection: Binding(get: { rushTimeLimit }, set: { rushTimeLimit = $0 }),
            style: .numeral
        )
    }

    // MARK: - Start

    private func startGame() async {
        guard !isLoading else { return }
        errorMessage = nil
        isLoading = true

        if MusicKitService.shared.authorizationStatus == .notDetermined {
            await MusicKitService.shared.requestAuthorization(includingMediaLibrary: true)
            authStatus = MusicKitService.shared.authorizationStatus
        }

        let settings = IntroGameSettings(
            mode: mode,
            answerMode: answerMode,
            playback: playback,
            questionCount: questionCount,
            introDuration: introDuration,
            rushTimeLimit: rushTimeLimit,
            selectedBrandIds: selectedBrandIds.isEmpty ? nil : selectedBrandIds
        )

        do {
            if mode == .party {
                partySession.settings = settings
                partySession.presetPool = effectivePool
                try await partySession.generateQuestions(database: database)
                if partySession.questions.isEmpty {
                    errorMessage = String(localized: L10n.Introdon.setupNoSongs)
                } else {
                    pushedRoute = .party
                }
            } else {
                session.settings = settings
                session.presetPool = effectivePool
                try await session.generateQuestions(database: database)
                if session.questions.isEmpty {
                    errorMessage = String(localized: L10n.Introdon.setupNoSongs)
                } else {
                    pushedRoute = .game
                }
            }
        } catch {
            errorMessage = String(localized: L10n.Introdon.setupError(reason: error.localizedDescription))
        }
        isLoading = false
    }
}
