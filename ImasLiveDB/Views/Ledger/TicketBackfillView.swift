import SwiftUI

/// 取り込み候補 1 つ (コアの候補 + 画面に出す公演名と日付)。
/// 現地と配信の両方で参加した公演は形態ごとに 2 行になるので、id は公演 × 形態。
struct TicketBackfillRow: Identifiable {
    let item: TicketBackfillItem
    let option: LedgerShowOption
    var id: String { "\(item.showId)|\(ticketKindRaw(kind: item.kind))" }
}

/// 過去の参加からチケット代を取り込む候補を集める。
///
/// 参加を付けた直後の確認 (`TicketExpensePrompt`) は、確認が入る前に付けた参加を
/// 拾わない。それを後からまとめて入れるための入口。候補にするかはコア
/// (`ticketExpenseBackfill`) で、直後の確認と同じ規則。
@MainActor
enum TicketBackfill {
    static func candidates(container: AppContainer = .shared) async throws -> [TicketBackfillRow] {
        let options = try await container.ledgerReading.attendedShowOptions()
        // 記録済みかは全件を 1 回読んで公演ごとに束ねる (公演ごとに引くと参加数ぶん往復する)。
        let recorded = Dictionary(grouping: try await container.ledgerReading.expenses(),
                                  by: { $0.showId ?? "" })
        var inputs: [TicketBackfillInput] = []
        for option in options {
            guard let attendance = UserMarkService.shared.attendanceText(entity: .show, id: option.id) else { continue }
            let tickets = (try? await container.showReading.tickets(showId: option.id)) ?? []
            if tickets.isEmpty { continue }
            inputs.append(TicketBackfillInput(
                showId: option.id,
                attendanceType: attendance,
                tickets: tickets,
                existingExpenses: (recorded[option.id] ?? []).map(\.recorded)
            ))
        }
        let byId = Dictionary(uniqueKeysWithValues: options.map { ($0.id, $0) })
        return ticketExpenseBackfill(inputs: inputs).compactMap { item in
            byId[item.showId].map { TicketBackfillRow(item: item, option: $0) }
        }
    }

    /// 選んだ券を支出にする。日付は公演の日 (分からなければ今日)。
    static func expense(for row: TicketBackfillRow, ticket: ShowTicket) -> Expense {
        Expense.make(
            date: row.option.date.isEmpty ? Expense.today : row.option.date,
            category: .ticket,
            amount: ticket.price,
            showId: row.item.showId,
            eventId: row.option.eventId,
            note: ticketExpenseNote(ticket: ticket),
            ticketKind: row.item.kind
        )
    }
}

/// 過去の参加からチケット代をまとめて取り込むシート。
///
/// **券種が 1 つの公演だけ最初から選んでおく**。S席と立見のように複数あるときは
/// 選ばれるまで記録しない (先頭を黙って入れると差額が帳簿に乗る)。
struct TicketBackfillView: View {
    @Environment(\.dismiss) private var dismiss

    let rows: [TicketBackfillRow]
    /// 選んだ分を書く。
    let onSave: ([Expense]) async -> Void

    /// 行 id (公演 × 形態) → 選んだ券。無い行は記録しない。
    @State private var selection: [String: ShowTicket] = [:]
    @State private var saving = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(rows) { row in
                        rowView(row)
                    }
                } footer: {
                    Text(String(localized: L10n.Ledger.backfillFooter))
                }
            }
            .imasForm()
            .navigationTitle(String(localized: L10n.Ledger.backfillTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: L10n.Common.actionCancel)) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: L10n.Ledger.recordCount(count: selection.count))) {
                        saving = true
                        let expenses = rows.compactMap { row in
                            selection[row.id].map { TicketBackfill.expense(for: row, ticket: $0) }
                        }
                        Task {
                            await onSave(expenses)
                            dismiss()
                        }
                    }
                    .disabled(selection.isEmpty || saving)
                }
            }
            .onAppear {
                if selection.isEmpty {
                    for row in rows {
                        if let ticket = row.item.preselected { selection[row.id] = ticket }
                    }
                }
            }
        }
    }

    private func rowView(_ row: TicketBackfillRow) -> some View {
        let chosen = selection[row.id]
        return HStack(spacing: DS.Space.gap) {
            Button {
                if chosen != nil {
                    selection[row.id] = nil
                } else if let only = row.item.preselected {
                    selection[row.id] = only
                }
            } label: {
                ImasSelectionMark(isSelected: chosen != nil)
            }
            .buttonStyle(.plain)
            // 券種が複数あって未選択のときは、丸を押しても選べない (下のメニューで選ぶ)。
            .disabled(chosen == nil && row.item.preselected == nil)
            .accessibilityLabel(chosen != nil ? String(localized: L10n.Ledger.backfillSkip) : String(localized: L10n.Ledger.backfillIncludeA11y))

            VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                Text(row.option.label)
                    .font(.imasFootnote.weight(.semibold)).foregroundStyle(DS.ink).lineLimit(2)
                Text("\(row.option.date)・\(ticketKindLabel(kind: row.item.kind))")
                    .font(.imasCaption).foregroundStyle(DS.ink3)
            }
            Spacer(minLength: DS.Space.gap)
            if row.item.tickets.count > 1 {
                Menu {
                    ForEach(row.item.tickets, id: \.id) { ticket in
                        Button("\(ticket.name)  \(formatYen(amount: ticket.price))") {
                            selection[row.id] = ticket
                        }
                    }
                    if chosen != nil {
                        Button(String(localized: L10n.Ledger.backfillSkip), role: .destructive) { selection[row.id] = nil }
                    }
                } label: {
                    Text(chosen.map(label) ?? String(localized: L10n.Ledger.backfillPickTicket))
                        .font(.imasCaption.weight(.semibold))
                        .foregroundStyle(chosen != nil ? DS.ink : DS.ink2)
                        .multilineTextAlignment(.trailing)
                }
            } else if let ticket = row.item.tickets.first {
                Text(label(ticket))
                    .font(.imasCaption.weight(.semibold))
                    .foregroundStyle(chosen != nil ? DS.ink : DS.ink3)
                    .multilineTextAlignment(.trailing)
            }
        }
        .padding(.vertical, DS.Space.gapTight)
    }

    private func label(_ ticket: ShowTicket) -> String {
        "\(ticketExpenseNote(ticket: ticket))\n\(formatYen(amount: ticket.price))"
    }
}
