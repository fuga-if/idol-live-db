import SwiftUI

/// 参加した公演の座席を記録する 1 行入力シート。
/// 会場ごとに表記がバラバラ (アリーナ / スタンド / 整理番号 等) なので自由テキスト。
struct SeatEditorSheet: View {
    let entity: UserMarkEntity
    let entityId: String
    @Binding var draft: String

    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool
    private let markService = UserMarkService.shared

    var body: some View {
        NavigationStack {
            Form {
                ImasListSection(footer: String(localized: L10n.Components.seatFooter)) {
                    ImasTextAreaRow(text: $draft, prompt: String(localized: L10n.Components.seatExample), minHeight: 60,
                                   minLines: 1, maxLines: 3)
                        .focused($focused)
                }
            }
            .imasForm()
            .navigationTitle(String(localized: L10n.Components.seatTitle))
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.edit(
                onCancel: {
                    draft = markService.seat(entity: entity, id: entityId) ?? ""
                    dismiss()
                },
                onSave: {
                    AppAnalytics.tap("seat_editor.save")
                    do {
                        try markService.setSeat(entity: entity, id: entityId, text: draft)
                        dismiss()
                    } catch {
                        // 書けなかったら閉じない (入れた座席を捨てずに、もう一度押せるように)。
                        LocalWriteFailure.report(error, action: String(localized: L10n.Components.writeSeat))
                    }
                }
            ))
        }
        .presentationDetents([.height(220), .medium])
        .onAppear {
            draft = markService.seat(entity: entity, id: entityId) ?? ""
            focused = true
        }
        .trackScreen("seat_editor")
    }
}
