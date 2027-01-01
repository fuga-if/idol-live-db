import SwiftUI

// =============================================================================
// お題のひとこと (docs/POLL-COMMENTS.md)
//
// PollCommentsSection   お題の詳細の List に差し込む区画 (書く入口・♥ の多い順に 3 件・すべて見る)。
// PollInlineComment     ランキングの行の真下に置く 1 件と「ほか2件」(投票先ごと)。
// PollCommentsListView  「すべて見る」の一覧 (♥ の多い順 / 新しい順)。投票先で絞った一覧にもなる。
// .pollCommentActions   書く・通報・非表示・消すのシート (区画と一覧で共通)。
//
// 行の並び・畳み方・言葉はコア (`pollCommentSection`)。ここは部品に流し込むだけ。
// =============================================================================

/// ひとことの札と帯に使う投票先 (端末のマスタで引いたもの)。
struct PollCommentEntityInfo {
    let name: String
    var seed: String?
    var brand: String?
}

private var commentTexts: PollCommentTexts { commentTextsByLanguage.value }
private let commentTextsByLanguage = PerLanguage { pollCommentTexts() }

// MARK: - 1 行

/// コアの行を部品に流し、左に引く操作を付ける。
private struct PollCommentRowCell: View {
    let row: PollCommentRow
    let vm: PollCommentsViewModel
    let entity: (String) -> PollCommentEntityInfo?
    /// 投票先の札を出すか。ランキングの行の真下では名前のくり返しになるので出さない (帯の色は残す)。
    var showsEntity = true

    var body: some View {
        switch row.kind {
        case .comment:
            let info = row.comment.entityId.flatMap(entity)
            ImasCommentRow(
                author: row.comment.authorName,
                entityName: row.comment.entityId == nil || !showsEntity ? nil : (info?.name ?? String(localized: L10n.Polls.commentVotedFor)),
                seed: info?.seed, brand: info?.brand,
                time: row.timeLabel, text: row.comment.body, badge: row.badge,
                likeCount: Int(row.comment.likeCount), liked: row.liked, canLike: row.canLike,
                onLike: { Task { await vm.toggleLike(row.comment.id) } },
                onBad: row.canBad ? { Task { await vm.toggleBad(row.comment.id) } } : nil,
                badLabel: commentTexts.badLabel, badAccessibilityLabel: commentTexts.badActionLabel
            )
            .imasSwipe(trailing: swipes, allowsFullSwipe: false)
        case .reported, .hiddenByMe, .badByMe:
            ImasCommentCollapsedRow(text: row.collapsedText ?? "", actionTitle: row.collapsedAction ?? "") {
                switch row.kind {
                case .reported: vm.reveal(row.comment.id)
                case .badByMe: Task { await vm.toggleBad(row.comment.id) }
                default: vm.restore(row)
                }
            }
        }
    }

    private var swipes: [ImasSwipeAction] {
        if row.isMine {
            guard row.canEdit else { return [] }
            return [
                ImasSwipeAction(.delete, title: commentTexts.swipeDelete) { vm.isConfirmingWithdraw = true },
                ImasSwipeAction(.edit, title: commentTexts.swipeEdit) { vm.startCompose() },
            ]
        }
        // 通報は Bad に置きかえた。左に引くと出すのは非表示だけ。
        var actions: [ImasSwipeAction] = []
        if row.canHide {
            actions.append(ImasSwipeAction(.hide, title: commentTexts.swipeHide) { vm.hideTarget = row.comment })
        }
        return actions
    }
}

/// 行を紙の 1 行ぶんずつ List に並べる。
private struct PollCommentRows: View {
    let rows: [PollCommentRow]
    let vm: PollCommentsViewModel
    let entity: (String) -> PollCommentEntityInfo?

    var body: some View {
        let last = rows.count - 1
        ForEach(Array(rows.enumerated()), id: \.element.comment.id) { index, row in
            PollCommentRowCell(row: row, vm: vm, entity: entity)
                .imasCommentSegment(isFirst: index == 0, isLast: index == last)
        }
    }
}

// MARK: - ランキングの行の下

/// 投票先の行の真下に置く 1 件と「ほか2件」。List の行として、投票先の行のすぐ後ろに並べる。
struct PollInlineComment: View {
    let item: PollCommentInline
    let vm: PollCommentsViewModel
    let entity: (String) -> PollCommentEntityInfo?
    /// 「ほか2件」。その投票先だけの一覧を開く。
    let onMore: () -> Void

    var body: some View {
        if let row = item.row {
            PollCommentRowCell(row: row, vm: vm, entity: entity, showsEntity: false)
                .imasInlineCommentRow(isLast: item.more == nil)
        }
        if let more = item.more {
            ImasInlineCommentMore(title: more, action: onMore)
        }
    }
}

/// 投票した行の真下の欄。投票した直後は開いてキーボードが出る。×で閉じると 1 行の入口に縮み、押せばまた開く。
/// 送ると欄は自分のコメントに置き換わる (VM が欄を外し、行の下のコメントを読み直す)。
struct PollInlineCompose: View {
    @Bindable var vm: PollCommentsViewModel
    let entityId: String

    /// スクロールして見せるための id (候補を足して入れたとき、行が画面の外にあることがある)。
    static let scrollId = "poll-inline-compose"

    var body: some View {
        Group {
            if vm.isInlineComposeOpen, vm.inlineComposeEntityId == entityId {
                let draft = vm.draftView
                ImasCommentField(
                    text: $vm.draft, prompt: commentTexts.composePlaceholder,
                    highlights: draft.highlights.map { Int($0.start)..<Int($0.end) },
                    counter: draft.counterLabel, isOver: draft.overLimit, message: draft.message,
                    actions: .init(canSend: draft.canSend, isSending: vm.isSending,
                                   onClose: { vm.closeInlineCompose() },
                                   onSend: { Task { await vm.sendInline() } })
                )
            } else {
                ImasCommentEntry(text: commentTexts.inlineEntry) { vm.openInlineCompose(entityId: entityId) }
            }
        }
        .imasInlineCommentRow(isLast: true)
        .id(Self.scrollId)
    }
}

// MARK: - 詳細の区画

/// お題の詳細の List に入れる区画。
struct PollCommentsSection: View {
    let vm: PollCommentsViewModel
    let signedIn: Bool
    let votedNames: [PollCommentEntityName]
    let entity: (String) -> PollCommentEntityInfo?
    /// 自分のコメントをランキングの自分の行の下に出しているか (順位を伏せるお題の開催中)。
    /// 出しているときは、ここにはほかの人のコメントだけを並べ、書く入口も出さない (書くのは行の下の欄)。
    var minesUnderRow = false
    let onSignIn: () -> Void
    let onSeeAll: () -> Void

    var body: some View {
        let view = vm.section(limit: PollCommentsViewModel.limits.previewCount, signedIn: signedIn,
                              votedNames: votedNames)
        Section {
            if vm.didLoad, !minesUnderRow {
                ImasCommentEntry(text: view.entry.text, isEnabled: view.entry.kind != .disabled,
                                 systemImage: view.entry.kind == .signIn ? "person.crop.circle" : "pencil") {
                    switch view.entry.kind {
                    case .signIn: onSignIn()
                    case .write, .edit: vm.startCompose()
                    case .disabled: break
                    }
                }
                .imasCommentSegment(isFirst: true, isLast: true)
            }
            if view.isEmpty, vm.didLoad {
                ImasNote(commentTexts.emptyMessage).pollCommentNoteRow()
            }
            PollCommentRows(rows: minesUnderRow ? view.rows.filter { !$0.isMine } : view.rows, vm: vm, entity: entity)
            if let seeAll = view.seeAll {
                ImasActionRow(title: seeAll, systemImage: "text.bubble", action: onSeeAll)
                    .imasCommentSegment(isFirst: true, isLast: true)
            }
        } header: {
            ImasSectionHeader(commentTexts.sectionTitle, count: view.countLabel, imprint: commentTexts.sectionImprint,
                              style: .small)
                .textCase(nil)
        }
    }
}

// MARK: - 一覧

struct PollCommentsListView: View {
    @State private var vm: PollCommentsViewModel
    let signedIn: Bool
    let votedNames: [PollCommentEntityName]
    let entity: (String) -> PollCommentEntityInfo?
    /// 投票先で絞った一覧なら、その名前 (題に出す)。
    let entityName: String?
    let onSignIn: () -> Void

    init(pollId: String, signedIn: Bool, votedNames: [PollCommentEntityName],
         entity: @escaping (String) -> PollCommentEntityInfo?, entityId: String? = nil, entityName: String? = nil,
         onSignIn: @escaping () -> Void,
         api: any PollCommenting = AppContainer.shared.pollCommenting) {
        _vm = State(initialValue: PollCommentsViewModel(pollId: pollId, api: api, entityId: entityId))
        self.entityName = entityName
        self.signedIn = signedIn
        self.votedNames = votedNames
        self.entity = entity
        self.onSignIn = onSignIn
    }

    private static var sortOptions: [PollCommentSortOption] { sortOptionsByLanguage.value }
    private static let sortOptionsByLanguage = PerLanguage { pollCommentSortOptions() }

    var body: some View {
        let view = vm.section(limit: nil, signedIn: signedIn, votedNames: votedNames)
        List {
            ImasListSummary(
                count: Int(vm.total), unit: String(localized: L10n.Polls.unitItems),
                sortOptions: Self.sortOptions.map(\.sort),
                sortSelection: Binding(get: { vm.sort }, set: { sort in Task { await vm.setSort(sort, signedIn: signedIn) } }),
                sortLabel: { sort in Self.sortOptions.first { $0.sort == sort }?.label ?? "" }
            )
            .pollCommentNoteRow()
            if view.isEmpty, vm.didLoad {
                ImasEmptyState(.empty, title: commentTexts.emptyTitle, message: commentTexts.emptyMessage)
                    .pollCommentNoteRow()
            }
            PollCommentRows(rows: view.rows, vm: vm, entity: entity)
            if vm.nextOffset != nil {
                ImasLoadingState()
                    .pollCommentNoteRow()
                    .task { await vm.loadMore() }
            }
        }
        .imasList()
        .navigationTitle(entityName.map { pollCommentEntityListTitle(name: $0, total: vm.total) }
            ?? "\(commentTexts.sectionTitle) \(view.countLabel)")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await vm.load(signedIn: signedIn) }
        .pollCommentActions(vm: vm, entity: entity, signedIn: signedIn)
        .trackScreen("poll_comments")
    }
}

// MARK: - シート

extension View {
    /// 書く・通報・非表示・消すのシートと確認。区画と一覧の両方に付ける。
    func pollCommentActions(vm: PollCommentsViewModel, entity: @escaping (String) -> PollCommentEntityInfo?,
                            signedIn: Bool) -> some View {
        modifier(PollCommentActions(vm: vm, entity: entity, signedIn: signedIn))
    }
}

private struct PollCommentActions: ViewModifier {
    @Bindable var vm: PollCommentsViewModel
    let entity: (String) -> PollCommentEntityInfo?
    let signedIn: Bool

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $vm.isComposing) {
                PollCommentComposeSheet(vm: vm, entity: entity)
            }
            .sheet(item: $vm.reportTarget) { comment in
                PollCommentReportSheet(vm: vm, comment: comment)
            }
            .confirmationDialog(commentTexts.swipeHide, isPresented: Binding(
                get: { vm.hideTarget != nil }, set: { if !$0 { vm.hideTarget = nil } }
            ), titleVisibility: .hidden, presenting: vm.hideTarget) { comment in
                Button(commentTexts.hideThis) { vm.hide(comment, wholeAuthor: false) }
                if comment.authorPublicId != nil {
                    Button(commentTexts.hideAuthor) { vm.hide(comment, wholeAuthor: true) }
                }
                Button(String(localized: L10n.Common.actionCancel), role: .cancel) {}
            }
            .imasConfirmDestructive(commentTexts.deleteConfirmTitle, isPresented: $vm.isConfirmingWithdraw,
                                    actionTitle: commentTexts.swipeDelete, message: commentTexts.deleteConfirmMessage) {
                Task { await vm.withdraw() }
            }
            .imasErrorAlert(String(localized: L10n.Polls.errorFailed), message: $vm.errorMessage)
            .task { if !vm.didLoad { await vm.load(signedIn: signedIn) } }
            .onChange(of: signedIn) { Task { await vm.load(signedIn: signedIn) } }
    }
}

/// 書くシート。
struct PollCommentComposeSheet: View {
    @Bindable var vm: PollCommentsViewModel
    let entity: (String) -> PollCommentEntityInfo?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let draft = vm.draftView
        NavigationStack {
            ImasFormPage {
                if vm.votedEntityIds.count > 1 {
                    ImasSectionHeader(commentTexts.composeChooseEntity, style: .small)
                    FlowLayout(spacing: DS.Space.gap) {
                        ForEach(vm.votedEntityIds, id: \.self) { id in
                            let info = entity(id)
                            ImasFilterChip(text: info?.name ?? id, isSelected: vm.draftEntityId == id,
                                           seed: info?.seed, brand: info?.brand) {
                                vm.draftEntityId = id
                            }
                        }
                    }
                }
                if let id = vm.draftEntityId {
                    HStack(spacing: DS.Space.gap) {
                        ImasBadge(text: entity(id)?.name ?? String(localized: L10n.Polls.commentVotedFor), kind: .neutral)
                        Text(commentTexts.composeAsVoter).imasText(.rowSubtitle)
                    }
                }
                ImasCommentField(
                    text: $vm.draft, prompt: commentTexts.composePlaceholder,
                    highlights: draft.highlights.map { Int($0.start)..<Int($0.end) },
                    counter: draft.counterLabel, isOver: draft.overLimit, message: draft.message
                )
                ImasNote(commentTexts.composeRule)
            }
            .navigationTitle(commentTexts.composeTitle)
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.submit(canSubmit: draft.canSend, isSubmitting: vm.isSending,
                                      onCancel: { dismiss() },
                                      onSubmit: { Task { if await vm.send() { dismiss() } } }))
            .imasErrorAlert(String(localized: L10n.Polls.commentSendFailed), message: $vm.errorMessage)
        }
        .presentationDetents([.medium, .large])
        .interactiveDismissDisabled(vm.isSending)
    }
}

/// 通報シート。
struct PollCommentReportSheet: View {
    let vm: PollCommentsViewModel
    let comment: PollComment
    @Environment(\.dismiss) private var dismiss
    @State private var reason = Self.reasons.first?.wire ?? "other"
    @State private var isSending = false

    private static var reasons: [PollCommentReportReason] { reasonsByLanguage.value }
    private static let reasonsByLanguage = PerLanguage { pollCommentReportReasons() }

    var body: some View {
        NavigationStack {
            ImasFormPage {
                ImasCardList {
                    ForEach(Self.reasons, id: \.wire) { item in
                        ImasSelectableRow(title: item.label, isSelected: reason == item.wire, isSingle: true) {
                            reason = item.wire
                        }
                    }
                }
                ImasButton(title: commentTexts.reportButton, role: .destructive, size: .large, isLoading: isSending) {
                    isSending = true
                    Task {
                        let ok = await vm.report(comment.id, reason: reason)
                        isSending = false
                        if ok { dismiss() }
                    }
                }
                ImasNote(commentTexts.reportRule)
            }
            .navigationTitle(commentTexts.reportTitle)
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.read(onClose: { dismiss() }))
            .imasErrorAlert(String(localized: L10n.Polls.commentReportFailed), message: Binding(get: { vm.errorMessage }, set: { vm.errorMessage = $0 }))
        }
        .presentationDetents([.medium, .large])
    }
}

private extension View {
    /// List の中の行でない塊 (件数・空・補足)。区切り線なし・紙面の地。
    func pollCommentNoteRow() -> some View {
        listRowInsets(EdgeInsets(top: DS.sp3, leading: DS.sp5, bottom: DS.sp3, trailing: DS.sp5))
            .listRowSeparator(.hidden)
            .listRowBackground(DS.paper)
    }
}
