import SwiftUI

/// アイドル当てクイズの選び方 (保存値)。コアの `IdolQuizMode` と 1:1。
/// rawValue は AppStorage と「つづきから」の保存値なので変更しない。
enum IdolQuizModeSetting: String, CaseIterable, Identifiable {
    case normal
    case hard

    var id: String { rawValue }

    var core: IdolQuizMode {
        switch self {
        case .normal: return .normal
        case .hard:   return .hard
        }
    }

    var label: String {
        switch self {
        case .normal: return String(localized: L10n.Games.modeChoice4)
        case .hard:   return String(localized: L10n.Games.modeHard)
        }
    }

    var blurb: String {
        switch self {
        case .normal: return String(localized: L10n.Games.idolChoiceNote)
        case .hard:   return String(localized: L10n.Games.idolHardNote)
        }
    }

    var systemImage: String {
        switch self {
        case .normal: return "square.grid.2x2"
        case .hard:   return "person.3.fill"
        }
    }
}

/// アイドル当てクイズの出題設定画面。
/// ブランドを絞り込んでからクイズを開始する。設定は AppStorage で次回起動まで保持する。
///
/// 候補数の見積りと「4 択を組めるか」の判定は imas-core の `domain/quiz_generation.rs` が
/// ゲーム本体と共有する (別条件にすると「開始できるのに候補不足」というズレが起きる)。
/// 保存文字列とブランド id 列の変換規則もコア側。
struct IdolQuizSetupView: View {

    /// 永続化: カンマ区切りブランドID文字列（空文字列 = 全ブランド）。
    @AppStorage("idolQuizBrandIds") private var brandIdsRaw: String = ""
    @AppStorage("idolQuizMode") private var modeRaw: String = IdolQuizModeSetting.normal.rawValue

    @State private var brands: [Brand] = []
    @State private var selectedBrandIds: Set<String> = []
    /// 出題候補数と「4 択を組めるか」(コアが同じ母集団条件で数えた結果)。
    @State private var estimate = IdolQuizPoolEstimate(count: 0, isSufficient: false)
    @State private var isEstimating = false
    @State private var navigateToGame = false

    private var estimatedCount: Int { Int(estimate.count) }

    private var mode: IdolQuizModeSetting {
        get { IdolQuizModeSetting(rawValue: modeRaw) ?? .normal }
        nonmutating set { modeRaw = newValue.rawValue }
    }

    /// スタート可能かどうか（推計中は暫定的に許可して二重ロードを防ぐ）。
    private var canStart: Bool { isEstimating || estimate.isSufficient }

    var body: some View {
        ImasPage {
            ImasSetupHeader(systemImage: "person.fill.questionmark", title: String(localized: L10n.Games.idolTitle),
                            message: String(localized: L10n.Games.idolLead))
            modeSection
            ImasSection(String(localized: L10n.Games.setupBrands), style: .small, footer: String(localized: L10n.Games.setupBrandsFooter),
                       actionTitle: selectedBrandIds.isEmpty ? nil : String(localized: L10n.Games.setupBrandsReset),
                       onAction: selectedBrandIds.isEmpty ? nil : {
                           withAnimation(.easeInOut(duration: 0.15)) { selectedBrandIds = [] }
                       }) {
                ImasBrandPicker(brands: brands, selection: $selectedBrandIds)
            }
            ImasCandidateCount(count: estimatedCount, unit: String(localized: L10n.Games.unitNames), label: String(localized: L10n.Games.setupPool),
                               isLoading: isEstimating, loadingText: String(localized: L10n.Games.setupCounting))
            if !isEstimating && !estimate.isSufficient {
                ImasNotice(kind: .warning,
                           message: String(localized: L10n.Games.idolNeedMore))
            }
            ImasButton(title: String(localized: L10n.Games.setupStart), systemImage: "play.fill", role: .primary, size: .large) {
                AppAnalytics.tap("idol_quiz_setup.start_\(mode.rawValue)")
                navigateToGame = true
            }
            .disabled(!canStart)
        }
        .navigationTitle(String(localized: L10n.Games.idolTitle))
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $navigateToGame) {
            IdolQuizView(selectedBrandIds: selectedBrandIds, mode: mode)
        }
        .task {
            // ブランド一覧の取得と、永続化データの復元を同時に実行。
            brands = (try? await AppContainer.shared.brandReading.brands()) ?? []
            selectedBrandIds = decodeBrandIds(brandIdsRaw)
            await estimatePool()
        }
        .onChange(of: selectedBrandIds) { _, newValue in
            // 変更のたびに AppStorage へ書き戻して候補数を再計算する。
            brandIdsRaw = encodeBrandIds(newValue)
            Task { await estimatePool() }
        }
        .trackScreen("idol_quiz_setup")
    }

    // MARK: - 選び方

    private var modeSection: some View {
        VStack(alignment: .leading, spacing: DS.Space.header) {
            ImasSectionHeader(title: String(localized: L10n.Games.setupAnswerStyle), tight: true)
            ImasChoiceCards(
                choices: IdolQuizModeSetting.allCases.map {
                    .init(value: $0, title: $0.label, systemImage: $0.systemImage, subtitle: $0.blurb)
                },
                selection: Binding(
                    get: { mode },
                    set: { newValue in
                        AppAnalytics.tap("idol_quiz_setup.mode_\(newValue.rawValue)")
                        mode = newValue
                    }
                )
            )
        }
    }

    // MARK: - Data

    /// 選択ブランドで絞り込んだときの出題候補アイドル数を計算する。
    /// IdolQuizView の出題生成 (`idolQuizSession`) と同じ母集団条件をコアが持つので、
    /// ここでの見積りと実際の出題プールは必ず一致する
    /// (以前は facts (プロフィール事実3件以上) チェックを省いた近似値だったため、
    /// 見積り上は開始可能でも実際は候補不足で始まってしまうことがあった)。
    private func estimatePool() async {
        isEstimating = true
        defer { isEstimating = false }
        let all = (try? await AppContainer.shared.idolReading.idols(brandId: nil)) ?? []
        estimate = idolQuizPoolEstimate(idols: idolQuizRefs(all), selectedBrandIds: Array(selectedBrandIds))
    }

    // MARK: - Helpers

    private func decodeBrandIds(_ raw: String) -> Set<String> {
        Set(quizBrandIdsDecode(raw: raw))
    }

    private func encodeBrandIds(_ ids: Set<String>) -> String {
        quizBrandIdsEncode(brandIds: Array(ids))
    }
}
