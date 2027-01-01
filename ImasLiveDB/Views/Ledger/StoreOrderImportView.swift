import SwiftUI

/// 通販の購入明細 (アソビストアの「購入完了のご連絡」メール) を貼り付けて、
/// グッズ代・チケット代をまとめて帳簿に入れるシート。
///
/// 明細の読み方・費目の推し方・送料や値引きの寄せ方・記録済みの判定・紐づけ先の推し方は
/// **共有コア** (`domain/store_order.rs`) 一本。ここは貼り付けを受けて、
/// 返ってきた注文を見せて、選んだ分を書くだけ。
struct StoreOrderImportView: View {
    @Environment(\.dismiss) private var dismiss

    /// 帳簿にある支出のメモ (同じ注文を 2 度入れないための判定に渡す)。
    let existingNotes: [String]
    /// 書く。
    let onSave: ([Expense]) async -> Void

    @State private var text = ""
    @State private var drafts: [DraftOrder] = []
    @State private var showOptions: [LedgerShowOption] = []
    @State private var picking: DraftOrder.ID?
    @State private var saving = false

    private var categories: [ExpenseCategoryInfo] { expenseCategories() }

    /// 記録する支出 (含める注文 × 費目ごと)。
    private var planned: [StoreExpenseDraft] {
        drafts.filter(\.include).flatMap { draft in
            storeOrderExpenses(order: draft.order, showId: draft.showId, eventId: draft.eventId)
        }
    }

    var body: some View {
        NavigationStack {
            ImasFormPage {
                if drafts.isEmpty {
                    guideCard
                    pasteCard
                } else {
                    ForEach($drafts) { $draft in
                        orderCard($draft)
                    }
                    Button(String(localized: L10n.Ledger.storeReset)) { reset() }
                        .buttonStyle(.imas(.plain, size: .medium))
                }
            }
            .navigationTitle(String(localized: L10n.Ledger.storeTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: L10n.Common.actionCancel)) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    // 件数を文言に出す (「記録」だけの DS 既定より、今いくつ記録されるかが分かる方が要る)。
                    Button(planned.isEmpty ? String(localized: L10n.Ledger.record) : String(localized: L10n.Ledger.recordCount(count: planned.count))) {
                        Task { await save() }
                    }
                    .disabled(planned.isEmpty || saving)
                }
            }
            .safeAreaInset(edge: .bottom) {
                if !planned.isEmpty { totalBar }
            }
            .sheet(item: Binding(
                get: { picking.map(PickingTarget.init) },
                set: { picking = $0?.id }
            )) { target in
                LedgerShowPicker(options: showOptions) { option in
                    if let index = drafts.firstIndex(where: { $0.id == target.id }) {
                        drafts[index].showId = option?.id
                        drafts[index].eventId = option?.eventId
                    }
                    picking = nil
                }
            }
            .task { await loadOptions() }
            .onChange(of: text) { parse() }
        }
    }

    // MARK: - 案内

    /// 手順の案内。購入履歴一覧の表をコピーするのが一番手早い (1 画面で全注文が出る)。
    private var guideCard: some View {
        VStack(alignment: .leading, spacing: DS.Space.header) {
            ImasFormCard {
                VStack(alignment: .leading, spacing: DS.Space.gapLoose) {
                    Text(String(localized: L10n.Ledger.storeGuide)).imasText(.sectionLabel)
                    ImasStepList(steps: [
                        .init(title: String(localized: L10n.Ledger.storeStepOpen)) {
                            if let url = URL(string: asobiOrderHistoryUrl()) {
                                Link(destination: url) {
                                    Label(String(localized: L10n.Ledger.storeOpenHistory), systemImage: "arrow.up.right.square")
                                        .font(.imasFootnote.weight(.semibold))
                                }
                                .buttonStyle(.bordered)
                                .buttonBorderShape(.capsule)
                            }
                        },
                        .init(title: String(localized: L10n.Ledger.storeStepCopy)),
                        .init(title: String(localized: L10n.Ledger.storeStepPaste)),
                    ])
                }
                .padding(.horizontal, DS.Space.rowH)
                .padding(.vertical, DS.Space.rowV)
            }
            ImasNote(String(localized: L10n.Ledger.storeMailNote))
        }
    }

    // MARK: - 貼り付け

    private var pasteCard: some View {
        VStack(alignment: .leading, spacing: DS.Space.header) {
            ImasFormCard {
                VStack(alignment: .leading, spacing: DS.Space.gap) {
                    PasteButton(payloadType: String.self) { strings in
                        let pasted = strings.joined(separator: "\n")
                        Task { @MainActor in text = pasted }
                    }
                    .labelStyle(.titleAndIcon)
                    .buttonBorderShape(.capsule)
                    // 下の貼り付け欄は欄の部品が自分で余白を持つので、ボタンだけ寄せる。
                    .padding(.horizontal, DS.Space.rowH)
                    .padding(.top, DS.Space.rowV)

                    ImasFormTextArea(label: String(localized: L10n.Ledger.storePaste), imprint: "PASTE", text: $text, prompt: String(localized: L10n.Ledger.storePastePrompt))
                }
            }
            if !text.isEmpty {
                Text(String(localized: L10n.Ledger.storeParseFailed))
                    .imasText(.note, color: DS.danger)
            } else {
                ImasNote(String(localized: L10n.Ledger.storeAmountNote))
            }
        }
    }

    // MARK: - 注文

    private func orderCard(_ draft: Binding<DraftOrder>) -> some View {
        let order = draft.wrappedValue.order
        return VStack(alignment: .leading, spacing: DS.Space.header) {
            Text("\(longDate(order.date))　\(order.store)").imasText(.sectionLabel)
            ImasFormCard {
                VStack(alignment: .leading, spacing: DS.Space.rowGap) {
                    Toggle(isOn: draft.include) {
                        VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                            Text(formatYen(amount: order.paidTotal))
                                .font(.imasBody.weight(.bold)).foregroundStyle(DS.ink).monospacedDigit()
                            if order.alreadyRecorded {
                                Text(String(localized: L10n.Ledger.storeAlreadyRecorded)).imasText(.note, color: DS.danger)
                            }
                            if order.hasUnreadItems {
                                Text(String(localized: L10n.Ledger.storeUnreadItems)).imasText(.note, color: DS.danger)
                            }
                        }
                    }

                    if draft.wrappedValue.include {
                        ForEach(draft.order.items.indices, id: \.self) { index in
                            itemRow(draft.order.items[index])
                        }
                        if order.adjustment != 0 {
                            adjustmentRow(order)
                        }
                        showRow(draft.wrappedValue)
                    }
                }
                .padding(.horizontal, DS.Space.rowH)
                .padding(.vertical, DS.Space.rowV)
            }
            if !order.orderNumber.isEmpty {
                ImasNote(String(localized: L10n.Ledger.storeOrderNumber(number: order.orderNumber)))
            }
        }
    }

    private func itemRow(_ item: Binding<StoreOrderItem>) -> some View {
        let value = item.wrappedValue
        return HStack(alignment: .top, spacing: DS.Space.gap) {
            Button {
                item.included.wrappedValue.toggle()
            } label: {
                ImasSelectionMark(isSelected: value.included)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(value.included ? String(localized: L10n.Ledger.storeExcludeA11y) : String(localized: L10n.Ledger.storeIncludeA11y))

            VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                Text(value.name)
                    .font(.imasFootnote)
                    .foregroundStyle(value.included ? DS.ink : DS.ink3)
                    .lineLimit(3)
                HStack(spacing: DS.Space.gap) {
                    Menu {
                        ForEach(categories, id: \.key) { info in
                            Button(info.label) { item.category.wrappedValue = info.category }
                        }
                    } label: {
                        HStack(spacing: DS.Space.gapTight) {
                            Text(expenseCategoryLabel(category: value.category)).imasText(.value, color: DS.ink2)
                            Image(systemName: "chevron.up.chevron.down")
                                .imageScale(.small)
                                .foregroundStyle(DS.ink3)
                        }
                    }
                    .disabled(!value.included)
                    .accessibilityLabel(String(localized: L10n.Ledger.storeCategoryA11y(category: expenseCategoryLabel(category: value.category))))
                    Spacer(minLength: DS.Space.gapTight)
                    Text(value.quantity > 1
                         ? String(localized: L10n.Ledger.storeQuantityAmount(quantity: Int(value.quantity), amount: formatYen(amount: value.subtotal)))
                         : formatYen(amount: value.subtotal))
                        .font(.imasFootnote.weight(.semibold))
                        .foregroundStyle(value.included ? DS.ink : DS.ink3)
                        .monospacedDigit()
                        .strikethrough(!value.included || value.recordedQuantity < value.quantity)
                }
                if value.included && value.quantity > 1 {
                    quantityRow(item)
                }
            }
        }
    }

    /// 同じ品を複数点買ったとき、自分の分の点数だけを記録する (友人の分と合わせて買った場合)。
    /// 額は単価 × 点数 (計算はコア)。
    private func quantityRow(_ item: Binding<StoreOrderItem>) -> some View {
        let value = item.wrappedValue
        let count = Binding<Int>(
            get: { Int(item.wrappedValue.recordedQuantity) },
            set: { item.recordedQuantity.wrappedValue = UInt32($0) }
        )
        return HStack(spacing: DS.Space.gap) {
            Text(String(localized: L10n.Ledger.storeRecordQuantity)).imasText(.value, color: DS.ink2)
            Spacer(minLength: DS.Space.gapTight)
            if value.recordedQuantity < value.quantity {
                Text(formatYen(amount: storeOrderItemAmount(item: value)))
                    .font(.imasFootnote.weight(.semibold))
                    .foregroundStyle(DS.ink)
                    .monospacedDigit()
            }
            ImasMetric(value: "\(value.recordedQuantity)", unit: String(localized: L10n.Ledger.storeQuantityUnit), size: .medium, emphasized: true)
            ImasStepper(label: String(localized: L10n.Ledger.storeRecordQuantity), value: count, range: 1...Int(value.quantity))
        }
    }

    private func adjustmentRow(_ order: StoreOrder) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                Text(order.hasUnreadItems ? String(localized: L10n.Ledger.storeAdjustmentUnread)
                     : order.adjustment > 0 ? String(localized: L10n.Ledger.storeAdjustmentFee) : String(localized: L10n.Ledger.storeAdjustmentDiscount))
                    .font(.imasFootnote).foregroundStyle(DS.ink)
                Text(String(localized: L10n.Ledger.storeAdjustmentNote))
                    .font(.imasCaption).foregroundStyle(DS.ink3)
            }
            Spacer()
            Text((order.adjustment > 0 ? "+" : "") + formatYen(amount: order.adjustment))
                .font(.imasFootnote.weight(.semibold)).foregroundStyle(DS.ink2).monospacedDigit()
        }
    }

    private func showRow(_ draft: DraftOrder) -> some View {
        Button {
            picking = draft.id
        } label: {
            HStack {
                Image(systemName: "music.mic").foregroundStyle(DS.ink3)
                Text(draft.showId.flatMap { id in showOptions.first { $0.id == id }?.label } ?? String(localized: L10n.Ledger.showNone))
                    .font(.imasFootnote)
                    .foregroundStyle(draft.showId == nil ? DS.ink2 : DS.ink)
                    .lineLimit(2)
                Spacer()
                ImasRowChevron()
            }
        }
    }

    private var totalBar: some View {
        HStack {
            Text(String(localized: L10n.Ledger.storeTotal)).font(.imasFootnote).foregroundStyle(DS.ink2)
            Spacer()
            Text(formatYen(amount: planned.reduce(0) { $0 + $1.amount }))
                .font(.imasBody.weight(.bold)).foregroundStyle(DS.ink).monospacedDigit()
        }
        .padding(.horizontal, DS.Space.screen).padding(.vertical, DS.Space.gap)
        .background(.bar)
    }

    // MARK: - 読み書き

    private func loadOptions() async {
        showOptions = (try? await AppContainer.shared.ledgerReading.attendedShowOptions()) ?? []
        // 読み込みより先に貼って直し始めていたら作り直さない (直した費目や除外が消える)。
        if drafts.isEmpty { parse() }
    }

    private func parse() {
        let candidates = showOptions.map {
            StoreShowCandidate(showId: $0.id, eventId: $0.eventId, eventName: $0.eventName, date: $0.date)
        }
        let orders = parseStoreOrders(text: text, today: Expense.today,
                                      candidates: candidates, existingNotes: existingNotes)
        drafts = orders.enumerated().map { index, order in
            DraftOrder(id: index, order: order,
                       // 記録済みの注文・チケットだけの注文は最初から外しておく (判断はコア)。
                       include: order.includeByDefault,
                       showId: order.suggestedShowId, eventId: order.suggestedEventId)
        }
    }

    private func reset() {
        text = ""
        drafts = []
    }

    private func save() async {
        guard !saving else { return }
        saving = true
        let expenses = planned.map { draft in
            Expense.make(date: draft.date, category: draft.category, amount: draft.amount,
                         showId: draft.showId, eventId: draft.eventId, note: draft.note)
        }
        await onSave(expenses)
        saving = false
        dismiss()
    }

    private func longDate(_ date: String) -> String {
        let parts = date.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return date }
        return String(localized: L10n.Ledger.storeDate(year: String(parts[0]), month: monthLabel(month: Int32(parts[1])), day: parts[2]))
    }
}

/// 画面で直せる注文 1 件 (含めるか・紐づけ先・品目ごとの費目と含めるか)。
private struct DraftOrder: Identifiable {
    let id: Int
    var order: StoreOrder
    var include: Bool
    var showId: String?
    var eventId: String?
}

private struct PickingTarget: Identifiable {
    let id: Int
}
