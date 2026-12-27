import SwiftUI

/// 会場を 1 つ選ぶピッカー。
///
/// 会場は **ID で選ぶ**。名前で持つと改名 (武蔵野の森総合スポーツプラザ →
/// 京王アリーナTOKYO) や表記揺れで絞り込みが外れてしまうため。
/// 検索は現行名に加えて **旧名・別名** も対象にするので、「武蔵野の森」でも
/// 「京王アリーナ」でも同じ会場に辿り着ける。
struct VenuePickerView: View {
    let directory: VenueDirectory
    /// 選択中の venue_id。nil = 未選択。
    @Binding var selected: String?

    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""

    /// 都道府県ごとにまとめる。会場は 245 件あるので、地域で塊にしないと探せない。
    /// 塊の並び (公演数の多い地域が上・都道府県の無い会場は末尾の「その他」) はコアの
    /// `group_venues_by_area` が決める。
    private var grouped: [(area: String, venues: [Venue])] {
        let filtered = filteredVenues
        return groupVenuesByArea(venues: filtered.map {
            VenueAreaEntry(prefecture: $0.prefecture, sortOrder: Int64($0.sortOrder))
        }).map { group in
            (area: group.label, venues: group.indices.map { filtered[Int($0)] })
        }
    }

    /// 絞り込み用の索引。会場一覧は開いている間変わらないので 1 回だけ組む。
    ///
    /// 綴りは現行名・**読み**・都道府県・別名 (旧名/通称)。
    /// 以前は `localizedCaseInsensitiveContains` を並べていて、`venues.name_kana` を
    /// 持っているのに読みで引けなかった (「ぶどうかん」で日本武道館が出ない)。
    /// 照合規則はコア (`domain/text_search_index.rs`) に一任する。
    @State private var catalog: TextSearchCatalog?

    private func makeCatalog() -> TextSearchCatalog {
        TextSearchCatalog(fieldsPerItem: directory.venues.map { v in
            // 旧名でも引けるようにする (「武蔵野の森」→ 京王アリーナTOKYO)
            [v.name, v.nameKana, v.prefecture] + v.aliasList
        })
    }

    private var filteredVenues: [Venue] {
        let q = searchText.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return directory.venues }
        // 索引が無い間は絞り込まない (黙って 0 件にする方が悪い)。
        guard let catalog else { return directory.venues }
        return catalog.filter(directory.venues, needle: q)
    }

    var body: some View {
        List {
            Section {
                row(label: String(localized: L10n.Components.pickerNone), venue: nil)
            }

            if filteredVenues.isEmpty {
                ImasEmptyState(
                    systemImage: "magnifyingglass",
                    title: String(localized: L10n.Components.pickerEmpty),
                    message: String(localized: L10n.Components.venuePickerNoMatch(query: searchText))
                )
                .listRowBackground(Color.clear)
            } else {
                ForEach(grouped, id: \.area) { group in
                    Section(group.area) {
                        ForEach(group.venues) { venue in
                            row(label: venue.name, venue: venue)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .imasForm()
        .searchable(text: $searchText, prompt: String(localized: L10n.Components.venuePickerSearchPrompt))
        .navigationTitle(String(localized: L10n.Events.infoVenue))
        .navigationBarTitleDisplayMode(.inline)
        .task { catalog = makeCatalog() }
    }

    private func row(label: String, venue: Venue?) -> some View {
        let id = venue?.id
        return ImasSelectableRow(
            title: label,
            subtitle: venue.flatMap(subtitle(for:)),
            isSelected: selected == id,
            isSingle: true
        ) {
            selected = id
            dismiss()
        }
    }

    /// キャパと旧名を副題に出す。キャパは出典が取れた会場だけ入っているので nil もある。
    private func subtitle(for venue: Venue) -> String? {
        var parts: [String] = []
        if let cap = venue.capacityLabel { parts.append(cap) }
        if let former = venue.aliasList.first { parts.append(String(localized: L10n.Components.venuePickerFormer(name: former))) }
        return parts.isEmpty ? nil : parts.joined(separator: " ・ ")
    }
}
