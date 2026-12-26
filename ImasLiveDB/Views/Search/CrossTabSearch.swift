import SwiftUI

/// タブの識別。`ContentView` の `TabView` の tag と対で持つ。
///
/// 生の数字を各画面に配ると、タブを 1 つ足したときに直し漏れる。
enum RootTab: Int, CaseIterable, Hashable {
    case schedule = 0, events = 1, songs = 2, idols = 3, produce = 4

    /// 「他のタブに N 件」で押せる先。検索欄を持つ一覧だけ。
    static let searchable: [RootTab] = [.events, .songs, .idols]

    /// タブとしての行き先。文言もそちら (コア) から引く。
    var destination: AppDestination {
        switch self {
        case .schedule: return .schedule
        case .events: return .events
        case .songs: return .songs
        case .idols: return .idols
        case .produce: return .produce
        }
    }

    var label: String { destination.label }
}

/// タブを跨いだ検索の引き継ぎ。
///
/// ## なぜこれがあるか
///
/// 以前は虫眼鏡 1 つで横断検索 (`UnifiedSearchView`) を開いていた。1.11.0 で
/// 検索を各一覧の中に入れてから、横断検索が単独で提供するものは「すべて」スコープ
/// だけになっていた — 曲・アイドル・ライブ・歌詞は全部それぞれの一覧が持っている。
/// しかも一覧側の方が強い (ブランド絞り込みや並び順と組み合わせられる)。
///
/// 残っていた価値は「どのタブにあるか分からないものを探せる」ことだけなので、
/// 画面ごと畳んで、各一覧が「他のタブに N 件」を出す形に移した。
@Observable
@MainActor
final class CrossTabSearch {
    static let shared = CrossTabSearch()

    /// 移動先のタブ。`ContentView` が拾って切り替え、受け取った一覧が nil に戻す。
    private(set) var target: RootTab?
    /// 引き継ぐ検索語。
    private(set) var query: String = ""

    private init() {}

    func hand(_ query: String, to tab: RootTab) {
        self.query = query
        self.target = tab
    }

    /// 自分宛なら語を受け取る (受け取ったら消す。戻ってきたときに再適用されないように)。
    func take(for tab: RootTab) -> String? {
        guard target == tab else { return nil }
        target = nil
        return query
    }
}

/// 「他のタブに N 件」のチップ列。
///
/// 件数はコアが数える (各一覧の絞り込みと同じ索引を通るので、押した先で数が
/// 変わらない)。0 件の種別は出さない。
struct CrossTabCountChips: View {
    /// 打った語。空なら何も出さない。
    let query: String
    /// いま見ているタブ (自分自身は出さない)。
    let from: RootTab
    /// 「文で探す」をここに出すか。楽曲の一覧は文を自分で読み、拾えないときだけ
    /// 一覧の最後に「ChatGPTに聞く」を出すので、ここには出さない。
    var showsNaturalSearch = true

    @State private var counts = CrossTabSearchCounts()
    @State private var naturalSearch: NaturalSearchQuery?
    @State private var assistantOrder: AssistantOrder?

    var body: some View {
        // 器は常に置く (中身が無くても高さ 0)。`Group { if ... }` だと候補が空のとき
        // View ごと消えて `.task` が走らず、件数が 0 のままでまた消える、で永久に出なかった。
        VStack(spacing: 0) {
            if !suggestions.isEmpty || offersNaturalSearch {
                // 上のスコープ列 (「ほかに」) と同じ形の見出しを置く。
                // 見出しが無いと、同じ見た目のチップ列が 2 段あるだけになり、
                // 「絞り込む対象を変える」のか「別の画面へ移る」のかが読めない。
                ImasChipRow {
                    if !suggestions.isEmpty {
                        Text(String(localized: L10n.Search.crossTabTitle)).imasText(.note)
                        ForEach(suggestions, id: \.tab) { item in
                            ImasFilterChip(text: String(localized: L10n.Search.crossTabCount(tab: item.tab.label, count: item.count)), isSelected: false) {
                                AppAnalytics.tap("cross_tab_search.jump")
                                CrossTabSearch.shared.hand(query, to: item.tab)
                            }
                        }
                    }
                    // 語の一致で届かないもの (「去年の合同ライブに出たアイドル」) の行き先。
                    // ChatGPT とつないである人にだけ出す。
                    if offersNaturalSearch {
                        ImasFilterChip(text: String(localized: L10n.Search.natural), systemImage: "text.magnifyingglass", isSelected: false) {
                            AppAnalytics.tap("natural_search.open")
                            naturalSearch = NaturalSearchQuery(text: query)
                        }
                    }
                    // 一覧で返せない問い (「次のライブはいつ？」) と、やってほしいこと (「〜に参加を付けて」) の行き先。
                    if offersAssistant {
                        ImasFilterChip(text: String(localized: L10n.Search.askChat), systemImage: "text.bubble", isSelected: false) {
                            AppAnalytics.tap("assistant.open")
                            assistantOrder = AssistantOrder(text: query)
                        }
                    }
                }
                .padding(.vertical, DS.Space.gapTight)
            }
        }
        // 打鍵ごとにコアへ 1 往復 (数えるだけなので実体は運ばない)。
        .task(id: query) { await reload() }
        .sheet(item: $naturalSearch) { NaturalSearchSheet(initialQuery: $0.text) }
        .sheet(item: $assistantOrder) { AssistantSheet(initialOrder: $0.text) }
    }

    /// 「チャットで聞く」を出すか。受ける長さかどうかはコアが決める。
    private var offersAssistant: Bool {
        ChatGPTPlanSession.shared.canUsePlan && assistantAccepts(order: query)
    }

    /// 「文で探す」を出すか。受ける長さかどうかはコアが決める。
    private var offersNaturalSearch: Bool {
        showsNaturalSearch && ChatGPTPlanSession.shared.canUsePlan && naturalSearchAccepts(query: query)
    }

    private var suggestions: [(tab: RootTab, count: Int)] {
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { return [] }
        return RootTab.searchable.compactMap { tab in
            guard tab != from else { return nil }
            let n = count(for: tab)
            return n > 0 ? (tab, n) : nil
        }
    }

    private func count(for tab: RootTab) -> Int {
        switch tab {
        case .events: return counts.events
        case .songs: return counts.songs
        case .idols: return counts.idols
        default: return 0
        }
    }

    /// 件数を引き直す。まだ数えられない (スナップショット未ロード) 間は待つ。
    ///
    /// 起動直後はスナップショットがまだ載っていないことがある。そこで諦めると、
    /// 語を打ち替えるまでチップが出ない (`.task(id:)` は語が変わらないと再実行
    /// されないため)。載るまで数回だけ待ち直す。
    private func reload() async {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            counts = CrossTabSearchCounts()
            return
        }
        for attempt in 0..<6 {
            if attempt > 0 {
                try? await Task.sleep(for: .milliseconds(400))
                if Task.isCancelled { return }
            }
            if let got = try? await AppContainer.shared.globalSearchReading.counts(query: trimmed) {
                counts = got
                return
            }
        }
        // 数えられないまま。0 件として扱う (チップを出さない) 以外にできることがない。
        counts = CrossTabSearchCounts()
    }
}
