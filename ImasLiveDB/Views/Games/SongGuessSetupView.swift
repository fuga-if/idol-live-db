import SwiftUI

/// 曲当ての遊び方 (保存値)。コアの `SongGuessMode` と 1:1。rawValue は AppStorage の保存値なので変えない。
enum SongGuessModeSetting: String, CaseIterable, Identifiable {
    case standard
    case unlimited
    case timed

    var id: String { rawValue }

    var core: SongGuessMode {
        switch self {
        case .standard:  return .standard
        case .unlimited: return .unlimited
        case .timed:     return .timed
        }
    }

    var label: String {
        switch self {
        case .standard:  return "10回まで"
        case .unlimited: return "回数なし"
        case .timed:     return "30秒"
        }
    }

    var blurb: String {
        switch self {
        case .standard:  return "10回のうちに当てる"
        case .unlimited: return "当たるまで何回でも"
        case .timed:     return "1回30秒。切れたら適当な曲で答える"
        }
    }

    var systemImage: String {
        switch self {
        case .standard:  return "number"
        case .unlimited: return "infinity"
        case .timed:     return "timer"
        }
    }
}

/// 着想元のクイズ。製作者の了承を得て、遊び方を参考に作り直した (コード・データ・見た目は借りていない)。
/// 設定画面と結果画面に必ず出す。
enum SongGuessCredit {
    static let title = "アイマス楽曲当てクイズ"
    static let author = "famiellie さん"
    static let url = URL(string: "https://famiellie.github.io/imas-song-quiz/")!
}

/// 曲当ての出題設定画面。遊び方と出題ブランドを選んで始める。設定は AppStorage で次回まで保持する。
///
/// 候補数の見積りはゲーム本体と同じ条件で imas-core の `domain/song_guess.rs` が数える。
struct SongGuessSetupView: View {
    /// 永続化: カンマ区切りブランドID文字列 (空文字列 = 全ブランド)。
    @AppStorage("songGuessBrandIds") private var brandIdsRaw: String = ""
    @AppStorage("songGuessMode") private var modeRaw: String = SongGuessModeSetting.standard.rawValue

    @State private var brands: [Brand] = []
    @State private var selectedBrandIds: Set<String> = []
    @State private var estimate = SongGuessPoolEstimate(songCount: 0, isSufficient: false)
    @State private var isEstimating = false
    @State private var navigateToGame = false
    @Environment(\.openURL) private var openURL

    private var mode: SongGuessModeSetting {
        get { SongGuessModeSetting(rawValue: modeRaw) ?? .standard }
        nonmutating set { modeRaw = newValue.rawValue }
    }

    private var canStart: Bool { isEstimating || estimate.isSufficient }

    var body: some View {
        ImasPage {
            ImasSetupHeader(systemImage: "checklist", title: "曲当て",
                            message: "曲名で答えると、正解と合っている項目が点灯します。ブランド・歌唱・初出年・作曲・作詞から当てよう")
            modeSection
            ImasSection("出題ブランド", style: .small, footer: "正解に選ぶ曲のブランド · 答えるときは全曲から選べます",
                        actionTitle: selectedBrandIds.isEmpty ? nil : "全てに戻す",
                        onAction: selectedBrandIds.isEmpty ? nil : {
                            withAnimation(.easeInOut(duration: 0.15)) { selectedBrandIds = [] }
                        }) {
                ImasBrandPicker(brands: brands, selection: $selectedBrandIds)
            }
            ImasCandidateCount(count: Int(estimate.songCount), unit: "曲", label: "出題候補",
                               note: "カバー・リミックスは出しません",
                               isLoading: isEstimating, loadingText: "候補を計算中…")
            if !isEstimating && !canStart {
                ImasNotice(kind: .warning,
                           message: "このブランドには出題できる曲がありません。ブランドの選択を増やしてください。")
            }
            ImasButton(title: "スタート", systemImage: "play.fill", role: .primary, size: .large) {
                AppAnalytics.tap("song_guess_setup.start_\(mode.rawValue)")
                navigateToGame = true
            }
            .disabled(!canStart)
            creditSection
        }
        .navigationTitle("曲当て")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $navigateToGame) {
            SongGuessView(selectedBrandIds: selectedBrandIds, mode: mode)
        }
        .task {
            brands = (try? await AppContainer.shared.brandReading.brands()) ?? []
            selectedBrandIds = Set(quizBrandIdsDecode(raw: brandIdsRaw))
            await estimatePool()
        }
        .onChange(of: selectedBrandIds) { _, newValue in
            brandIdsRaw = quizBrandIdsEncode(brandIds: Array(newValue))
            Task { await estimatePool() }
        }
        .trackScreen("song_guess_setup")
    }

    private var modeSection: some View {
        VStack(alignment: .leading, spacing: DS.Space.header) {
            ImasSectionHeader(title: "遊び方", tight: true)
            ImasChoiceCards(
                choices: SongGuessModeSetting.allCases.map {
                    .init(value: $0, title: $0.label, systemImage: $0.systemImage, subtitle: $0.blurb)
                },
                selection: Binding(
                    get: { mode },
                    set: { newValue in
                        AppAnalytics.tap("song_guess_setup.mode_\(newValue.rawValue)")
                        mode = newValue
                    }
                ),
                style: .row
            )
        }
    }

    /// 着想元のクレジット (押すと元のクイズを開く)。
    private var creditSection: some View {
        ImasSection("着想元", style: .small) {
            ImasCardList {
                Button {
                    AppAnalytics.tap("song_guess_setup.credit")
                    openURL(SongGuessCredit.url)
                } label: {
                    ImasNavRow(title: SongGuessCredit.title,
                               subtitle: "\(SongGuessCredit.author)のクイズを参考に作りました",
                               systemImage: "safari",
                               subtitleLineLimit: 2)
                }
                .buttonStyle(ImasRowButtonStyle())
            }
        }
    }

    private func estimatePool() async {
        isEstimating = true
        defer { isEstimating = false }
        if let e = try? await AppContainer.shared.songGuessReading.poolEstimate(brandIds: Array(selectedBrandIds)) {
            estimate = e
        }
    }
}
