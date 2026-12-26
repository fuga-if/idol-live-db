import SwiftUI

/// セトリ 1 行で折ったサイリウムの本数を、色ごとに直すシート。
///
/// 色の並び・呼び名・上限はコア (`glowstickKinds` / `glowstickMaxPerKind`)。保存はまとめて ✓ で。
struct GlowstickEditTarget: Identifiable {
    let setlistItemId: String
    let songTitle: String
    var id: String { setlistItemId }
}

struct GlowstickEditSheet: View {
    let target: GlowstickEditTarget
    /// ✓ で決まった「変わった色 → 本数」。書くのは親がシートを閉じ終えてから
    /// (閉じる途中にセトリの紙の高さが変わると、List の差分更新が止まらず落ちた。2026-11-30)。
    let onSave: ([String: Int]) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var counts: [String: Int] = [:]
    @State private var initial: [String: Int] = [:]

    private let kinds = glowstickKinds()
    private let maxCount = Int(glowstickMaxPerKind())

    var body: some View {
        NavigationStack {
            ImasFormPage {
                ImasFormCard {
                    ForEach(kinds, id: \.key) { kind in
                        ImasFormField(label: kind.name, imprint: kind.shortLabel.allSatisfy(\.isASCII) ? kind.shortLabel : nil) {
                            HStack(spacing: DS.Space.gap) {
                                ImasPenlightStick(fill: .rgb(kind.rgb), height: 22)
                                Spacer(minLength: 0)
                                ImasMetric(value: "\(counts[kind.key] ?? 0)", unit: String(localized: L10n.Events.glowstickUnit), size: .medium,
                                           emphasized: (counts[kind.key] ?? 0) > 0)
                                ImasStepper(label: kind.name, value: binding(kind.key), range: 0...maxCount)
                            }
                        }
                    }
                }
                Text(String(localized: L10n.Events.glowstickFooter(title: target.songTitle)))
                    .font(.imasFootnote)
                    .foregroundStyle(DS.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .navigationTitle(glowstickHeading())
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.edit(canSave: counts != initial, onCancel: { dismiss() }, onSave: save))
        }
        .onAppear(perform: load)
    }

    private func binding(_ key: String) -> Binding<Int> {
        Binding(get: { counts[key] ?? 0 }, set: { counts[key] = $0 })
    }

    private func load() {
        let now = UserMarkService.shared.glowstickCounts(setlistItemId: target.setlistItemId)
        let map = Dictionary(now.map { ($0.kind.key, Int($0.count)) }, uniquingKeysWith: { a, _ in a })
        counts = map
        initial = map
    }

    private func save() {
        var changed: [String: Int] = [:]
        for kind in kinds where (counts[kind.key] ?? 0) != (initial[kind.key] ?? 0) {
            changed[kind.key] = max(0, counts[kind.key] ?? 0)
        }
        onSave(changed)
        dismiss()
    }
}
