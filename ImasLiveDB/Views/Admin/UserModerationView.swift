import os
import SwiftUI

/// admin 専用: 1 ユーザーのモデレーション画面。
///
/// 確定モデル (即時オープン編集 + 事後モデレーション) における荒らし対処の中枢。
///   1. そのユーザーの編集履歴を一覧 (`GET /admin/users/:id/edits`) して被害範囲を確認
///   2. BAN (書き込み遮断) … `POST /admin/ban`
///   3. 全編集の一括 revert (データ修復) … `POST /admin/revert-user`
///      - まず dryRun=true でプレビュー (CloudKit を触らず巻き戻し対象 + 予測 outcome を集計)
///      - 確認後 dryRun=false で実行。同時 BAN も選べる
///      - 他ユーザーの後続編集はサーバ既定で常に保護 (巻き戻し対象から自動除外)
///
/// 遷移元: 確定契約 §1 で公開フィードは編集者匿名性のため editorId を返さないため、
/// admin は MyPage の管理者セクションから対象ユーザー ID を指定して開く。
/// admin 判定は AuthService.isAdmin (起動時 refreshMe で最新化) で UI ゲートし、
/// 実権限はサーバ checkIsAdmin が再判定する (二重ガード)。
struct UserModerationView: View {
    let userId: String
    /// 表示用の編集者ラベル (呼び出し側が分かっていれば渡す。通常はサーバの
    /// `GET /admin/users/:id/edits` の user.displayName で上書きされる)。
    var displayName: String?

    @State private var edits: [AdminUserEdit] = []
    @State private var total = 0
    /// サーバ権威の表示名 (GET /admin/users/:id/edits の user.displayName)。
    @State private var serverDisplayName: String?
    @State private var isLoading = false
    @State private var isLoadingMore = false
    @State private var loadError: String?

    // revert フロー
    @State private var alsoBan = true
    @State private var preview: UserRevertResult?
    /// preview が dry_run プレビュー由来 (true) か実行結果 (false) かを区別する。
    @State private var isPreviewSnapshot = false
    @State private var isPreviewing = false
    @State private var isExecuting = false
    @State private var showExecuteConfirm = false
    @State private var resultMessage: String?

    // 単独 BAN
    @State private var isBanning = false
    @State private var didBan = false
    @State private var isRemovingAvatar = false

    @State private var actionError: String?

    var body: some View {
        List {
            summarySection
            moderationSection
            if let preview { previewSection(preview) }
            editsSection
        }
        .navigationTitle("ユーザー管理")
        .navigationBarTitleDisplayMode(.inline)
        .task { if edits.isEmpty { await loadEdits() } }
        .refreshable { await loadEdits() }
        .confirmationDialog(
            "全編集を取り消しますか？",
            isPresented: $showExecuteConfirm,
            titleVisibility: .visible
        ) {
            Button(alsoBan ? "取り消して BAN する" : "取り消す", role: .destructive) {
                AppAnalytics.tap("user_moderation.execute_revert")
                Task { await executeRevert() }
            }
            Button("やめる", role: .cancel) {}
        } message: {
            Text(executeConfirmMessage)
        }
        .alert("完了", isPresented: Binding(
            get: { resultMessage != nil },
            set: { if !$0 { resultMessage = nil } }
        )) {
            Button("OK") { resultMessage = nil }
        } message: {
            Text(resultMessage ?? "")
        }
        .imasErrorAlert("エラー", message: Binding(
            get: { actionError },
            set: { actionError = $0 }
        ))
        .trackScreen("user_moderation")
    }

    // MARK: - Summary

    @ViewBuilder
    private var summarySection: some View {
        Section {
            VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                Text(serverDisplayName ?? displayName ?? "ユーザー")
                    .font(.imasHeadline)
                Text("ID: …\(userIdSuffix)")
                    .font(.imasCaption)
                    .foregroundStyle(DS.ink2)
                    .textSelection(.enabled)
                if didBan {
                    ImasBadge(text: "BAN 済み", kind: .negative, systemImage: "nosign")
                }
            }
            .padding(.vertical, DS.sp1)
        } header: {
            Text("対象ユーザー")
        } footer: {
            Text("編集件数: \(total) 件")
        }
    }

    // MARK: - Moderation actions

    @ViewBuilder
    private var moderationSection: some View {
        Section {
            Toggle("取り消しと同時に BAN する", isOn: $alsoBan)

            ImasButton(title: "取り消し対象をプレビュー", systemImage: "list.bullet.rectangle", role: .secondary,
                      isLoading: isPreviewing) {
                AppAnalytics.tap("user_moderation.preview_revert")
                Task { await runPreview() }
            }
            .disabled(isPreviewing || isExecuting)
            .listRowInsets(EdgeInsets())
            .padding(.horizontal, DS.Space.rowH)
            .padding(.vertical, DS.Space.gapTight)

            ImasButton(title: "全編集を取り消す", systemImage: "arrow.uturn.backward.circle", role: .destructive,
                      isLoading: isExecuting) {
                AppAnalytics.tap("user_moderation.revert_tap")
                showExecuteConfirm = true
            }
            .disabled(isExecuting || isPreviewing || total == 0)
            .listRowInsets(EdgeInsets())
            .padding(.horizontal, DS.Space.rowH)
            .padding(.vertical, DS.Space.gapTight)

            ImasButton(title: didBan ? "BAN 済み" : "BAN のみ (書き込み遮断)", systemImage: "nosign", role: .destructive,
                      isLoading: isBanning) {
                AppAnalytics.tap("user_moderation.ban_only")
                Task { await banOnly() }
            }
            .disabled(isBanning || didBan)
            .listRowInsets(EdgeInsets())
            .padding(.horizontal, DS.Space.rowH)
            .padding(.vertical, DS.Space.gapTight)

            // 不適切なプロフィール画像を消す (本人には頭文字の表示に戻る)。
            ImasButton(title: "プロフィール画像を消す", systemImage: "person.crop.circle.badge.xmark", role: .destructive,
                      isLoading: isRemovingAvatar) {
                AppAnalytics.tap("user_moderation.remove_avatar")
                Task { await removeAvatar() }
            }
            .disabled(isRemovingAvatar)
            .listRowInsets(EdgeInsets())
            .padding(.horizontal, DS.Space.rowH)
            .padding(.vertical, DS.Space.gapTight)
        } header: {
            Text("モデレーション")
        } footer: {
            Text("他ユーザーが後から編集した項目は自動で保護され、巻き戻し対象から除外されます。")
        }
    }

    // MARK: - Preview (dry run)

    @ViewBuilder
    private func previewSection(_ p: UserRevertResult) -> some View {
        Section {
            revertCounts(p)
                .listRowInsets(EdgeInsets())
            ForEach(p.items.prefix(50)) { item in
                ImasRecordRow(
                    systemImage: outcomeIcon(item.outcome),
                    tone: outcomeTone(item.outcome),
                    title: "編集 #\(item.batchId)",
                    subtitle: (item.reason?.isEmpty == false) ? item.reason : nil,
                    trailing: .badge(ImasBadge(text: item.outcome.label, kind: outcomeBadgeKind(item.outcome)))
                )
            }
        } header: {
            Text(isPreviewSnapshot ? "取り消しプレビュー (未実行)" : "取り消し結果")
        }
    }

    private func outcomeIcon(_ outcome: RevertOutcome) -> String {
        if outcome.isReverted { return "arrow.uturn.backward.circle.fill" }
        if outcome.isFailed { return "exclamationmark.triangle.fill" }
        return "shield.lefthalf.filled" // 保護スキップ系
    }

    /// 結果ごとの記号の色味 (`ImasIconTile.Tone`)。「失敗」だけ目立たせ、残りは色で分けない。
    private func outcomeTone(_ outcome: RevertOutcome) -> ImasIconTile.Tone {
        if outcome.isFailed { return .negative }
        if outcome.isReverted { return .positive }
        return .neutral
    }

    /// 結果ラベルの札の種類。巻き戻し/失敗/スキップを色でなく文字で見分ける。
    private func outcomeBadgeKind(_ outcome: RevertOutcome) -> ImasBadge.Kind {
        if outcome.isFailed { return .negative }
        if outcome.isReverted { return .positive }
        return .neutral
    }

    @ViewBuilder
    private func revertCounts(_ p: UserRevertResult) -> some View {
        // スキップ = 競合保護 (skipped) + 既 revert (alreadyReverted)。どちらも巻き戻しを
        // 安全に見送ったケースなので 1 つの「スキップ」にまとめて見せる。
        ImasStatGrid(columns: 3) {
            ImasStatTile(value: "\(p.reverted)", label: "巻き戻し")
            ImasStatTile(value: "\(p.skipped + p.alreadyReverted)", label: "スキップ")
            ImasStatTile(value: "\(p.failed)", label: "失敗")
        }
    }

    // MARK: - Edits list

    @ViewBuilder
    private var editsSection: some View {
        Section("最近の編集") {
            if isLoading && edits.isEmpty {
                ImasInlineLoading()
            } else if let loadError, edits.isEmpty {
                Text(loadError)
                    .font(.imasSubhead)
                    .foregroundStyle(DS.ink2)
            } else if edits.isEmpty {
                Text("編集はありません")
                    .font(.imasSubhead)
                    .foregroundStyle(DS.ink2)
            } else {
                let times = EditFeedFormat.relativeTimes(edits.map { ($0.id, $0.createdDate) })
                ForEach(edits) { edit in
                    ImasRecordRow(
                        leading: .icon(EditFeedFormat.recordTypeIcon(edit.recordType), tone: .themed, seed: edit.recordType),
                        title: edit.opCount > 1
                            ? "\(EditFeedFormat.recordTypeLabel(edit.recordType)) (\(edit.opCount)件)"
                            : EditFeedFormat.recordTypeLabel(edit.recordType),
                        subtitle: times[edit.id] ?? "",
                        badges: edit.reverted ? [ImasBadgeSpec(text: "差戻し済み", kind: .negative)] : []
                    )
                    // 最後の行が見えたら続きを読む (1 回 50 件。前は 50 件で切れていた)。
                    .task(id: edit.id) {
                        if edit.id == edits.last?.id { await loadMoreEdits() }
                    }
                }
                if isLoadingMore {
                    ImasInlineLoading()
                }
            }
        }
    }

    // MARK: - Derived

    private var userIdSuffix: String {
        String(userId.suffix(8))
    }

    private var executeConfirmMessage: String {
        var msg = "このユーザーの編集 \(total) 件を編集前の状態に戻します。他ユーザーが後から編集した項目は自動で保護されます。"
        if alsoBan { msg += " 同時にこのユーザーを BAN します。" }
        return msg
    }

    // MARK: - Actions

    private func loadEdits() async {
        isLoading = true
        loadError = nil
        defer { isLoading = false }
        do {
            let page = try await AdminModerationService.shared.userEdits(userId: userId, offset: 0, limit: Self.editsPageSize)
            edits = page.edits
            total = page.total
            serverDisplayName = page.user?.displayName
            // サーバ権威の BAN 状態を反映 (既に BAN 済みのユーザーは BAN ボタンを畳む)。
            if page.user?.isBanned == true { didBan = true }
        } catch {
            loadError = friendlyError(error)
            Logger.community.error("admin_user_edits_failed: \(error.localizedDescription)")
        }
    }

    /// 2 ページ目以降。失敗しても一覧は残し、次に最後の行が見えたときにまた読む。
    private func loadMoreEdits() async {
        guard !isLoading, !isLoadingMore, edits.count < total else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        do {
            let page = try await AdminModerationService.shared.userEdits(
                userId: userId, offset: edits.count, limit: Self.editsPageSize)
            let known = Set(edits.map(\.id))
            edits += page.edits.filter { !known.contains($0.id) }
            total = page.total
            // 件数が残っているのに空が返ったら、それ以上は読まない (同じ所を読み続けない)。
            if page.edits.isEmpty { total = edits.count }
        } catch {
            Logger.community.error("admin_user_edits_more_failed: \(error.localizedDescription)")
        }
    }

    private static let editsPageSize = 50

    private func runPreview() async {
        guard !isPreviewing else { return }
        isPreviewing = true
        defer { isPreviewing = false }
        do {
            // dry_run はプレビューのみ。CloudKit を一切叩かず予測 outcome だけ集計する
            // (banned=false 固定)。同時 BAN は実行時にだけ効かせるため alsoBan=false で呼ぶ。
            let result = try await AdminModerationService.shared.revertUser(
                userId: userId,
                alsoBan: false,
                dryRun: true
            )
            preview = result
            isPreviewSnapshot = true
        } catch {
            actionError = friendlyError(error)
        }
    }

    private func executeRevert() async {
        guard !isExecuting else { return }
        isExecuting = true
        defer { isExecuting = false }
        do {
            let result = try await AdminModerationService.shared.revertUser(
                userId: userId,
                alsoBan: alsoBan,
                dryRun: false
            )
            preview = result
            isPreviewSnapshot = false
            if result.banned { didBan = true }
            let skippedTotal = result.skipped + result.alreadyReverted
            resultMessage = "巻き戻し \(result.reverted) 件 / スキップ \(skippedTotal) 件 / 失敗 \(result.failed) 件"
                + (result.banned ? "\nこのユーザーを BAN しました。" : "")
            await loadEdits()
        } catch {
            actionError = friendlyError(error)
        }
    }

    private func banOnly() async {
        guard !isBanning else { return }
        isBanning = true
        defer { isBanning = false }
        do {
            try await AdminModerationService.shared.ban(userId: userId)
            didBan = true
            resultMessage = "このユーザーを BAN しました (書き込み遮断)。編集の巻き戻しは別途実行できます。"
        } catch {
            actionError = friendlyError(error)
        }
    }

    private func removeAvatar() async {
        guard !isRemovingAvatar else { return }
        isRemovingAvatar = true
        defer { isRemovingAvatar = false }
        do {
            let removed = try await AdminModerationService.shared.removeAvatar(userId: userId)
            resultMessage = removed ? "プロフィール画像を消しました。" : "このユーザーはプロフィール画像を設定していません。"
        } catch {
            actionError = friendlyError(error)
        }
    }

    private func friendlyError(_ error: Error) -> String {
        if case APIClientError.notAuthorized = error {
            return "権限がありません (管理者のみ)。"
        }
        return "操作に失敗しました: \(error.localizedDescription)"
    }
}
