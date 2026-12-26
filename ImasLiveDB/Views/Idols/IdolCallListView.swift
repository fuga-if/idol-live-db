import SwiftUI

/// アイドルの呼び方の全員。1 行に「本人 → 相手」と「相手 → 本人」を並べ、片方が無ければ「—」。
/// ユニットの仲間を先頭に、ブランドごとにまとめる。名前・読み・呼び方で探せて、向きで絞れる。
///
/// まとめ方・並び・検索の照合・向きの絞り込み・コピーの文面はコア (`idol_call_groups`)。
/// 行を押すとそのアイドルへ、長押しのメニューで呼び方をコピーできる。
struct IdolCallListView: View {
    let idol: Idol
    var navigate: ((DetailDestination) -> Void)? = nil

    @State private var query = ""
    @State private var direction: CallDirection = .both
    @State private var groups: [IdolCallGroup] = []
    @State private var others: [String: Idol] = [:]
    @State private var hasLoaded = false
    @State private var imageService = CustomImageService.shared

    private let idolReading: any IdolReading = AppContainer.shared.idolReading

    private var selfLabel: String { idol.shortName }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: DS.Space.gapLoose, pinnedViews: [.sectionHeaders]) {
                Section {
                    if hasLoaded && groups.isEmpty {
                        ImasEmptyState(
                            systemImage: "text.bubble",
                            title: query.isEmpty ? String(localized: L10n.Idols.callsEmptyTitle) : String(localized: L10n.Idols.callsSearchEmptyTitle),
                            message: query.isEmpty ? String(localized: L10n.Idols.callsEmptyMessage) : String(localized: L10n.Idols.callsSearchEmptyMessage)
                        )
                    }
                    ForEach(groups, id: \.title) { group in
                        VStack(alignment: .leading, spacing: DS.Space.header) {
                            ImasSectionHeader(group.title, count: "\(group.pairs.count)", style: .small)
                            ImasCardList {
                                ForEach(Array(group.pairs.enumerated()), id: \.element.otherId) { index, pair in
                                    if index > 0 { ImasRowDivider(inset: DS.Space.gapLoose) }
                                    row(pair)
                                }
                            }
                        }
                    }
                    if !groups.isEmpty {
                        ImasNote(String(localized: L10n.Idols.callsCredit))
                    }
                } header: {
                    controls
                }
            }
            .padding(.horizontal, DS.Space.screen)
            .padding(.bottom, DS.sp7)
        }
        .background(DS.bg)
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.immediately)
        .navigationTitle(String(localized: L10n.Idols.callsScreenTitle(name: idol.name)))
        .navigationBarTitleDisplayMode(.inline)
        .task(id: "\(query)|\(String(describing: direction))") { await load() }
        .trackScreen("idol_calls")
    }

    /// 検索・向きの切り替え・列の題。上に貼り付ける。
    private var controls: some View {
        VStack(spacing: DS.Space.gap) {
            ImasSearchField(prompt: String(localized: L10n.Idols.callsSearchPrompt), text: $query)
            ImasSegmented(options: [CallDirection.both, .outgoing, .incoming], selection: $direction) { d in
                switch d {
                case .both: String(localized: L10n.Idols.callsBoth)
                case .outgoing: String(localized: L10n.Idols.callsOutgoing(name: selfLabel))
                case .incoming: String(localized: L10n.Idols.callsIncoming(name: selfLabel))
                }
            }
            ImasCallPairHeader(outgoingTitle: String(localized: L10n.Idols.callsOutgoingHeader(name: selfLabel)), incomingTitle: String(localized: L10n.Idols.callsIncomingHeader(name: selfLabel)))
        }
        .padding(.top, DS.Space.gap)
        .background(DS.bg)
    }

    private func row(_ pair: IdolCallPair) -> some View {
        let other = others[pair.otherId]
        return Button {
            if let other { navigate?(.idol(other)) }
        } label: {
            ImasCallPairRow(
                label: other?.shortName ?? pair.otherName,
                name: pair.otherName,
                seed: other?.color,
                imageURL: imageService.imageURL(for: pair.otherId),
                outgoing: pair.outgoing,
                incoming: pair.incoming,
                selfName: idol.name
            )
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                UIPasteboard.general.string = pair.copyText
            } label: { Label(String(localized: L10n.Idols.callsCopy), systemImage: "doc.on.doc") }
            if let other {
                Button { navigate?(.idol(other)) } label: { Label(String(localized: L10n.Idols.callsOpen(name: other.name)), systemImage: "person") }
            }
        }
    }

    private func load() async {
        let loaded = (try? await idolReading.callGroups(idolId: idol.id, query: query, direction: direction)) ?? []
        // 打鍵ごとに走るので、追い越された古い結果で上書きしない。
        guard !Task.isCancelled else { return }
        let missing = Set(loaded.flatMap { $0.pairs.map(\.otherId) }).subtracting(others.keys)
        if !missing.isEmpty, let fetched = try? await idolReading.idols(ids: Array(missing)) {
            for other in fetched { others[other.id] = other }
        }
        guard !Task.isCancelled else { return }
        groups = loaded
        hasLoaded = true
    }
}
