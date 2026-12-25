import os
import SwiftUI

/// セトリ編集 UI。ログイン済みユーザーが利用可能。
/// - 行のドラッグで順序入替
/// - swipe で削除
/// - 行内の「曲」セルで楽曲差替え、「出演」セルでアイドル多選択
/// - 「保存」で `POST /edits` 経由 CloudKit に反映 + ローカル DB を完全置換
///
/// 契約 v2:
/// - SetlistItem recordName は位置非依存 (`sli_<uuid>`)。position はフィールド。既存行は元 ID を維持。
/// - 削除は soft delete (op=delete を送るとサーバが deletedAt+modifiedAt を注入)。
/// - 出演者 (SetlistPerformer) も差分で soft delete する。recordName は決定論的
///   (`setlist_performers-<itemId>-<idolId>`) なので追加/削除を完全復元できる
///   → RedTeam Critical (外したはずの出演者が他端末で復活) を防ぐ。
struct SetlistEditView: View {
    let show: Show

    @Environment(AppDatabase.self) private var database
    @Environment(\.dismiss) private var dismiss

    @State private var rows: [EditableSetlistRow] = []
    /// 編集前の SetlistItem id 集合 (削除差分の算出に使う)。
    @State private var initialItemIds: [String] = []
    /// 編集前の SetlistItem 行 (id → row)。フォームに無いフィールド (notes / unitName) を
    /// ローカル楽観更新で nil 上書きしないための引き継ぎ元 + section クリアの判定に使う。
    @State private var originalItems: [String: SetlistRow] = [:]
    /// 編集前の DB の行 (id → 行)。`originalItems` の名前と注記は表示言語の表記のことがある。
    @State private var masterItems: [String: SetlistItem] = [:]
    /// 編集前の SetlistPerformer recordName 集合 (出演者削除差分の算出に使う)。
    @State private var initialPerformerNames: Set<String> = []
    @State private var allIdols: [Idol] = []
    @State private var idolById: [String: Idol] = [:]
    @State private var isLoading = true
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var requestSent = false
    @State private var showClearConfirm = false

    @State private var songPickerForRowId: PickerSheetRowId?
    @State private var castPickerForRowId: PickerSheetRowId?

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(String(localized: L10n.Events.setlistEditTitle))
                .navigationBarTitleDisplayMode(.inline)
                .imasSheetToolbar(.edit(
                    canSave: !isSaving,
                    onCancel: { dismiss() },
                    onSave: {
                        AppAnalytics.tap("setlist_edit.save")
                        // 既存セトリがあったのに 0 行で保存しようとした時は確認。
                        // 意図的な全削除 / 投稿前のリセットは許可するが誤操作を防ぐ。
                        if rows.isEmpty && !initialItemIds.isEmpty {
                            showClearConfirm = true
                        } else {
                            Task { await save() }
                        }
                    }
                ))
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        EditButton().disabled(isSaving)
                    }
                }
                .imasSavingOverlay(isSaving)
                .imasErrorAlert(String(localized: L10n.Common.errorTitle), message: $errorMessage)
                .editRequestSentAlert(isPresented: $requestSent, onDismiss: { dismiss() })
                .imasConfirmDestructive(
                    String(localized: L10n.Events.setlistEditClearTitle), isPresented: $showClearConfirm, actionTitle: String(localized: L10n.Events.editDelete),
                    message: String(localized: L10n.Events.setlistEditClearMessage(count: initialItemIds.count))
                ) {
                    Task { await save() }
                }
                .sheet(item: $songPickerForRowId) { wrapper in
                    SongPickerView { song in
                        if let idx = rows.firstIndex(where: { $0.id == wrapper.id }) {
                            rows[idx].songId = song.id
                            rows[idx].songTitle = song.title
                        }
                        songPickerForRowId = nil
                    }
                    .environment(database)
                }
                .sheet(item: $castPickerForRowId) { wrapper in
                    if let idx = rows.firstIndex(where: { $0.id == wrapper.id }) {
                        IdolPickerView(
                            title: String(localized: L10n.Events.setlistEditPerformers),
                            idols: allIdols,
                            selected: rows[idx].castIds
                        ) { newSelection in
                            rows[idx].castIds = newSelection
                            castPickerForRowId = nil
                        }
                    }
                }
                .task { await load() }
                .trackScreen("setlist_edit")
        }
    }

    @ViewBuilder
    private var content: some View {
        if isLoading {
            ImasLoadingState()
        } else {
            List {
                ForEach($rows) { $row in
                    SetlistEditRow(
                        row: $row,
                        idolById: idolById,
                        onPickSong: { songPickerForRowId = PickerSheetRowId(id: row.id) },
                        onPickCasts: { castPickerForRowId = PickerSheetRowId(id: row.id) }
                    )
                    .listRowBackground(DS.surface)
                    .listRowSeparatorTint(DS.sep)
                }
                .onMove { from, to in
                    rows.move(fromOffsets: from, toOffset: to)
                }
                .onDelete { offsets in
                    rows.remove(atOffsets: offsets)
                }

                Section {
                    ImasActionRow(title: String(localized: L10n.Events.setlistEditAddSong), systemImage: "plus.circle.fill") {
                        AppAnalytics.tap("setlist_edit.add_song")
                        let newRow = EditableSetlistRow(
                            songId: "",
                            songTitle: String(localized: L10n.Events.setlistEditPickSong),
                            section: nil,
                            castIds: []
                        )
                        rows.append(newRow)
                        songPickerForRowId = PickerSheetRowId(id: newRow.id)
                    }
                    .listRowBackground(DS.surface)
                    .listRowSeparatorTint(DS.sep)
                }
            }
            .imasList()
        }
    }

    // MARK: - Load

    private func load() async {
        do {
            let setlist = try await AppContainer.shared.showReading.setlist(showId: show.id)
            let performers = try await AppContainer.shared.showReading.allPerformers(showId: show.id)
            initialItemIds = setlist.map(\.id)
            originalItems = Dictionary(uniqueKeysWithValues: setlist.map { ($0.id, $0) })
            masterItems = (try? AppDatabase.shared.fetchMasterSetlistItems(showId: show.id)) ?? [:]
            var performerNames = Set<String>()
            rows = setlist.map { item in
                let castIds = Set((performers[item.id] ?? []).map { $0.id })
                for idolId in castIds {
                    performerNames.insert(Self.performerRecordName(itemId: item.id, idolId: idolId))
                }
                return EditableSetlistRow(
                    existingItemId: item.id,
                    songId: item.songId,
                    songTitle: item.songTitle,
                    section: item.section,
                    castIds: castIds
                )
            }
            initialPerformerNames = performerNames
            allIdols = try await AppContainer.shared.idolReading.allIdolsForPicker()
            idolById = Dictionary(uniqueKeysWithValues: allIdols.map { ($0.id, $0) })
            isLoading = false
        } catch {
            errorMessage = String(localized: L10n.Events.setlistEditLoadFailed(reason: error.localizedDescription))
            isLoading = false
        }
    }

    // MARK: - Save

    private func save() async {
        // 保存ボタンが無効になる前の連打で 2 本目の保存が走らないように (create だとサーバに 2 件できる)。
        guard !isSaving else { return }
        isSaving = true
        defer { isSaving = false }

        // 1. 検証
        for (i, row) in rows.enumerated() {
            if row.songId.isEmpty {
                errorMessage = String(localized: L10n.Events.setlistEditSongMissing(line: i + 1))
                return
            }
        }

        // 2. 新しい SetlistItem を構築。既存行は元 ID を維持 (位置非依存)、新規行は sli_<uuid>。
        //    フォームに無いフィールド (notes / unitName / kind) は元レコードから引き継ぐ
        //    (nil で構築すると replaceSetlist のローカル全置換で消えてしまう)。
        let newItems: [SetlistItem] = rows.enumerated().map { idx, row in
            let position = idx + 1
            let itemId = row.existingItemId ?? "sli_\(UUID().uuidString.lowercased())"
            let original = row.existingItemId.flatMap { originalItems[$0] }
            let master = masterItems[itemId]
            return SetlistItem(
                id: itemId,
                showId: show.id,
                songId: row.songId,
                position: position,
                section: row.section,
                notes: master?.notes ?? original?.notes,
                unitName: master?.unitName ?? original?.unitName,
                kind: original?.kind
            )
        }
        var newPerformers: [SetlistPerformer] = []
        for (idx, row) in rows.enumerated() {
            let itemId = newItems[idx].id
            for idolId in row.castIds {
                newPerformers.append(SetlistPerformer(setlistItemId: itemId, idolId: idolId))
            }
        }

        // 3. 削除差分 (soft delete 対象)。
        let newItemIds = Set(newItems.map(\.id))
        let deletedItemNames = initialItemIds.filter { !newItemIds.contains($0) }

        let newPerformerNames = Set(newPerformers.map {
            Self.performerRecordName(itemId: $0.setlistItemId, idolId: $0.idolId)
        })
        let deletedPerformerNames = initialPerformerNames.subtracting(newPerformerNames)

        do {
            let applied = try await pushViaServer(
                items: newItems,
                performers: newPerformers,
                deletedItemNames: deletedItemNames,
                deletedPerformerNames: Array(deletedPerformerNames)
            )
            guard applied else {
                requestSent = true
                return
            }
            try await AppContainer.shared.showWriting.replaceSetlist(showId: show.id, items: newItems, performers: newPerformers)
            Logger.database.notice("setlist_edit_saved show=\(show.id, privacy: .public) items=\(newItems.count) performers=\(newPerformers.count) delItems=\(deletedItemNames.count) delPerf=\(deletedPerformerNames.count)")
            dismiss()
        } catch {
            errorMessage = String(localized: L10n.Common.errorSaveFailedShort(reason: error.localizedDescription))
        }
    }

    /// 戻り値: true=admin で直接反映済み (ローカル置換してよい)、false=修正リクエスト(issue)化。
    private func pushViaServer(
        items: [SetlistItem],
        performers: [SetlistPerformer],
        deletedItemNames: [String],
        deletedPerformerNames: [String]
    ) async throws -> Bool {
        var ops: [EditService.EditOperation] = []

        // 変わっていない行は送らない (差分規則と削減幅は SetlistDiff 側でテスト済み)。
        // 以前は 1 曲直すだけでも全曲・全出演者を送っていたため、実測最大 606 ops に達し、
        // 一般ユーザーの修正リクエストが op 上限で弾かれていた。
        let originalSnapshots = originalItems.mapValues {
            SetlistItemSnapshot(songId: $0.songId, position: $0.position, section: $0.section)
        }
        let changedItems = SetlistDiff.itemsNeedingSync(items: items, original: originalSnapshots)
        let addedPerformers = SetlistDiff.performersNeedingSync(
            performers: performers,
            initialRecordNames: initialPerformerNames,
            recordName: { Self.performerRecordName(itemId: $0.setlistItemId, idolId: $0.idolId) }
        )

        // 既存行は update、新規行 (existingItemId が無いので id が sli_<uuid>) は create。
        let existingIds = Set(initialItemIds)
        for item in changedItems {
            var fields: [String: AnyEncodable] = [
                "showId": AnyEncodable(item.showId),
                "songId": AnyEncodable(item.songId),
                "position": AnyEncodable(item.position),
            ]
            if let section = item.section {
                fields["section"] = AnyEncodable(section)
            } else if originalItems[item.id]?.section != nil {
                // 「本編」に戻した = section のクリア。update はサーバ側マージ (未送信 = 現状維持)
                // なので null を明示送信して削除と解釈させる。
                fields["section"] = .null
            }
            ops.append(EditService.EditOperation(
                op: existingIds.contains(item.id) ? .update : .create,
                recordType: "SetlistItem",
                recordName: item.id,
                fields: fields
            ))
        }

        // 出演者は create と delete しか意味を持たない。SetlistPerformer は
        // (setlistItemId, idolId) しか持たず recordName がその 2 つから決まるので、
        // 既存出演者を update しても書く値が recordName と同じで変化しようがない。
        for performer in addedPerformers {
            ops.append(EditService.EditOperation(
                op: .create,
                recordType: "SetlistPerformer",
                recordName: Self.performerRecordName(itemId: performer.setlistItemId, idolId: performer.idolId),
                fields: [
                    "setlistItemId": AnyEncodable(performer.setlistItemId),
                    "idolId": AnyEncodable(performer.idolId),
                ]
            ))
        }

        // 削除: SetlistItem / SetlistPerformer を soft delete (op=delete)。サーバが deletedAt を注入。
        for name in deletedItemNames {
            ops.append(EditService.EditOperation(op: .delete, recordType: "SetlistItem", recordName: name))
        }
        for name in deletedPerformerNames {
            ops.append(EditService.EditOperation(op: .delete, recordType: "SetlistPerformer", recordName: name))
        }

        // 差分が空 = 何も変えずに保存した。サーバに送るものが無いので、
        // 「修正リクエストを送信しました」の表示も出さずに閉じる (何も送っていないため)。
        guard !ops.isEmpty else { return true }

        let outcome = try await EditService.shared.submitMaster(ops: ops, summary: "セトリ編集")
        if case .applied = outcome { return true }
        return false
    }

    /// SetlistPerformer の決定論的 recordName。seed / CKRecordMapper と同じ規約。
    static func performerRecordName(itemId: String, idolId: String) -> String {
        "setlist_performers-\(itemId)-\(idolId)"
    }
}

// MARK: - Editable row model

struct EditableSetlistRow: Identifiable {
    let id = UUID()
    var existingItemId: String?
    var songId: String
    var songTitle: String
    var section: String?
    var castIds: Set<String>
}

/// Sheet の `item:` バインディング用に UUID をそのまま渡せる薄いラッパ。
struct PickerSheetRowId: Identifiable, Equatable {
    let id: UUID
}

// MARK: - Row view

private struct SetlistEditRow: View {
    @Binding var row: EditableSetlistRow
    let idolById: [String: Idol]
    let onPickSong: () -> Void
    let onPickCasts: () -> Void

    /// 保存値 (日本語のまま)。画面に出す名前は `sectionLabels`。
    private let sections = ["本編", "アンコール", "MC", "ダブルアンコール"]
    /// `sections` と同じ並び。
    private var sectionLabels: [String] {
        [
            String(localized: L10n.Events.setlistMainSection),
            String(localized: L10n.Events.setlistEncore),
            "MC",
            String(localized: L10n.Events.setlistDoubleEncore),
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.gap) {
            Button(action: onPickSong) {
                ImasRow(
                    title: row.songId.isEmpty ? String(localized: L10n.Events.setlistEditPickSong) : row.songTitle,
                    leading: .icon("music.note", tone: .neutral),
                    trailing: .chevron,
                    density: .compact,
                    emphasis: row.songId.isEmpty ? .dimmed : .normal,
                    titleLineLimit: 2,
                    titleRole: .rowLabel
                )
            }
            .buttonStyle(.imasRow)

            ImasSegmented(labels: sectionLabels, selection: Binding(
                get: { sections.firstIndex(of: row.section ?? "本編") ?? 0 },
                set: { row.section = (sections[$0] == "本編") ? nil : sections[$0] }
            ))

            Button(action: onPickCasts) {
                ImasRow(
                    title: row.castIds.isEmpty ? String(localized: L10n.Events.setlistEditNoPerformers) : performerNames(),
                    leading: .icon("person.2", tone: .neutral),
                    trailing: .chevron,
                    density: .compact,
                    emphasis: row.castIds.isEmpty ? .dimmed : .normal,
                    // 全体曲は 74 人まで出演することがあるので、行数は実質無制限にする
                    // (以前は制限なしで全員出していた)。
                    titleLineLimit: 99,
                    titleRole: .rowLabel
                )
            }
            .buttonStyle(.imasRow)
        }
        .padding(.vertical, DS.Space.gapTight)
    }

    private func performerNames() -> String {
        row.castIds
            .compactMap { idolById[$0]?.name }
            .sorted()
            .joined(separator: " / ")
    }
}
