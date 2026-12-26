import SwiftUI

/// セトリ当てクイズの出題設定画面。
/// ブランドを絞り込んでからクイズを開始する。設定は AppStorage で次回起動まで保持する。
///
/// 出題できる公演数の見積りはゲーム本体と同じ条件で imas-core の `domain/setlist_quiz.rs` が数える。
struct SetlistQuizSetupView: View {

    /// 永続化: カンマ区切りブランドID文字列（空文字列 = 全ブランド）。
    @AppStorage("setlistQuizBrandIds") private var brandIdsRaw: String = ""

    @State private var brands: [Brand] = []
    @State private var selectedBrandIds: Set<String> = []
    /// 出題できる公演数 (コアがゲーム本体と同じ条件で数えた結果)。
    @State private var estimate = SetlistQuizPoolEstimate(showCount: 0, isSufficient: false)
    @State private var isEstimating = false
    @State private var navigateToGame = false

    private var canStart: Bool { isEstimating || estimate.isSufficient }

    var body: some View {
        ImasPage {
            ImasSetupHeader(systemImage: "list.number", title: String(localized: L10n.Games.setlistTitle),
                            message: String(localized: L10n.Games.setlistLead))
            ImasSection(String(localized: L10n.Games.setupBrands), style: .small, footer: String(localized: L10n.Games.setupBrandsFooter),
                       actionTitle: selectedBrandIds.isEmpty ? nil : String(localized: L10n.Games.setupBrandsReset),
                       onAction: selectedBrandIds.isEmpty ? nil : {
                           withAnimation(.easeInOut(duration: 0.15)) { selectedBrandIds = [] }
                       }) {
                ImasBrandPicker(brands: brands, selection: $selectedBrandIds)
            }
            ImasCandidateCount(count: Int(estimate.showCount), unit: String(localized: L10n.Games.unitShows), label: String(localized: L10n.Games.setupPool),
                               note: String(localized: L10n.Games.setlistPoolNote),
                               isLoading: isEstimating, loadingText: String(localized: L10n.Games.setupCounting))
            if !isEstimating && !canStart {
                ImasNotice(kind: .warning,
                           message: String(localized: L10n.Games.setlistNeedMore))
            }
            ImasButton(title: String(localized: L10n.Games.setupStart), systemImage: "play.fill", role: .primary, size: .large) {
                AppAnalytics.tap("setlist_quiz_setup.start")
                navigateToGame = true
            }
            .disabled(!canStart)
        }
        .navigationTitle(String(localized: L10n.Games.setlistTitle))
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $navigateToGame) {
            SetlistQuizView(selectedBrandIds: selectedBrandIds)
        }
        .task {
            brands = (try? await AppContainer.shared.brandReading.brands()) ?? []
            selectedBrandIds = decodeBrandIds(brandIdsRaw)
            await estimatePool()
        }
        .onChange(of: selectedBrandIds) { _, newValue in
            brandIdsRaw = encodeBrandIds(newValue)
            Task { await estimatePool() }
        }
        .trackScreen("setlist_quiz_setup")
    }

    // MARK: - Data

    private func estimatePool() async {
        isEstimating = true
        defer { isEstimating = false }
        if let e = try? await AppContainer.shared.setlistQuizReading.poolEstimate(brandIds: Array(selectedBrandIds)) {
            estimate = e
        }
    }

    // MARK: - Helpers

    private func decodeBrandIds(_ raw: String) -> Set<String> {
        Set(quizBrandIdsDecode(raw: raw))
    }

    private func encodeBrandIds(_ ids: Set<String>) -> String {
        quizBrandIdsEncode(brandIds: Array(ids))
    }
}
