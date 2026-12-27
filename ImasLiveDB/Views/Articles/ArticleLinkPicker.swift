import SwiftUI

/// 本文の文字をリンクにするとき、行き先を選ぶシート。
///
/// 選んだ文字を検索欄に入れて開く。候補は、その言葉のページ (まだ無くてもよい) と、
/// 曲・アイドル・ユニットのタグ。タグの絞り込みは手元でコアの照合に任せる (`TagSearchPool`)。
struct ArticleLinkPicker: View {
    let text: String
    let onPick: (_ kind: String, _ id: String, _ display: String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query: String
    @State private var pools: [(kind: String, label: String, pool: TagSearchPool)] = []

    init(text: String, onPick: @escaping (_ kind: String, _ id: String, _ display: String) -> Void) {
        self.text = text
        self.onPick = onPick
        _query = State(initialValue: text)
    }

    var body: some View {
        NavigationStack {
            List {
                if let term = articleTermId(word: query) {
                    ImasListSection(String(localized: L10n.Articles.linkTermSection)) {
                        Button {
                            pick("term", term, display: text.isEmpty ? term : text)
                        } label: {
                            ImasRow(title: String(localized: L10n.Articles.linkTermRow(term: term)), subtitle: String(localized: L10n.Articles.linkTermNote),
                                    leading: .icon("text.book.closed"), trailing: .chevron)
                        }
                        .buttonStyle(.plain)
                    }
                }
                ForEach(pools, id: \.kind) { entry in
                    let hits = Array(entry.pool.matching(query).prefix(30))
                    if !hits.isEmpty {
                        ImasListSection(entry.label, count: "\(hits.count)") {
                            ForEach(hits) { tag in
                                Button {
                                    pick(entry.kind, tag.id, display: text.isEmpty ? tag.name : text)
                                } label: {
                                    ImasRow(title: tag.name, subtitle: tag.description, trailing: .chevron)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .imasList()
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: String(localized: L10n.Articles.linkSearch))
            .navigationTitle(String(localized: L10n.Articles.linkTitle))
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.read(onClose: { dismiss() }))
            .task { await loadPools() }
        }
    }

    private func pick(_ kind: String, _ id: String, display: String) {
        onPick(kind, id, display)
        dismiss()
    }

    private func loadPools() async {
        var out: [(kind: String, label: String, pool: TagSearchPool)] = []
        for (kind, label) in [("song_tag", String(localized: L10n.Articles.linkSongTags)), ("idol_tag", String(localized: L10n.Articles.linkIdolTags)), ("unit_tag", String(localized: L10n.Articles.linkUnitTags))] {
            out.append((kind, label, TagSearchPool(await ArticleNameBook.shared.tags(kind: kind))))
        }
        pools = out
    }
}
