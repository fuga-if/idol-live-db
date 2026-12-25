import SwiftUI

/// タグ詳細から逆向きに「このタグを曲・アイドル・ユニットに付ける」ときの送信と取り消し (Presentation)。
///
/// 付ける通信は選んだ対象ごとに 1 回ずつ。結果の数え方と知らせの 1 行・ランキングの票の足し引きは
/// コア (`tagAttachSummary` / `tagVotesAfter`) が決める。ここは送って数えるだけ。
@MainActor
@Observable
final class TagAttachModel {
    /// 付け終わったあとの帯。`undoIds` が空なら「元に戻す」の代わりに閉じるだけ。
    struct Outcome: Equatable {
        let message: String
        let undoIds: [String]
    }

    let kind: TagTargetKind
    private(set) var isWorking = false
    private(set) var outcome: Outcome?
    /// 1 つも付けられなかった (外せなかった) ときの警告。
    var errorMessage: String?
    private(set) var errorTitle = String(localized: L10n.Tags.attachFailed)

    private let attachOne: (String) async throws -> Bool
    private let detachOne: (String) async throws -> Void

    /// - Parameters:
    ///   - attach: 1 件付ける。この端末の票が新しく増えたら true (前から付けていたら false)。
    ///   - detach: 1 件外す (自分の票だけ)。
    init(kind: TagTargetKind,
         attach: @escaping (String) async throws -> Bool,
         detach: @escaping (String) async throws -> Void) {
        self.kind = kind
        self.attachOne = attach
        self.detachOne = detach
    }

    /// 曲タグ・アイドルタグ・ユニットタグの 3 つの口。
    static func song(tagId: String, writing: any CommunityTagWriting = AppContainer.shared.communityTagWriting) -> TagAttachModel {
        TagAttachModel(
            kind: .song,
            attach: { try await writing.applySongTags(songId: $0, tagIds: [tagId]).contains(tagId) },
            detach: { try await writing.removeSongTag(songId: $0, tagId: tagId) }
        )
    }

    static func idol(tagId: String, writing: any CommunityTagWriting = AppContainer.shared.communityTagWriting) -> TagAttachModel {
        TagAttachModel(
            kind: .idol,
            attach: { try await writing.applyIdolTags(idolId: $0, tagIds: [tagId]).contains(tagId) },
            detach: { try await writing.removeIdolTag(idolId: $0, tagId: tagId) }
        )
    }

    static func unit(tagId: String, writing: any CommunityTagWriting = AppContainer.shared.communityTagWriting) -> TagAttachModel {
        TagAttachModel(
            kind: .unit,
            attach: { try await writing.applyUnitTags(unitId: $0, tagIds: [tagId]).contains(tagId) },
            detach: { try await writing.removeUnitTag(unitId: $0, tagId: tagId) }
        )
    }

    /// 選んだ対象に付ける。新しく票が増えた ID を返す (ランキングに足す分)。
    func attach(_ ids: [String]) async -> [String] {
        guard !ids.isEmpty, !isWorking else { return [] }
        isWorking = true
        defer { isWorking = false }
        var attached: [String] = []
        var already = 0
        var failed = 0
        for id in ids {
            do {
                if try await attachOne(id) { attached.append(id) } else { already += 1 }
            } catch {
                failed += 1
            }
        }
        let summary = tagAttachSummary(kind: kind, attached: UInt32(attached.count),
                                       already: UInt32(already), failed: UInt32(failed))
        if summary.isError {
            errorTitle = String(localized: L10n.Tags.attachFailed)
            errorMessage = summary.message
        } else {
            withAnimation(.imasStandard) {
                outcome = Outcome(message: summary.message, undoIds: summary.undoable ? attached : [])
            }
        }
        return attached
    }

    /// 直前に付けたものを外す。外せた ID を返す (ランキングから引く分)。
    func undo() async -> [String] {
        guard let current = outcome, !current.undoIds.isEmpty, !isWorking else {
            dismissOutcome()
            return []
        }
        isWorking = true
        defer { isWorking = false }
        var detached: [String] = []
        for id in current.undoIds {
            if (try? await detachOne(id)) != nil { detached.append(id) }
        }
        let failed = current.undoIds.count - detached.count
        let summary = tagDetachSummary(kind: kind, detached: UInt32(detached.count), failed: UInt32(failed))
        if summary.isError {
            dismissOutcome()
            errorTitle = String(localized: L10n.Tags.attachDetachFailed)
            errorMessage = summary.message
        } else {
            withAnimation(.imasStandard) { outcome = Outcome(message: summary.message, undoIds: []) }
        }
        return detached
    }

    func dismissOutcome() {
        withAnimation(.imasStandard) { outcome = nil }
    }
}

extension TagVote {
    /// タグ詳細の応答の 1 行から。
    init(id: String, count: Int) {
        self.init(targetId: id, voteCount: UInt32(max(0, count)))
    }
}

// MARK: - 画面への取り付け

extension View {
    /// 付けている間の覆い・付けたあとの帯 (「元に戻す」)・失敗の警告をまとめて付ける。
    /// `onUndone` には外せた ID が来る (ランキングから票を引く)。
    func tagAttachFeedback(_ model: TagAttachModel, onUndone: @escaping ([String]) -> Void) -> some View {
        modifier(TagAttachFeedback(model: model, onUndone: onUndone))
    }
}

private struct TagAttachFeedback: ViewModifier {
    @Bindable var model: TagAttachModel
    let onUndone: ([String]) -> Void

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if let outcome = model.outcome {
                    ImasUndoBar(label: outcome.message,
                                actionTitle: outcome.undoIds.isEmpty ? String(localized: L10n.Common.actionClose) : String(localized: L10n.Tags.attachUndo)) {
                        if outcome.undoIds.isEmpty {
                            model.dismissOutcome()
                        } else {
                            AppAnalytics.tap("tag_attach.undo")
                            Task { onUndone(await model.undo()) }
                        }
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    // 取り消しの帯は少し置いてから消す (MasteryGroupDetailView と同じ 6 秒)。
                    .task(id: outcome) {
                        try? await Task.sleep(for: .seconds(6))
                        if model.outcome == outcome { model.dismissOutcome() }
                    }
                }
            }
            .imasSavingOverlay(model.isWorking, label: String(localized: L10n.Common.statusSending), blocksInteraction: true)
            .imasErrorAlert(model.errorTitle, message: $model.errorMessage)
    }
}
