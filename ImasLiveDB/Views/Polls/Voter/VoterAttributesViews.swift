import SwiftUI

/// 投票に添える属性の欄 (性別・年代・P歴・担当ブランドを添えるか)。設定の画面とはじめての投票のシートで同じものを使う。
/// 選択肢の並びと文言はコア (`voterGenderOptions` / `ageBandOptions` / `careerYearOptions`)。
struct VoterAttributesFields: View {
    @Binding var attributes: VoterAttributes
    /// 年代の見直しで開いたときは年代だけ出す。
    var ageOnly: Bool = false

    private let genders = voterGenderOptions()
    private let ages = ageBandOptions()
    private let careers = careerYearOptions(currentYear: UInt32(Calendar(identifier: .gregorian).component(.year, from: Date())))

    var body: some View {
        ImasListSection("あなたについて", footer: ageOnly
                        ? "年代は 1 年に 1 度だけ確かめます。"
                        : "どれも答えなくても投票できます。締切のあとに「女性P の 1 位」「P歴 10 年以上の 1 位」のように分けた結果が出ます。10 人に満たない区分は出しません。") {
            if !ageOnly {
                ImasMenuRow(title: "性別", systemImage: "person", options: Array(genders.indices),
                            selection: index(of: attributes.gender, in: genders.map(\.value)) { attributes.gender = genders[$0].value },
                            label: { genders[$0].label })
            }
            ImasMenuRow(title: "年代", systemImage: "calendar", options: Array(ages.indices),
                        selection: index(of: attributes.age, in: ages.map(\.value)) { attributes.age = ages[$0].value },
                        label: { ages[$0].label })
            if !ageOnly {
                ImasMenuRow(title: "Pになった年", systemImage: "star", options: Array(careers.indices),
                            selection: index(of: attributes.careerStartYear, in: careers.map(\.value)) {
                                attributes.careerStartYear = careers[$0].value
                            },
                            label: { careers[$0].label })
                ImasToggleRow(title: "担当ブランドを添える", subtitle: "設定の担当ブランドのメインを添えます",
                              systemImage: "heart", isOn: $attributes.shareBrands)
            }
        }
    }

    /// 選択肢の並びの位置で選ぶ (値は任意なので「答えない」= nil も 1 つの選択肢)。
    private func index<V: Equatable>(of value: V?, in values: [V?], set: @escaping (Int) -> Void) -> Binding<Int> {
        Binding(get: { values.firstIndex(where: { $0 == value }) ?? 0 }, set: set)
    }
}

/// 設定 → 投票に添える属性。
struct VoterAttributesSettingsView: View {
    @State private var draft = VoterAttributesStore.shared.attributes

    var body: some View {
        List {
            VoterAttributesFields(attributes: $draft)
        }
        .imasForm()
        .navigationTitle("投票に添える属性")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: draft) { _, next in
            var saved = next
            saved.prompted = true
            // 年代を答え直したら、そこから 1 年は聞かない。
            if next.age != VoterAttributesStore.shared.attributes.age {
                saved.ageConfirmedEpoch = next.age == nil ? nil : Int64(Date().timeIntervalSince1970)
            }
            VoterAttributesStore.shared.save(saved)
        }
        .trackScreen("voter_attributes_settings")
    }
}

/// はじめての投票 (と、年代の見直し) で 1 度だけ聞くシート (`.prompt`: あとで / 記録する)。
/// どちらで閉じても聞いたことにして、呼び出し側の投票を続ける。
struct VoterAttributesPromptSheet: View {
    /// 年代の見直しだけ聞く。
    let ageReview: Bool
    let onFinish: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var draft = VoterAttributesStore.shared.attributes

    var body: some View {
        NavigationStack {
            List {
                VoterAttributesFields(attributes: $draft, ageOnly: ageReview)
            }
            .imasForm()
            .navigationTitle(ageReview ? "年代の確認" : "投票に添える属性")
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
        var next = record ? draft : store.attributes
        next.prompted = true
        if next.age != nil { next.ageConfirmedEpoch = Int64(Date().timeIntervalSince1970) }
        store.save(next)
        AppAnalytics.event(record ? "voter_attrs_recorded" : "voter_attrs_later", ["review": ageReview ? "1" : "0"])
        dismiss()
        onFinish()
    }
}
