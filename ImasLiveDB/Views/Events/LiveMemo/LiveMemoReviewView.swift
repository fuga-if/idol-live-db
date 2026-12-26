import os
import SwiftUI

/// 反映する前の確認 (終演後)。歌った人は元の歌唱メンバーで下書きしてあるので、違う曲だけ直して
/// 「まとめて反映する」。**本番のセトリに書くのはこのボタン (と確かめのダイアログ) からだけ。**
struct LiveMemoReviewView: View {
    let show: Show
    let entries: [LiveMemoEntry]
    /// 反映できたとき。
    var onApplied: () -> Void

    @Environment(AppDatabase.self) private var database
    @State private var rows: [LiveMemoDraftRow] = []
    /// 行 (曲順) → 歌った人の 1 行 (コアが組む)。
    @State private var singerLines: [UInt32: String] = [:]
    @State private var units: [LiveMemoUnit] = []
    @State private var pickerRow: LiveMemoPickTarget?
    @State private var confirming = false
    @State private var isSubmitting = false
    @State private var errorMessage: String?
    @State private var notice: String?

    private var texts: LiveMemoTexts { LiveMemoModel.texts }
    private var songRows: [LiveMemoDraftRow] { rows.filter { $0.divider == nil } }
    private var missingSingers: Int { songRows.filter(\.singerIds.isEmpty).count }

    var body: some View {
        List {
            ImasNote(texts.reviewNote)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                if let divider = row.divider {
                    ImasLiveMemoReviewDivider(label: divider)
                        .listRowSeparator(.hidden)
                } else {
                    Button {
                        AppAnalytics.tap("live_memo.review.pick")
                        pickerRow = LiveMemoPickTarget(index: index)
                    } label: {
                        ImasLiveMemoReviewRow(
                            number: row.number,
                            title: row.title,
                            singers: singerLines[row.number] ?? "",
                            pickPrompt: texts.pickSingers,
                            note: row.note
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(DS.bg)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            ImasButton(title: texts.submit, role: .primary, size: .large) {
                AppAnalytics.tap("live_memo.submit.ask")
                confirming = true
            }
            .disabled(songRows.isEmpty || isSubmitting)
            .padding(.horizontal, DS.sp5)
            .padding(.vertical, DS.sp3)
            .background(.bar)
        }
        .navigationTitle(texts.reviewTitle)
        .navigationBarTitleDisplayMode(.inline)
        .imasSavingOverlay(isSubmitting, label: String(localized: L10n.Events.liveMemoApplying))
        .imasErrorAlert(String(localized: L10n.Events.liveMemoApplyFailed), message: $errorMessage)
        .alert(notice ?? "", isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) {
            Button("OK") {}
        }
        .alert(String(localized: L10n.Events.liveMemoApplyConfirmTitle), isPresented: $confirming) {
            Button(String(localized: L10n.Events.liveMemoApply)) { Task { await submit() } }
            Button(String(localized: L10n.Events.liveMemoStop), role: .cancel) {}
        } message: {
            Text(confirmMessage)
        }
        .sheet(item: $pickerRow) { target in
            if rows.indices.contains(target.index) {
                LiveMemoItemEditor(
                    songTitle: rows[target.index].title,
                    units: units,
                    initialNote: rows[target.index].note,
                    initialSingerIds: rows[target.index].singerIds
                ) { note, singers in
                    rows[target.index].note = note
                    rows[target.index].singerIds = singers ?? []
                    pickerRow = nil
                    Task { await refreshLines() }
                }
                .environment(database)
            }
        }
        .task { await load() }
        .trackScreen("live_memo_review")
    }

    private var confirmMessage: String {
        if missingSingers > 0 {
            return String(localized: L10n.Events.liveMemoApplyConfirmMessageMissing(
                show: show.name, songs: songRows.count, missing: missingSingers
            ))
        }
        return String(localized: L10n.Events.liveMemoApplyConfirmMessage(show: show.name, songs: songRows.count))
    }

    // MARK: - 読み込み

    private func load() async {
        do {
            let showId = show.id
            let entries = entries
            rows = try await AppContainer.shared.coreSnapshot.withStore { @Sendable store in
                try store.liveMemoDraft(showId: showId, entries: entries)
            }
            units = try await AppContainer.shared.coreSnapshot.withStore { @Sendable store in try store.liveMemoUnits(showId: showId) }
        } catch {
            Logger.database.error("live_memo_draft_failed: \(error.localizedDescription)")
            errorMessage = String(localized: L10n.Events.liveMemoDraftFailed(reason: error.localizedDescription))
        }
        await refreshLines()
    }

    private func refreshLines() async {
        let showId = show.id
        let targets = songRows.map { ($0.number, $0.singerIds) }
        do {
            let lines = try await AppContainer.shared.coreSnapshot.withStore { @Sendable store in
                try targets.map { ($0.0, try store.liveMemoSingersLine(showId: showId, idolIds: $0.1)) }
            }
            singerLines = Dictionary(lines, uniquingKeysWith: { first, _ in first })
        } catch {
            Logger.database.error("live_memo_lines_failed: \(error.localizedDescription)")
        }
    }

    // MARK: - 反映

    private func submit() async {
        guard !isSubmitting else { return }
        #if DEBUG
        // 撮るためのハーネスで運営扱いにしているときは、本番に送らない。
        if ShowPagePreviewHarness.forcesLiveMemo {
            notice = "プレビューなので送りません"
            return
        }
        #endif
        isSubmitting = true
        defer { isSubmitting = false }
        do {
            let outcome = try await LiveMemoSubmitter.submit(show: show, rows: songRows)
            switch outcome {
            case .applied:
                AppAnalytics.tap("live_memo.submit.applied")
                onApplied()
            case .requested:
                // 運営でなくなっていた (権限が外れた) とき。メモは残す。
                notice = String(localized: L10n.Events.liveMemoRequested)
            }
        } catch let error as LiveMemoSubmitter.Failure {
            errorMessage = error.message
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// 歌った人を選ぶシートの対象 (確認の行の添字)。
struct LiveMemoPickTarget: Identifiable {
    let index: Int
    var id: Int { index }
}

/// メモをセトリにする。今のセトリ編集 (`SetlistEditView`) と同じ `POST /edits` を 1 回送り、
/// 直接反映できたら端末の DB も同じ中身に置き換える。
enum LiveMemoSubmitter {
    struct Failure: Error {
        let message: String
    }

    @MainActor
    static func submit(show: Show, rows: [LiveMemoDraftRow]) async throws -> EditService.MasterEditOutcome {
        guard AuthService.shared.isAdmin else {
            throw Failure(message: String(localized: L10n.Events.liveMemoNeedAdmin))
        }
        guard !rows.isEmpty else { throw Failure(message: String(localized: L10n.Events.liveMemoNoSongs)) }
        if let missing = rows.first(where: { $0.songId.isEmpty }) {
            throw Failure(message: String(localized: L10n.Events.liveMemoUnknownSong(number: Int(missing.number))))
        }
        // メモの間に誰かがセトリを入れていたら、重ねて作らない (セトリ編集で直してもらう)。
        let existing = try await AppContainer.shared.showReading.setlist(showId: show.id)
        guard existing.isEmpty else {
            throw Failure(message: String(localized: L10n.Events.liveMemoExists))
        }

        let items: [SetlistItem] = rows.enumerated().map { index, row in
            SetlistItem(
                id: "sli_\(UUID().uuidString.lowercased())",
                showId: show.id,
                songId: row.songId,
                position: index + 1,
                section: row.section,
                notes: row.note,
                unitName: nil,
                kind: nil
            )
        }
        var performers: [SetlistPerformer] = []
        for (item, row) in zip(items, rows) {
            for idolId in row.singerIds {
                performers.append(SetlistPerformer(setlistItemId: item.id, idolId: idolId))
            }
        }

        var ops: [EditService.EditOperation] = items.map { item in
            var fields: [String: AnyEncodable] = [
                "showId": AnyEncodable(item.showId),
                "songId": AnyEncodable(item.songId),
                "position": AnyEncodable(item.position),
            ]
            if let section = item.section { fields["section"] = AnyEncodable(section) }
            if let notes = item.notes { fields["notes"] = AnyEncodable(notes) }
            return EditService.EditOperation(op: .create, recordType: "SetlistItem", recordName: item.id, fields: fields)
        }
        ops += performers.map { performer in
            EditService.EditOperation(
                op: .create,
                recordType: "SetlistPerformer",
                recordName: SetlistEditView.performerRecordName(itemId: performer.setlistItemId, idolId: performer.idolId),
                fields: [
                    "setlistItemId": AnyEncodable(performer.setlistItemId),
                    "idolId": AnyEncodable(performer.idolId),
                ]
            )
        }

        let outcome = try await EditService.shared.submitMaster(ops: ops, summary: "セトリ入力 (ライブ中のメモ)")
        if case .applied = outcome {
            try await AppContainer.shared.showWriting.replaceSetlist(showId: show.id, items: items, performers: performers)
            Logger.database.notice("live_memo_applied show=\(show.id, privacy: .public) items=\(items.count) performers=\(performers.count)")
        }
        return outcome
    }
}
