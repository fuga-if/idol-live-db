import SwiftUI

/// アイマス関連の収支 (家計簿)。
///
/// 「この趣味にいくら使ったか」を、月/年でまとめて出す。1 件は日付・費目・金額を持ち、
/// 公演に紐づけると「この遠征でいくら使ったか」が出る。紐づけない支出 (課金・通販) も
/// 同じ帳簿に並ぶ。
///
/// 集計・絞り込み・並び・金額の表記は**共有コア** (`domain/ledger.rs`) 一本。
/// ここは返ってきた配列を描くのと、入力を受けて DB に書くところだけ。
///
/// ⚠️ 行のスワイプ (削除) を効かせるため **List** で組む。`ScrollView + LazyVStack` に
/// `swipeActions` を付けても無言で消える。
struct LedgerView: View {

    @State private var expenses: [Expense] = []
    @State private var showLabels: [String: String] = [:]
    @State private var loaded = false

    @State private var summary = LedgerSummary(
        total: 0, count: 0, travelTotal: 0, linkedTotal: 0,
        showCount: 0, averagePerShow: 0, buckets: [], byCategory: []
    )
    @State private var periodIndex = 0
    @State private var yearFilter = ""
    @State private var linkage: LedgerLinkage = .all

    @State private var editing: ExpenseEditorTarget?
    /// 過去の参加でチケット代がまだ無い公演 (取り込みの候補)。
    @State private var backfillRows: [TicketBackfillRow] = []
    @State private var showingBackfill = false
    @State private var showingStoreImport = false
    /// 書き換えの版。**件数だけを鍵にすると、金額や紐づけを直しただけのときに
    /// 再集計が走らない** (件数が変わらないので `.task(id:)` が発火しない)。
    @State private var changeToken = 0

    private static var periodLabels: [String] { [String(localized: L10n.Ledger.periodMonth), String(localized: L10n.Ledger.periodYear), String(localized: L10n.Ledger.periodAll)] }
    private var period: LedgerPeriod {
        switch periodIndex {
        case 1: return .year
        case 2: return .all
        default: return .month
        }
    }

    private var filter: LedgerFilter {
        LedgerFilter(year: yearFilter, categories: [], linkage: linkage, eventId: "")
    }

    var body: some View {
        List {
            if loaded {
                summarySection.plainRow(background: DS.bg)
                if !backfillRows.isEmpty {
                    backfillBanner.plainRow(background: DS.bg)
                }
                controlSection.plainRow(background: DS.bg)
                if expenses.isEmpty {
                    ImasEmptyState(
                        systemImage: "yensign.circle",
                        title: String(localized: L10n.Ledger.emptyTitle),
                        message: String(localized: L10n.Ledger.emptyMessage)
                    )
                    .plainRow(background: DS.bg)
                } else {
                    bucketSections
                }
            } else {
                ImasInlineLoading().padding(.vertical, DS.Space.section).plainRow(background: DS.bg)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(DS.bg.ignoresSafeArea())
        .navigationTitle(String(localized: L10n.Ledger.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                // 入口は + 1 つ。何を足すかをメニューで選ぶ (アイコンを並べると意味が伝わらない)。
                Menu {
                    Button {
                        editing = ExpenseEditorTarget(expense: nil)
                    } label: {
                        Label(String(localized: L10n.Ledger.menuAdd), systemImage: "square.and.pencil")
                    }
                    Button {
                        showingStoreImport = true
                    } label: {
                        Label(String(localized: L10n.Ledger.menuStore), systemImage: "bag")
                    }
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel(String(localized: L10n.Ledger.editTitleNew))
            }
        }
        .sheet(item: $editing) { target in
            ExpenseEditorView(expense: target.expense) { saved in
                await save(saved)
            }
        }
        .sheet(isPresented: $showingBackfill) {
            TicketBackfillView(rows: backfillRows) { saved in
                await saveBackfill(saved)
            }
        }
        .sheet(isPresented: $showingStoreImport) {
            StoreOrderImportView(existingNotes: expenses.compactMap(\.note)) { saved in
                await saveAll(saved)
            }
        }
        .task { if !loaded { await load() } }
        .task(id: recomputeKey) { recompute() }
        .trackScreen("ledger")
    }

    /// 組み直しが要る条件。ここに出てこない変化では再集計しない。
    private var recomputeKey: String {
        "\(loaded)-\(expenses.count)-\(changeToken)-\(periodIndex)-\(yearFilter)-\(linkage)"
    }

    // MARK: - 要約

    private var summarySection: some View {
        VStack(alignment: .leading, spacing: DS.Space.gap) {
            ImasSectionHeader(title: String(localized: L10n.Ledger.summaryTitle), tight: true)
            ImasCard {
                VStack(alignment: .leading, spacing: DS.Space.gapLoose) {
                    HStack(alignment: .firstTextBaseline, spacing: DS.Space.gapTight) {
                        Text(formatYen(amount: summary.total))
                            .font(.imasDisplay(30, weight: .bold)).foregroundStyle(DS.ink)
                        Text(String(localized: L10n.Ledger.summaryCount(count: Int(summary.count))))
                            .font(.imasDisplay(15)).foregroundStyle(DS.ink2)
                    }
                    HStack(spacing: DS.Space.section) {
                        metric(String(localized: L10n.Ledger.summaryTravel), formatYen(amount: summary.travelTotal))
                        if summary.showCount > 0 {
                            metric(String(localized: L10n.Ledger.summaryPerShow), formatYen(amount: summary.averagePerShow))
                            metric(String(localized: L10n.Ledger.summaryShows), "\(summary.showCount)")
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if !summary.byCategory.isEmpty {
                ImasCard {
                    VStack(spacing: 0) {
                        ForEach(summary.byCategory, id: \.label) { row in
                            ImasStatBar(label: row.label,
                                        value: formatYen(amount: row.total),
                                        percent: Double(row.percent),
                                        valueWidth: 76)
                        }
                    }
                }
            }
        }
    }

    private func metric(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.gapTight) {
            Text(label).font(.imasCaption).foregroundStyle(DS.ink3)
            Text(value).font(.imasFootnote.weight(.bold)).foregroundStyle(DS.ink)
        }
    }

    // MARK: - 過去の参加の取り込み

    private var backfillBanner: some View {
        ImasTicketRow(
            title: String(localized: L10n.Ledger.backfillBanner),
            subtitle: String(localized: L10n.Ledger.backfillBannerDetail(count: backfillRows.count))
        ) {
            showingBackfill = true
        }
        .padding(.horizontal, DS.Space.screen)
    }

    // MARK: - 絞り込み

    private var controlSection: some View {
        VStack(alignment: .leading, spacing: DS.Space.gap) {
            ImasSegmented(labels: Self.periodLabels, selection: $periodIndex)
                .padding(.horizontal, DS.Space.screen)
            ImasChipRow {
                ImasFilterChip(text: String(localized: L10n.Ledger.periodAll), isSelected: yearFilter.isEmpty) { yearFilter = "" }
                ForEach(years, id: \.self) { year in
                    ImasFilterChip(text: String(localized: L10n.Ledger.filterYear(year: year)), isSelected: yearFilter == year) {
                        yearFilter = yearFilter == year ? "" : year
                    }
                }
            }
            ImasChipRow {
                ImasFilterChip(text: String(localized: L10n.Ledger.filterAll), isSelected: linkage == .all) { linkage = .all }
                ImasFilterChip(text: String(localized: L10n.Ledger.filterLinked), isSelected: linkage == .linkedOnly) {
                    linkage = linkage == .linkedOnly ? .all : .linkedOnly
                }
                ImasFilterChip(text: String(localized: L10n.Ledger.filterUnlinked), isSelected: linkage == .unlinkedOnly) {
                    linkage = linkage == .unlinkedOnly ? .all : .unlinkedOnly
                }
            }
        }
    }

    /// 記録のある年だけ、新しい順。**無い年のチップは出さない**。
    private var years: [String] {
        Array(Set(expenses.map { String($0.date.prefix(4)) }))
            .filter { $0.count == 4 }
            .sorted(by: >)
    }

    // MARK: - 明細

    @ViewBuilder
    private var bucketSections: some View {
        let byId = expensesById
        ForEach(summary.buckets, id: \.key) { bucket in
            Section {
                ForEach(entries(in: bucket, byId: byId), id: \.id) { expense in
                    row(expense)
                        .listRowInsets(EdgeInsets(top: 0, leading: DS.Space.screen, bottom: 0, trailing: DS.Space.screen))
                        .listRowBackground(DS.surface)
                        .listRowSeparatorTint(DS.sep)
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) { Task { await delete(expense) } } label: {
                                Label(String(localized: L10n.Ledger.delete), systemImage: "trash")
                            }
                        }
                }
            } header: {
                HStack(alignment: .firstTextBaseline) {
                    Text(bucket.label).font(.imasSubhead.weight(.bold)).foregroundStyle(DS.ink)
                    Spacer(minLength: DS.Space.gap)
                    Text(formatYen(amount: bucket.total))
                        .font(.imasCaption.weight(.bold)).foregroundStyle(DS.ink2)
                }
                .padding(.vertical, DS.Space.gapTight)
                .listRowInsets(EdgeInsets(top: 0, leading: DS.Space.screen, bottom: 0, trailing: DS.Space.screen))
                .listRowBackground(DS.bg)
            }
        }
    }

    /// その箱に入る明細。絞り込みも「どの箱に入るか」もコアが `bucket.entryIds` として
    /// 既に決めている (`buildLedgerSummary`)。ここは id を引くだけで、条件を書き直さない
    /// (書き直すと iOS と Android で必ず食い違う)。
    private func entries(in bucket: LedgerBucket, byId: [String: Expense]) -> [Expense] {
        bucket.entryIds.compactMap { byId[$0] }
    }

    /// id → 支出。バケットごとに `entries(in:)` で引き直すための索引。
    private var expensesById: [String: Expense] {
        Dictionary(uniqueKeysWithValues: expenses.map { ($0.id, $0) })
    }

    private func row(_ expense: Expense) -> some View {
        // 費目・日付は常に出す (題にする)。公演名かメモは、あるときだけ下にもう1行足す
        // (無ければ何も足さない。費目を題の代わりに使うような分岐は作らない)。
        let detail = expense.showId.flatMap { showLabels[$0] } ?? expense.note
        return Button {
            editing = ExpenseEditorTarget(expense: expense)
        } label: {
            ImasRecordRow(
                title: expenseCategoryLabel(category: expense.categoryValue),
                subtitle: shortDate(expense.date),
                trailing: .custom(AnyView(
                    Text(formatYen(amount: expense.amount))
                        .font(.imasBody.weight(.semibold))
                        .foregroundStyle(DS.ink)
                        .monospacedDigit()
                ))
            ) {
                if let detail, !detail.isEmpty {
                    Text(detail).imasText(.note)
                }
            }
        }
        .buttonStyle(.imasRow)
    }

    private func shortDate(_ date: String) -> String {
        guard date.count == 10 else { return date }
        let month = date.dropFirst(5).prefix(2)
        let day = date.suffix(2)
        return "\(Int(month) ?? 0)/\(Int(day) ?? 0)"
    }

    // MARK: - 読み書き

    private func load() async {
        let ledger = AppContainer.shared.ledgerReading
        expenses = (try? await ledger.expenses()) ?? []
        showLabels = (try? await ledger.attendedShowLabels()) ?? [:]
        backfillRows = (try? await TicketBackfill.candidates()) ?? []
        loaded = true
    }

    /// 取り込んだ分を 1 件ずつ書く。書けたものだけ一覧に足し、候補を読み直す
    /// (途中で失敗しても、書けた公演が候補に残って二重に入らないように)。
    private func saveBackfill(_ saved: [Expense]) async {
        await saveAll(saved)
        backfillRows = (try? await TicketBackfill.candidates()) ?? []
    }

    /// まとめて書く。失敗したらそこで止める (書けた分だけが一覧に載る)。
    private func saveAll(_ saved: [Expense]) async {
        for expense in saved {
            guard await save(expense) else { break }
        }
    }

    private func recompute() {
        summary = buildLedgerSummary(entries: projected(), period: period, filter: filter)
    }

    /// コアに渡す射影。公演名は表示用なので OS 側で解決して渡す。
    private func projected() -> [ExpenseEntry] {
        expenses.map { expense in
            ExpenseEntry(
                id: expense.id,
                date: expense.date,
                category: expense.categoryValue,
                amount: expense.amount,
                showId: expense.showId,
                eventId: expense.eventId,
                showLabel: expense.showId.flatMap { showLabels[$0] },
                note: expense.note
            )
        }
    }

    /// 保存に成功してから一覧を直す (失敗しても一覧だけ直すと、保存済みに見えて
    /// 次に開くと消えている)。書けたら true。
    private func save(_ expense: Expense) async -> Bool {
        do {
            try await AppContainer.shared.ledgerWriting.save(expense)
        } catch {
            LocalWriteFailure.report(error, action: String(localized: L10n.Ledger.writeSave))
            return false
        }
        if let index = expenses.firstIndex(where: { $0.id == expense.id }) {
            expenses[index] = expense
        } else {
            expenses.append(expense)
        }
        expenses.sort { ($0.date, $0.id) > ($1.date, $1.id) }
        changeToken += 1
        return true
    }

    private func delete(_ expense: Expense) async {
        do {
            try await AppContainer.shared.ledgerWriting.delete(id: expense.id)
        } catch {
            LocalWriteFailure.report(error, action: String(localized: L10n.Ledger.writeDelete))
            return
        }
        expenses.removeAll { $0.id == expense.id }
        changeToken += 1
    }
}

/// シートの対象。nil の `expense` は新規作成。
struct ExpenseEditorTarget: Identifiable {
    let expense: Expense?
    var id: String { expense?.id ?? "new" }
}
