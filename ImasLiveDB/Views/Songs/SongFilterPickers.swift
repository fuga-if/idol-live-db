import os
import SwiftUI

/// CD ピッカーで選んだもの。
enum CdPick {
    /// CD 1 枚 (cd_series の値と、行に出ていた名前)。
    case cd(value: String, title: String)
    /// シリーズ丸ごと。
    case series(name: String)
    /// CD のまとまり (配信のシングル・あるアイドルの CD)。
    case cds(values: [String], title: String)
    /// 選ばない。
    case none
}

/// ブランドの札 (すべて + 各ブランド。1 つ選ぶ)。CD・ライブのピッカーの頭に置く。
private struct PickerBrandChips: View {
    let brands: [Brand]
    @Binding var selected: String?

    var body: some View {
        ImasChipRow {
            ImasFilterChip(text: "すべて", isSelected: selected == nil) { selected = nil }
            ForEach(brands.filter { $0.id != "other" }) { brand in
                ImasFilterChip(text: brand.shortName, isSelected: selected == brand.id, brand: brand.id) {
                    selected = selected == brand.id ? nil : brand.id
                }
            }
        }
    }
}

/// 一覧の行 (名前と、その下に小さな字)。
private struct PickerRow: View {
    let title: String
    let subtitle: String
    var showsChevron = false

    var body: some View {
        HStack(spacing: DS.Space.rowGap) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).imasText(.rowTitle).lineLimit(2)
                if !subtitle.isEmpty {
                    Text(subtitle).imasText(.meta, color: DS.ink2)
                }
            }
            Spacer(minLength: DS.Space.gap)
            if showsChevron { ImasRowChevron() }
        }
        .padding(.vertical, DS.Space.rowVCompact)
        .frame(minHeight: DS.Size.touch)
        .contentShape(Rectangle())
    }
}

/// 「CDシリーズで絞る」。シリーズでまとめて新しい順、配信のシングルは最後。
/// 検索欄は略称 (スタマス・MA4・LTP)・番号・アイドル名・曲名でも当たる。中身はコア (`cdPicker`)。
struct CdSeriesPickerView: View {
    let brands: [Brand]
    let initialBrandId: String?
    /// シリーズ・配信のシングル・「◯◯が歌っているCD」を開く (種類, 値, 見出し)。
    let onOpen: (CdPickerRowKind, String, String) -> Void
    let onPick: (CdPick) -> Void

    @State private var query = CdSeriesPickerView.initialQuery()
    @State private var brandId: String?
    @State private var sections: [CdPickerSection] = []

    /// 撮影用 (DEBUG の `INITIAL_CD_QUERY`)。通常は空。
    private static func initialQuery() -> String {
        #if DEBUG
        return ProcessInfo.processInfo.environment["INITIAL_CD_QUERY"] ?? ""
        #else
        return ""
        #endif
    }
    @State private var expanded: Set<String> = []
    @State private var didSetBrand = false

    /// 1 つの区画に最初から出す行の数 (多いときは「すべて見る」)。
    private static let initialRows = 30

    var body: some View {
        List {
            Section {
                ImasSearchField(prompt: "CD名・シリーズ名", text: $query)
                    .listRowInsets(EdgeInsets(top: DS.sp2, leading: DS.sp4, bottom: DS.sp2, trailing: DS.sp4))
                    .listRowBackground(Color.clear)
                PickerBrandChips(brands: brands, selected: $brandId)
                    .listRowInsets(EdgeInsets(top: 0, leading: DS.sp4, bottom: DS.sp2, trailing: DS.sp4))
                    .listRowBackground(Color.clear)
            }
            .listRowSeparator(.hidden)
            ForEach(Array(sections.enumerated()), id: \.offset) { index, section in
                Section {
                    let key = "\(index)-\(section.title)"
                    let rows = expanded.contains(key) ? section.rows : Array(section.rows.prefix(Self.initialRows))
                    ForEach(rows, id: \.value) { row($0) }
                    if rows.count < section.rows.count {
                        Button("すべて見る") { expanded.insert(key) }
                            .frame(minHeight: DS.Size.touch)
                    }
                } header: {
                    if !section.title.isEmpty {
                        HStack {
                            Text(section.title)
                            Spacer()
                            if let count = section.count { Text("\(count)") }
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("CDシリーズで絞る")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("なし") { onPick(.none) }
            }
        }
        .task(id: "\(query)|\(brandId ?? "")") {
            if !didSetBrand {
                didSetBrand = true
                if brandId == nil, let initialBrandId { brandId = initialBrandId; return }
            }
            await reload()
        }
    }

    @ViewBuilder
    private func row(_ row: CdPickerRow) -> some View {
        switch row.kind {
        case .cd:
            Button { onPick(.cd(value: row.value, title: row.title)) } label: {
                PickerRow(title: row.title, subtitle: row.subtitle)
            }
            .buttonStyle(.plain)
        case .series, .singles, .sungBy:
            Button { onOpen(row.kind, row.value, row.title) } label: {
                PickerRow(title: row.title, subtitle: row.subtitle, showsChevron: true)
            }
            .buttonStyle(.plain)
        }
    }

    private func reload() async {
        do {
            try await Task.sleep(for: .milliseconds(120))
            sections = try await AppContainer.shared.songSearchReading
                .cdPicker(brandIds: brandId.map { [$0] } ?? [], query: query)
            expanded = []
        } catch is CancellationError {
        } catch {
            Logger.database.error("load_failed cd_picker: \(error.localizedDescription)")
        }
    }
}

/// シリーズ (配信のシングル・あるアイドルの CD) の中。「このシリーズ全部」と CD の行 (新しい順)。
struct CdSeriesGroupView: View {
    let brandIds: [String]
    let kind: CdPickerRowKind
    let value: String
    let title: String
    let onPick: (CdPick) -> Void

    @State private var group: CdPickerGroup?

    var body: some View {
        List {
            if let group {
                Section {
                    Button {
                        if let series = group.allSeriesGroup {
                            onPick(.series(name: series))
                        } else {
                            onPick(.cds(values: group.allCdSeries, title: group.title))
                        }
                    } label: {
                        PickerRow(title: group.allLabel, subtitle: "")
                    }
                    .buttonStyle(.plain)
                }
                Section(group.orderLabel) {
                    ForEach(group.rows, id: \.value) { row in
                        Button { onPick(.cd(value: row.value, title: row.title)) } label: {
                            PickerRow(title: row.title, subtitle: row.subtitle)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(group?.title ?? title)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            group = try? await AppContainer.shared.songSearchReading
                .cdPickerGroup(brandIds: brandIds, kind: kind, value: value)
        }
    }
}

/// 「ライブで絞る」。年ごとの見出しで新しい順。検索欄はライブ名・会場・年。中身はコア (`livePicker`)。
struct LivePickerView: View {
    let brands: [Brand]
    let initialBrandId: String?
    /// 選択中のライブ (event id)。
    let selected: String?
    /// 選んだライブ。nil = すべてのライブ (ライブで絞らない)。
    let onPick: (LivePickerRow?) -> Void

    @State private var query = ""
    @State private var brandId: String?
    @State private var sections: [LivePickerSection] = []
    @State private var didSetBrand = false

    var body: some View {
        List {
            Section {
                ImasSearchField(prompt: "ライブ名・会場・年", text: $query)
                    .listRowInsets(EdgeInsets(top: DS.sp2, leading: DS.sp4, bottom: DS.sp2, trailing: DS.sp4))
                    .listRowBackground(Color.clear)
                PickerBrandChips(brands: brands, selected: $brandId)
                    .listRowInsets(EdgeInsets(top: 0, leading: DS.sp4, bottom: DS.sp2, trailing: DS.sp4))
                    .listRowBackground(Color.clear)
            }
            .listRowSeparator(.hidden)
            Section {
                Button { onPick(nil) } label: {
                    HStack {
                        PickerRow(title: "すべてのライブ", subtitle: "")
                        if selected == nil { Image(systemName: "checkmark").foregroundStyle(.tint) }
                    }
                }
                .buttonStyle(.plain)
            }
            ForEach(sections, id: \.title) { section in
                Section {
                    ForEach(section.rows, id: \.eventId) { row in
                        Button { onPick(row) } label: {
                            HStack(alignment: .top, spacing: DS.Space.rowGap) {
                                Text(row.date)
                                    .font(.imasScaled(13, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(DS.ink)
                                    .frame(width: 44, alignment: .leading)
                                    .padding(.top, 2)
                                PickerRow(title: row.name, subtitle: row.venue)
                                if selected == row.eventId {
                                    Image(systemName: "checkmark").foregroundStyle(.tint).padding(.top, 2)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    HStack {
                        Text(section.title)
                        Spacer()
                        Text(section.countLabel)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("ライブで絞る")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: "\(query)|\(brandId ?? "")") {
            if !didSetBrand {
                didSetBrand = true
                if brandId == nil, let initialBrandId { brandId = initialBrandId; return }
            }
            do {
                try await Task.sleep(for: .milliseconds(120))
                sections = try await AppContainer.shared.songSearchReading
                    .livePicker(brandIds: brandId.map { [$0] } ?? [], query: query)
            } catch is CancellationError {
            } catch {
                Logger.database.error("load_failed live_picker: \(error.localizedDescription)")
            }
        }
    }
}
