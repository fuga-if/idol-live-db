import SwiftUI

/// 投票に添える属性の欄 (性別・年代・P歴・担当ブランドを添えるか)。アカウントの画面とはじめての投票のシートで同じものを使う。
/// 選択肢の並びと文言はコア (`voterGenderOptions` / `ageBandOptions` / `careerYearOptions`)。
struct VoterAttributesFields: View {
    @Binding var attributes: VoterAttributes

    private let genders = voterGenderOptions()
    private let ages = ageBandOptions()
    private let careers = careerYearOptions(currentYear: UInt32(Calendar(identifier: .gregorian).component(.year, from: Date())))

    var body: some View {
        ImasListSection(String(localized: L10n.Polls.voterSection), footer: String(localized: L10n.Polls.voterFooter)) {
            ImasMenuRow(title: String(localized: L10n.Polls.voterGender), systemImage: "person", options: Array(genders.indices),
                        selection: index(of: attributes.gender, in: genders.map(\.value)) { attributes.gender = genders[$0].value },
                        label: { genders[$0].label })
            ImasMenuRow(title: String(localized: L10n.Polls.voterAge), systemImage: "calendar", options: Array(ages.indices),
                        selection: index(of: attributes.age, in: ages.map(\.value)) { attributes.age = ages[$0].value },
                        label: { ages[$0].label })
            ImasMenuRow(title: String(localized: L10n.Polls.voterCareer), systemImage: "star", options: Array(careers.indices),
                        selection: index(of: attributes.careerStartYear, in: careers.map(\.value)) {
                            attributes.careerStartYear = careers[$0].value
                        },
                        label: { careers[$0].label })
            ImasToggleRow(title: String(localized: L10n.Polls.voterShareBrands), subtitle: String(localized: L10n.Polls.voterShareBrandsNote),
                          systemImage: "heart", isOn: $attributes.shareBrands)
        }
    }

    /// 選択肢の並びの位置で選ぶ (値は任意なので「答えない」= nil も 1 つの選択肢)。
    private func index<V: Equatable>(of value: V?, in values: [V?], set: @escaping (Int) -> Void) -> Binding<Int> {
        Binding(get: { values.firstIndex(where: { $0 == value }) ?? 0 }, set: set)
    }
}

/// 設定 → アカウント → 投票に添える属性。動かすたびにアカウントへ保存する。
struct VoterAttributesSettingsView: View {
    private let store = VoterAttributesStore.shared

    var body: some View {
        List {
            VoterAttributesFields(attributes: Binding(
                get: { store.attributes },
                set: { store.save(voterAttributesSettled(saved: store.attributes, draft: $0, record: true)) }
            ))
        }
        .imasForm()
        .navigationTitle(String(localized: L10n.Polls.voterTitle))
        .navigationBarTitleDisplayMode(.inline)
        .task { await store.ensureLoaded() }
        .trackScreen("voter_attributes_settings")
    }
}

/// はじめての投票で 1 度だけ聞くシート (`.prompt`: あとで / 記録する)。
/// どちらで閉じても聞いたことにして (以後は聞かない)、呼び出し側の投票を続ける。
struct VoterAttributesPromptSheet: View {
    let onFinish: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var draft = VoterAttributesStore.shared.attributes

    var body: some View {
        NavigationStack {
            List {
                VoterAttributesFields(attributes: $draft)
            }
            .imasForm()
            .navigationTitle(String(localized: L10n.Polls.voterTitle))
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.prompt(
                onLater: { finish(record: false) },
                onRecord: { finish(record: true) }
            ))
        }
        .interactiveDismissDisabled()
        .trackScreen("voter_attributes_prompt")
        #if DEBUG
        .task {
            // 見た目確認のハーネスで「あとで」を自動で押す (選ぶ画面 → 属性 → 投票の流れを通すため)。
            guard let delay = PollPreviewHarness.autoLaterDelay else { return }
            try? await Task.sleep(for: .seconds(delay))
            finish(record: false)
        }
        #endif
    }

    private func finish(record: Bool) {
        let store = VoterAttributesStore.shared
        store.save(voterAttributesSettled(saved: store.attributes, draft: draft, record: record))
        AppAnalytics.event(record ? "voter_attrs_recorded" : "voter_attrs_later")
        dismiss()
        onFinish()
    }
}
