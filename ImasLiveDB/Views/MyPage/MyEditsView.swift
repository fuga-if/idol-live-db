import os
import SwiftUI

/// 自分の編集 batch 一覧 (`GET /me/edits`) と、本人による各 batch の revert (`POST /edits/:batchId/revert`)。
///
/// 確定モデル: 即時オープン編集 + 事後モデレーション。本人 revert を v1 で開放しているため、
/// ユーザーは自分が行った編集を後から打ち消せる (誤編集の自己修正)。
/// - revert は CloudKit ハード削除を伝播しないため、サーバ側で soft delete / before
///   スナップショットへの forceUpdate として安全に逆適用される (契約 v2 #1)。
/// - 既に revert 済み / revert 操作自体の batch は再 revert させない (`EditFeedEntry.isRevertable`)。
/// - revert 成功後はその行を「差戻し済み」状態に楽観更新し、リストからは消さずに残す
///   (履歴の連続性を保つ。サーバも revert を新規 edit_history として記録する)。
struct MyEditsView: View {
    @State private var entries: [EditFeedEntry] = []
    @State private var page = 1
    @State private var hasMore = true
    @State private var isLoading = false
    @State private var isLoadingMore = false
    @State private var errorMessage: String?

    /// revert 確認中の対象 batch。
    @State private var revertTarget: EditFeedEntry?
    /// revert 実行中の batchId (二度押し防止 + スピナー表示)。
    @State private var revertingId: Int?
    /// 楽観的に revert 済みへ倒した batchId 群 (サーバ反映成功で確定)。
    @State private var locallyReverted: Set<Int> = []

    private let limit = 20

    var body: some View {
        let times = EditFeedFormat.relativeTimes(entries.map { ($0.id, $0.createdDate) })
        return ScrollView {
            LazyVStack(spacing: DS.Space.gap) {
                ForEach(entries) { entry in
                    MyEditRow(
                        entry: entry,
                        timeLabel: times[entry.id] ?? "",
                        isReverted: isReverted(entry),
                        isReverting: revertingId == entry.id,
                        onRevert: { revertTarget = entry }
                    )
                    .onAppear { maybeLoadMore(currentItem: entry) }
                }

                if isLoadingMore {
                    ImasInlineLoading()
                }
            }
            .padding(.horizontal, DS.Space.screen)
            .padding(.vertical, DS.Space.gapLoose)
        }
        .background(DS.bg)
        .navigationTitle(String(localized: L10n.Mypage.editsTitle))
        .navigationBarTitleDisplayMode(.inline)
        .trackScreen("my_edits")
        .overlay {
            if isLoading && entries.isEmpty {
                ImasLoadingState(title: String(localized: L10n.Mypage.loading))
            } else if entries.isEmpty && !isLoading {
                ImasEmptyState(
                    systemImage: "square.and.pencil",
                    title: String(localized: L10n.Mypage.editsEmptyTitle),
                    message: String(localized: L10n.Mypage.editsEmptyMessage)
                )
            }
        }
        .refreshable { await reload() }
        .task {
            if entries.isEmpty { await reload() }
        }
        .confirmationDialog(
            String(localized: L10n.Mypage.editsRevertTitle),
            isPresented: Binding(
                get: { revertTarget != nil },
                set: { if !$0 { revertTarget = nil } }
            ),
            titleVisibility: .visible,
            presenting: revertTarget
        ) { target in
            Button(String(localized: L10n.Mypage.editsRevertConfirm), role: .destructive) {
                Task { await revert(target) }
            }
            Button(String(localized: L10n.Mypage.stop), role: .cancel) { revertTarget = nil }
        } message: { target in
            Text(revertMessage(for: target))
        }
        .imasErrorAlert(String(localized: L10n.Common.errorTitle), message: $errorMessage)
    }

    // MARK: - State resolution

    private func isReverted(_ entry: EditFeedEntry) -> Bool {
        entry.reverted || locallyReverted.contains(entry.id)
    }

    private func revertMessage(for entry: EditFeedEntry) -> String {
        let label = EditFeedFormat.recordTypeLabel(entry.recordType)
        return String(localized: L10n.Mypage.editsRevertMessage(name: entry.summary ?? label))
    }

    // MARK: - Loading

    private func reload() async {
        isLoading = true
        defer { isLoading = false }
        page = 1
        do {
            let result = try await EditFeedService.shared.fetchEdits(
                page: 1, limit: limit, mine: true
            )
            entries = result.items
            locallyReverted.removeAll()
            hasMore = result.items.count >= limit
        } catch {
            errorMessage = errorText(error)
        }
    }

    private func maybeLoadMore(currentItem: EditFeedEntry) {
        guard hasMore, !isLoadingMore, !isLoading else { return }
        guard let idx = entries.firstIndex(where: { $0.id == currentItem.id }),
              idx >= entries.count - 3 else { return }
        Task { await loadMore() }
    }

    private func loadMore() async {
        guard hasMore, !isLoadingMore else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        let next = page + 1
        do {
            let result = try await EditFeedService.shared.fetchEdits(
                page: next, limit: limit, mine: true
            )
            let existing = Set(entries.map(\.id))
            let fresh = result.items.filter { !existing.contains($0.id) }
            entries.append(contentsOf: fresh)
            page = next
            hasMore = result.items.count >= limit
        } catch {
            // 一過性の失敗でページ送りを止めない (hasMore は触らない。次に末尾が見えたら読み直す。Android と同じ)。
            Logger.community.error("my_edits_load_more_failed: \(error.localizedDescription)")
        }
    }

    // MARK: - Revert

    private func revert(_ entry: EditFeedEntry) async {
        revertTarget = nil
        guard revertingId == nil else { return }
        revertingId = entry.id
        defer { revertingId = nil }
        do {
            let outcome = try await AdminModerationService.shared.revertBatch(batchId: entry.id)
            switch outcome {
            case .reverted, .alreadyReverted:
                // 楽観反映: 行は消さず「差戻し済み」へ。実データは次回同期で戻る。
                locallyReverted.insert(entry.id)
            case .skippedConflict:
                // 後続編集があり巻き戻せなかった (本人 revert は競合スキップ固定)。状態は変えない。
                errorMessage = String(localized: L10n.Mypage.editsRevertConflict)
            default:
                errorMessage = String(localized: L10n.Mypage.editsRevertFailed(reason: outcome.label))
            }
        } catch {
            if case APIClientError.notAuthorized = error {
                errorMessage = String(localized: L10n.Common.errorSessionExpired)
            } else {
                errorMessage = String(localized: L10n.Mypage.editsRevertError(reason: error.localizedDescription))
            }
        }
    }

    private func errorText(_ error: Error) -> String {
        if case APIClientError.rateLimited = error {
            return String(localized: L10n.Mypage.tooManyRequests)
        }
        return String(localized: L10n.Mypage.loadFailed(reason: error.localizedDescription))
    }
}

// MARK: - Row

private struct MyEditRow: View {
    let entry: EditFeedEntry
    /// 相対時刻 (一覧がまとめて作る)。
    let timeLabel: String
    let isReverted: Bool
    let isReverting: Bool
    let onRevert: () -> Void

    var body: some View {
        ImasCard {
            HStack(alignment: .top, spacing: DS.Space.rowGap) {
                EditTypeIcon(recordType: entry.recordType)

                VStack(alignment: .leading, spacing: DS.Space.gap) {
                    HStack(spacing: DS.Space.gapTight) {
                        OpBadge(op: entry.op)
                        if isReverted {
                            ImasBadge(text: String(localized: L10n.Mypage.editsReverted), kind: .negative)
                        }
                        Spacer(minLength: DS.Space.gapTight)
                        Text(timeLabel).imasText(.meta)
                    }

                    Text(entry.summary ?? EditFeedFormat.recordTypeLabel(entry.recordType))
                        .imasText(.rowLabel, color: isReverted ? DS.ink2 : DS.ink)
                        .strikethrough(isReverted, color: DS.ink2)
                        .fixedSize(horizontal: false, vertical: true)

                    footer
                }
            }
        }
    }

    @ViewBuilder
    private var footer: some View {
        HStack {
            if entry.goodCount > 0 {
                Label("\(entry.goodCount)", systemImage: "hands.clap.fill")
                    .imasText(.note, color: DS.pick)
            }
            Spacer()
            if entry.isRevertable && !isReverted {
                ImasButton(title: String(localized: L10n.Mypage.editsRevertConfirm), systemImage: "arrow.uturn.backward",
                           role: .destructive, size: .small, isLoading: isReverting) {
                    AppAnalytics.tap("my_edits.revert")
                    onRevert()
                }
            }
        }
    }
}

// MARK: - Shared small components

/// record_type のアイコン (RecentEditsView・EditHistoryView と共有)。地は敷かず記号だけ。
struct EditTypeIcon: View {
    let recordType: String
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let design = EditFeedFormat.recordTypeDesign(recordType, scheme: scheme)
        ImasIconTile(systemImage: design.icon, size: .s44, tone: .themed,
                     seed: ColorMath.hexString(from: design.color))
    }
}

/// op バッジ (RecentEditsView・EditHistoryView と共有)。色で種別を分けず、文字で言う。
struct OpBadge: View {
    let op: String

    var body: some View {
        ImasBadge(text: EditFeedFormat.opLabel(op), kind: EditFeedFormat.opBadgeKind(op))
    }
}
