import os
import SwiftUI

/// 任意のマスタレコード (Event / Show / Song / Idol / SetlistItem 等) の編集履歴ビューア。
/// `GET /master/:recordType/:recordName/history` を新しい順で読み、誰がいつ何を変えたかを見せる。
///
/// 各 DetailView の toolbar / メニューから `EditHistoryView(recordType:recordName:title:)` を
/// sheet または NavigationLink で開く。オープン編集モデルでは「相互監視」が荒らし抑止の柱なので、
/// 履歴をユーザーに広く公開する (誰でも閲覧可。編集者は表示名のみ・メール非露出)。
///
/// 表示方針:
/// - update: 変更されたフィールドを「ラベル: 旧 → 新」で列挙 (changed_fields + before/after diff)。
/// - create: 「新規追加」。delete: 「削除」。snapshot: 「セットリスト更新」(ShowSetlist 丸ごと)。
/// - revert 済みの編集には「差戻し済み」ラベルを付ける。
struct EditHistoryView: View {
    let recordType: String
    let recordName: String
    /// 画面タイトルに添えるレコード名 (例: 公演名 / 曲名)。省略時は record_type ラベル。
    var title: String?

    @State private var entries: [RecordHistoryEntry] = []
    /// 続きのカーソル。nil なら最後まで読んだ。
    @State private var next: String?
    @State private var isLoadingMore = false
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        let times = EditFeedFormat.relativeTimes(entries.map { ($0.id, $0.createdDate) })
        return ScrollView {
            LazyVStack(spacing: DS.Space.gapLoose) {
                ForEach(entries) { entry in
                    HistoryRow(entry: entry, recordType: recordType, timeLabel: times[entry.id] ?? "")
                }
                // 末尾まで来たら古い履歴を 30 件ずつ読み足す。
                if next != nil {
                    ImasInlineLoading()
                        .onAppear { Task { await loadMore() } }
                }
            }
            .padding(.horizontal, DS.sp5)
            .padding(.vertical, DS.sp4)
        }
        .background(DS.bg)
        .navigationTitle(String(localized: L10n.Components.historyTitle))
        .navigationBarTitleDisplayMode(.inline)
        .overlay {
            if isLoading && entries.isEmpty {
                ImasLoadingState(title: String(localized: L10n.Components.historyLoading))
            } else if entries.isEmpty && !isLoading && errorMessage == nil {
                ImasEmptyState(
                    systemImage: "clock.arrow.circlepath",
                    title: String(localized: L10n.Components.historyEmptyTitle),
                    message: String(localized: L10n.Components.historyEmptyMessage)
                )
            } else if let errorMessage, entries.isEmpty {
                ImasEmptyState(
                    systemImage: "exclamationmark.triangle",
                    title: String(localized: L10n.Units.detailLoadErrorTitle),
                    message: errorMessage,
                    actionTitle: String(localized: L10n.Common.actionRetry),
                    action: { Task { await reload() } }
                )
            }
        }
        .refreshable { await reload() }
        .task {
            if entries.isEmpty { await reload() }
        }
        .trackScreen("edit_history")
    }

    private func reload() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            (entries, next) = try await EditFeedService.shared.recordHistory(
                recordType: recordType,
                recordName: recordName
            )
        } catch {
            errorMessage = error.localizedDescription
            Logger.community.error("record_history_failed: \(error.localizedDescription)")
        }
    }

    private func loadMore() async {
        guard let cursor = next, !isLoadingMore, !isLoading else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        do {
            let page = try await EditFeedService.shared.recordHistory(
                recordType: recordType,
                recordName: recordName,
                before: cursor
            )
            // 待っている間に読み直しで入れ替わっていたら付け足さない。
            guard next == cursor else { return }
            let known = Set(entries.map(\.id))
            entries += page.entries.filter { !known.contains($0.id) }
            next = page.next
        } catch {
            Logger.community.error("record_history_more_failed: \(error.localizedDescription)")
        }
    }
}

// MARK: - History row

private struct HistoryRow: View {
    let entry: RecordHistoryEntry
    let recordType: String
    /// 相対時刻 (一覧がまとめて作る)。
    let timeLabel: String

    var body: some View {
        ImasCard {
            ImasRecordRow(
                systemImage: "pencil",
                title: title,
                subtitle: entry.editorDisplayLabel,
                badges: badges,
                // 時刻は独立した値として末尾に出す (長い表示名でも隠れない)。
                trailing: .value(timeLabel)
            ) {
                if case .update = Op(entry.op), !entry.changedFields.isEmpty {
                    VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                        ForEach(entry.changedFields, id: \.self) { field in
                            FieldDiffRow(
                                label: EditFieldLabel.label(for: field),
                                before: entry.before?[field],
                                after: entry.after?[field]
                            )
                        }
                    }
                }
            }
        }
    }

    /// 操作の種類 (`EditFeedFormat.opBadgeKind` と対にする、画面固有の分岐用)。
    private enum Op { case create, delete, snapshot, update
        init(_ raw: String) {
            switch raw {
            case "create": self = .create
            case "delete": self = .delete
            case "snapshot": self = .snapshot
            default: self = .update
            }
        }
    }

    private var title: String {
        switch Op(entry.op) {
        case .create: return String(localized: L10n.Components.historyCreated)
        case .delete: return String(localized: L10n.Components.historyDeleted)
        case .snapshot: return String(localized: L10n.Components.historySetlistUpdated)
        case .update: return String(localized: L10n.Components.historyUpdated)
        }
    }

    private var badges: [ImasBadgeSpec] {
        var specs = [ImasBadgeSpec(text: EditFeedFormat.opLabel(entry.op), kind: EditFeedFormat.opBadgeKind(entry.op))]
        if entry.source == "revert" || entry.source == "admin", entry.op != "revert" {
            specs.append(ImasBadgeSpec(text: entry.source == "admin" ? String(localized: L10n.Components.historyByAdmin) : String(localized: L10n.Components.historyRollback), kind: .attention))
        }
        if entry.reverted {
            specs.append(ImasBadgeSpec(text: String(localized: L10n.Components.historyReverted), kind: .negative))
        }
        return specs
    }
}

// MARK: - Field diff row

private struct FieldDiffRow: View {
    let label: String
    let before: JSONValue?
    let after: JSONValue?

    var body: some View {
        ImasCard(style: .inset, padding: DS.Space.gap) {
            VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                Text(label).imasText(.sectionLabel)
                HStack(alignment: .top, spacing: DS.Space.gapTight) {
                    Text(before?.displayString ?? String(localized: L10n.Components.historyNoValue))
                        .imasText(.meta)
                        .strikethrough(true, color: DS.ink3)
                        .lineLimit(2)
                    Image(systemName: "arrow.right").imasText(.meta)
                    Text(after?.displayString ?? String(localized: L10n.Components.historyNoValue)).imasText(.note, color: DS.ink).lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Field label mapping

/// CloudKit フィールド名 (camelCase) → 画面に出す名前。履歴 diff の見出しに使う。
/// オープン編集で実際に編集対象になるフィールド (各 *EditView の fields) を網羅する。
/// 未知のフィールドはキー名をそのまま見せる (網羅漏れでも壊れない)。
enum EditFieldLabel {
    private static func resource(for field: String) -> LocalizedStringResource? {
        switch field {
        // 共通
        case "modifiedAt": return L10n.Components.historyFieldUpdatedAt
        case "deletedAt": return L10n.Components.historyFieldDeleted
        case "brandId": return L10n.Events.infoBrand
        case "name": return L10n.Components.historyFieldName
        case "title": return L10n.Songs.editTitle
        case "sortOrder": return L10n.Components.historyFieldSortOrder
        case "position": return L10n.Components.historyFieldPosition
        // Event
        case "startDate": return L10n.Components.historyFieldStartDate
        case "endDate": return L10n.Components.historyFieldEndDate
        case "venue": return L10n.Events.infoVenue
        case "city": return L10n.Components.historyFieldCity
        case "officialUrl": return L10n.Components.historyFieldOfficialUrl
        case "eventType": return L10n.Songs.editType
        // Show
        case "eventId": return L10n.Nav.destinationEvents
        case "showDate": return L10n.Components.historyFieldShowDate
        case "openTime": return L10n.Components.historyFieldOpenTime
        case "startTime": return L10n.Components.historyFieldStartTime
        case "dayLabel": return L10n.Components.historyFieldDayLabel
        // Song
        case "artworkUrl": return L10n.Components.historyFieldArtwork
        case "releaseDate": return L10n.Songs.editFirstAppearance
        case "streamingDate": return L10n.Songs.editStreamingDate
        case "cdReleaseDate": return L10n.Songs.editCdDate
        case "firstAppearanceNote": return L10n.Songs.editFirstAppearanceNote
        case "kana": return L10n.Components.historyFieldKana
        case "romaji": return L10n.Idols.editRomaji
        // SetlistItem
        case "songId": return L10n.Songs.song
        case "showId": return L10n.Calendar.filterShow
        case "blockLabel": return L10n.Components.historyFieldBlock
        case "note": return L10n.Components.note
        case "isEncore": return L10n.Components.historyFieldEncore
        // SetlistPerformer / ShowCast
        case "idolId": return L10n.Idols.listTabIdols
        case "castId": return L10n.Components.historyFieldCast
        case "setlistItemId": return L10n.Components.historyFieldSetlistItem
        // Idol
        case "kanaName": return L10n.Components.historyFieldKana
        case "color": return L10n.Components.historyFieldColor
        case "height": return L10n.Idols.sortHeight
        case "birthday": return L10n.Idols.sortBirthday
        case "bloodType": return L10n.Idols.editBloodType
        case "age": return L10n.Idols.sortAge
        default: return nil
        }
    }

    static func label(for field: String) -> String {
        if let resource = resource(for: field) { return String(localized: resource) }
        switch field {
        // どの言語でも同じ名前。
        case "appleMusicId": return "Apple Music ID"
        case "isMc": return "MC"
        case "cv": return "CV"
        default: return field
        }
    }
}
