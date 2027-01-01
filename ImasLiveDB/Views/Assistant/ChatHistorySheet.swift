import SwiftUI

/// これまでの会話の一覧。開く・消す。
///
/// 会話は端末の中にだけある (`ChatSessionStore`)。並びと残す本数はコアが決める。
struct ChatHistorySheet: View {
    /// いま開いている会話 (印を付ける)。
    let currentID: String
    let onOpen: (String) -> Void
    /// 消した会話の id (いま開いている会話を消したら、画面の側で新しい会話にする)。
    let onDelete: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var sessions: [ChatSessionSummary] = []
    @State private var confirmsDeleteAll = false

    var body: some View {
        NavigationStack {
            List {
                if sessions.isEmpty {
                    ImasListSection {
                        ImasEmptyState(systemImage: "clock.arrow.circlepath", title: String(localized: L10n.Assistant.historyEmptyTitle),
                                       message: String(localized: L10n.Assistant.historyEmptyMessage))
                    }
                } else {
                    ImasListSection(String(localized: L10n.Assistant.historySection), count: String(localized: L10n.Assistant.count(count: sessions.count)),
                                    footer: String(localized: L10n.Assistant.historyFooter)) {
                        ForEach(sessions, id: \.id) { summary in
                            Button {
                                AppAnalytics.tap("assistant.history_open")
                                onOpen(summary.id)
                                dismiss()
                            } label: {
                                ImasNavRow(title: summary.title, subtitle: subtitle(summary),
                                           systemImage: summary.id == currentID ? "text.bubble.fill" : "text.bubble",
                                           iconTone: .neutral)
                            }
                            .buttonStyle(.plain)
                        }
                        .onDelete { offsets in
                            for index in offsets {
                                let id = sessions[index].id
                                ChatSessionStore.delete(id)
                                onDelete(id)
                            }
                            sessions.remove(atOffsets: offsets)
                        }
                    }
                    ImasListSection {
                        ImasActionRow(title: String(localized: L10n.Assistant.historyDeleteAll), systemImage: "trash", kind: .destructive) {
                            confirmsDeleteAll = true
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .imasForm()
            .navigationTitle(String(localized: L10n.Assistant.historyTitle))
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.read(onClose: { dismiss() }))
            .confirmationDialog(String(localized: L10n.Assistant.historyDeleteConfirm), isPresented: $confirmsDeleteAll, titleVisibility: .visible) {
                Button(String(localized: L10n.Assistant.historyDeleteAll), role: .destructive) {
                    AppAnalytics.tap("assistant.history_delete_all")
                    ChatSessionStore.deleteAll()
                    sessions.map(\.id).forEach(onDelete)
                    sessions = []
                }
                Button(String(localized: L10n.Assistant.stop), role: .cancel) {}
            }
        }
        // 全ファイルを読むので、メインスレッドの外で。
        .task { sessions = await Task.detached(priority: .userInitiated) { ChatSessionStore.list() }.value }
        .trackScreen("assistant_history")
    }

    private func subtitle(_ summary: ChatSessionSummary) -> String {
        let date = Date(timeIntervalSince1970: TimeInterval(summary.updatedAt))
        return String(localized: L10n.Assistant.historySubtitle(date: date.displayFormatted(date: .abbreviated, time: .shortened), turns: Int(summary.turnCount)))
    }
}
