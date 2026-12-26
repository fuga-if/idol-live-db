import os
import SwiftUI

/// メモの 1 曲の補足と歌った人を直すシート (メモ中と、反映する前の確認の両方で使う)。
///
/// ユニットを押すとメンバー全員が歌った人に入る。「ひとりずつ選ぶ」はアイドルの選び方 (`IdolPickerView`)。
struct LiveMemoItemEditor: View {
    let songTitle: String
    let units: [LiveMemoUnit]
    let initialNote: String?
    /// 決めてある歌った人。nil は「元の歌唱メンバーのまま」(メモ中だけ)。
    let initialSingerIds: [String]?
    /// 「元の歌唱メンバーに戻す」を出すか (メモ中だけ。確認では下書きがすでに元の歌唱メンバー)。
    var allowsReset: Bool = false
    /// 決めた補足と歌った人 (nil は元の歌唱メンバーに戻す)。
    let onCommit: (String?, [String]?) -> Void

    @Environment(AppDatabase.self) private var database
    @Environment(\.dismiss) private var dismiss
    @State private var note = ""
    @State private var singerIds: [String]?
    @State private var idolsById: [String: Idol] = [:]
    @State private var allIdols: [Idol] = []
    @State private var showsIdolPicker = false

    private var texts: LiveMemoTexts { LiveMemoModel.texts }

    init(
        songTitle: String,
        units: [LiveMemoUnit],
        initialNote: String?,
        initialSingerIds: [String]?,
        allowsReset: Bool = false,
        onCommit: @escaping (String?, [String]?) -> Void
    ) {
        self.songTitle = songTitle
        self.units = units
        self.initialNote = initialNote
        self.initialSingerIds = initialSingerIds
        self.allowsReset = allowsReset
        self.onCommit = onCommit
        _note = State(initialValue: initialNote ?? "")
        _singerIds = State(initialValue: initialSingerIds)
    }

    var body: some View {
        NavigationStack {
            List {
                Section(String(localized: L10n.Events.editNote)) {
                    TextField(texts.notePlaceholder, text: $note)
                        .submitLabel(.done)
                }
                Section {
                    ImasValueRow(key: String(localized: L10n.Events.liveMemoSingers), value: singersSummary)
                    Button {
                        AppAnalytics.tap("live_memo.editor.individual")
                        showsIdolPicker = true
                    } label: {
                        Label(texts.pickIndividually, systemImage: "person.crop.circle.badge.plus")
                    }
                    if allowsReset, singerIds != nil {
                        Button {
                            AppAnalytics.tap("live_memo.editor.reset")
                            singerIds = nil
                        } label: {
                            Label(texts.resetSingers, systemImage: "arrow.uturn.backward")
                        }
                    }
                }
                if !units.isEmpty {
                    Section(texts.unitsHeading) {
                        ForEach(units, id: \.unitId) { unit in
                            ImasSelectableRow(
                                title: unit.name,
                                subtitle: memberNames(unit.memberIds),
                                isSelected: singerIds.map { Set($0) == Set(unit.memberIds) } ?? false
                            ) {
                                AppAnalytics.tap("live_memo.editor.unit")
                                singerIds = unit.memberIds
                            }
                        }
                    }
                }
            }
            .navigationTitle(songTitle)
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.edit(canSave: true, onCancel: { dismiss() }, onSave: {
                let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
                onCommit(trimmed.isEmpty ? nil : trimmed, singerIds)
                dismiss()
            }))
            .sheet(isPresented: $showsIdolPicker) {
                IdolPickerView(title: String(localized: L10n.Events.liveMemoSingers), idols: allIdols, selected: Set(singerIds ?? [])) { selection in
                    // 元の並びを保ち、足した人は後ろに続ける。
                    let kept = (singerIds ?? []).filter(selection.contains)
                    singerIds = kept + selection.subtracting(kept).sorted()
                    showsIdolPicker = false
                }
                .environment(database)
            }
            .task { await loadIdols() }
        }
    }

    private var singersSummary: String {
        guard let singerIds else { return String(localized: L10n.Events.liveMemoOriginalSingers) }
        return singerIds.isEmpty ? String(localized: L10n.Events.liveMemoNone) : memberNames(singerIds)
    }

    private func memberNames(_ ids: [String]) -> String {
        ids.compactMap { idolsById[$0]?.name }.joined(separator: "、")
    }

    private func loadIdols() async {
        do {
            allIdols = try await AppContainer.shared.idolReading.allIdolsForPicker()
            idolsById = Dictionary(allIdols.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        } catch {
            Logger.database.error("live_memo_editor_idols_failed: \(error.localizedDescription)")
        }
    }
}
