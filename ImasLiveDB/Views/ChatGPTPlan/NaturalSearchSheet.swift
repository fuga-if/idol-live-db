import os
import SwiftUI

/// シートに渡す検索文 (`.sheet(item:)` 用)。
///
/// 楽曲一覧から開いたときは、検索欄で拾えた札と拾えなかった語も添える (会話の頭に
/// 「一緒に渡したもの」として見せる。中身はコアが ChatGPT への頼みに積む)。
struct NaturalSearchQuery: Identifiable {
    let id = UUID()
    let text: String
    var chips: [String] = []
    var unmatchedWords: [String] = []
}

/// ChatGPT に聞く。利用者の ChatGPT プランでモデルに DB を引かせ、当たったものをいつもの行で出す。
///
/// 会話の形にする (docs/DESIGN_SYSTEM.md §9 のチャットと同じ作り): 利用者の文は右の紙片、
/// ChatGPT の返事は吹き出しにしない地の文。下の入力欄で続けて聞ける (前のやり取りはコアが積む)。
/// 出すのはコアが「DB に実在する」と確かめた id の曲・アイドル・ライブだけで、行を押せば
/// いつもの詳細へ進む。
struct NaturalSearchSheet: View {
    let initialQuery: String
    var contextChips: [String] = []
    var unmatchedWords: [String] = []
    /// 「一覧で見る」: 答えの曲を札にして楽曲一覧に戻す。nil なら出さない (楽曲一覧以外から開いたとき)。
    var onShowInList: ((PickedSongs) -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var draft = ""
    @State private var turns: [Turn] = []
    @State private var path: [DetailDestination] = []
    @State private var runTask: Task<Void, Never>?
    @State private var playFailed = false
    @State private var followUpHint: String?

    private var session: ChatGPTPlanSession { .shared }

    /// 1 回のやり取り。
    private struct Turn: Identifiable {
        let id = UUID()
        let question: String
        var phase: Phase
    }

    private enum Phase {
        /// 調べている途中。`done` は済んだ手順の一言、`current` はいまの一言。
        case running(done: [String], current: String)
        case done(Results)
        case failed(String)
    }

    /// 実体化まで済んだ結果。並びはコアが返した id の順。
    private struct Results {
        var interpretation: String
        var songs: [Song] = []
        var idols: [Idol] = []
        var events: [EventWithDate] = []
        var unreadable = false

        var isEmpty: Bool { songs.isEmpty && idols.isEmpty && events.isEmpty }
    }

    private var isRunning: Bool {
        if case .running = turns.last?.phase { return true }
        return false
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: DS.Space.section) {
                        if !session.canUsePlan {
                            ImasEmptyState(
                                systemImage: "text.magnifyingglass",
                                title: "ChatGPT とつなぐと使えます",
                                message: "マイページの「ChatGPT とつなぐ」から、ChatGPT Plus / Pro のアカウントでログインしてください"
                            )
                        } else if turns.isEmpty {
                            examples
                        }
                        ForEach(Array(turns.enumerated()), id: \.element.id) { index, turn in
                            turnView(turn, isFirst: index == 0)
                                .id(turn.id)
                        }
                    }
                    .padding(.horizontal, DS.Space.screen)
                    .padding(.vertical, DS.Space.section)
                    .frame(maxWidth: DS.readableContentWidth)
                    .frame(maxWidth: .infinity)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: turns.count) { _, _ in
                    if let last = turns.last { withAnimation { proxy.scrollTo(last.id, anchor: .top) } }
                }
            }
            .background(DS.bg)
            .safeAreaInset(edge: .bottom) {
                if session.canUsePlan {
                    ImasChatComposer(
                        prompt: followUpHint.map { "続けて聞く（例: \($0)）" } ?? "続けて聞く",
                        text: $draft,
                        canSend: naturalSearchAccepts(query: draft),
                        isRunning: isRunning,
                        onSend: send,
                        onStop: cancel
                    ) { EmptyView() }
                }
            }
            .navigationTitle("ChatGPTに聞く")
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.read(onClose: { dismiss() }))
            .navigationDestination(for: DetailDestination.self) { dest in
                DetailContentView(destination: dest) { path.append($0) }
            }
        }
        .onAppear {
            guard turns.isEmpty, session.canUsePlan, naturalSearchAccepts(query: initialQuery) else {
                if turns.isEmpty { draft = initialQuery }
                return
            }
            ask(initialQuery)
        }
        .onDisappear { runTask?.cancel() }
        .trackScreen("natural_search")
    }

    // MARK: - 中身

    private var examples: some View {
        ImasSection("たとえば", style: .small) {
            ImasCardList(naturalSearchExamples(), id: \.self) { example in
                Button {
                    AppAnalytics.tap("natural_search.example")
                    ask(example)
                } label: {
                    ImasNavRow(title: example, systemImage: "text.magnifyingglass", iconTone: .neutral)
                }
                .buttonStyle(.imasRow)
            }
        }
    }

    @ViewBuilder
    private func turnView(_ turn: Turn, isFirst: Bool) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.gapLoose) {
            ImasChatBubble(turn.question)
            if isFirst, !contextChips.isEmpty || !unmatchedWords.isEmpty {
                ImasChatContextChips(solid: contextChips, dashed: unmatchedWords,
                                     caption: "一覧の札と、札にできなかった語も渡しました")
            }
            switch turn.phase {
            case .running(let done, let current):
                ImasChatSpeaker(name: "ChatGPT")
                ForEach(Array(done.enumerated()), id: \.offset) { _, step in ImasChatStep(step) }
                ImasChatThinking(current)
            case .done(let results):
                answerView(results, question: turn.question)
            case .failed(let message):
                ImasChatSpeaker(name: "ChatGPT")
                ImasEmptyState(.failed, title: "探せませんでした", message: message,
                               actionTitle: "もう一度", action: { retry(turn) })
            }
        }
    }

    @ViewBuilder
    private func answerView(_ results: Results, question: String) -> some View {
        ImasChatSpeaker(name: "ChatGPT")
        if results.isEmpty {
            Text(results.unreadable ? "うまく探せませんでした。" : "当てはまるものが見つかりませんでした。")
                .imasText(.body)
            Text("言い方を変えるか、文を短くして試してください").imasText(.note)
        } else if !results.interpretation.isEmpty {
            HStack(alignment: .firstTextBaseline, spacing: DS.Space.gap) {
                Text(results.interpretation).imasText(.cardTitle)
                if !results.songs.isEmpty { Text("\(results.songs.count)曲").imasText(.meta) }
            }
        }
        if !results.songs.isEmpty {
            if playFailed {
                ImasNote("続けて流すには Apple Music の契約か Spotify の連携が要ります。", systemImage: "music.note")
            }
            ImasCardList(results.songs, id: \.id) { song in
                Button { path.append(.song(song)) } label: {
                    ImasSongRow(song: song, trailing: .chevron)
                }
                .buttonStyle(.imasRow)
            }
            HStack(spacing: DS.Space.gap) {
                ImasButton(title: "続けて流す", systemImage: "play.fill", role: .primary, size: .small) {
                    playAll(results.songs)
                }
                if onShowInList != nil {
                    ImasButton(title: "一覧で見る", systemImage: "line.3.horizontal.decrease", role: .secondary, size: .small) {
                        showInList(results, question: question)
                    }
                }
            }
            if onShowInList != nil {
                Text("一覧で見る＝この条件を札にして楽曲一覧に戻る").imasText(.note)
            }
        }
        if !results.idols.isEmpty {
            ImasSection("アイドル", count: "\(results.idols.count)人") {
                ImasCardList(results.idols, id: \.id) { idol in
                    Button { path.append(.idol(idol)) } label: {
                        ImasIdolRow(idol: idol, brand: BrandColors.hex(for: idol.brandId), trailing: .chevron)
                    }
                    .buttonStyle(.imasRow)
                }
            }
        }
        if !results.events.isEmpty {
            ImasSection("ライブ", count: "\(results.events.count)件") {
                ImasCardList(results.events, id: \.id) { item in
                    Button { path.append(.event(item.event)) } label: {
                        ImasEventRow(event: item.event, date: item.firstDate, lastDate: item.lastDate, subtitle: item.dateRange,
                                     showsChevron: true)
                    }
                    .buttonStyle(.imasRow)
                }
            }
        }
    }

    // MARK: - 処理

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard naturalSearchAccepts(query: text) else { return }
        draft = ""
        ask(text)
    }

    /// 聞く。前のやり取り (答えが出たもの) は history としてコアが先に積む。
    private func ask(_ query: String) {
        guard session.canUsePlan, naturalSearchAccepts(query: query) else { return }
        runTask?.cancel()
        AppAnalytics.tap("natural_search.run")
        let history: [NaturalSearchTurn] = turns.compactMap { turn in
            guard case .done(let r) = turn.phase else { return nil }
            return NaturalSearchTurn(question: turn.question, interpretation: r.interpretation, songIds: r.songs.map(\.id))
        }
        turns.append(Turn(question: query, phase: .running(done: [], current: "探しています…")))
        let turnId = turns[turns.count - 1].id
        followUpHint = nil
        runTask = Task {
            do {
                let answer = try await NaturalSearchRunner.run(query: query, history: history) { label in
                    update(turnId) { phase in
                        guard case .running(var done, let current) = phase else { return phase }
                        if current != label, current != "探しています…", !done.contains(current) { done.append(current) }
                        return .running(done: done, current: label)
                    }
                }
                let results = try await materialize(answer)
                if Task.isCancelled { return }
                update(turnId) { _ in .done(results) }
                followUpHint = await NaturalSearchRunner.followUpHint(songIds: results.songs.map(\.id))
            } catch is CancellationError {
                // 止めた。途中のやり取りは消す。
                turns.removeAll { $0.id == turnId }
            } catch {
                if Task.isCancelled { return }
                Logger.database.error("natural_search_failed: \(error.localizedDescription)")
                update(turnId) { _ in .failed(error.localizedDescription) }
            }
        }
    }

    private func retry(_ turn: Turn) {
        turns.removeAll { $0.id == turn.id }
        ask(turn.question)
    }

    private func update(_ id: UUID, _ change: (Phase) -> Phase) {
        guard let i = turns.firstIndex(where: { $0.id == id }) else { return }
        turns[i].phase = change(turns[i].phase)
    }

    private func showInList(_ results: Results, question: String) {
        AppAnalytics.tap("natural_search.show_in_list")
        let label = results.interpretation.isEmpty ? question : results.interpretation
        onShowInList?(PickedSongs(label: label, songIds: results.songs.map(\.id)))
        dismiss()
    }

    private func playAll(_ songs: [Song]) {
        AppAnalytics.tap("natural_search.play_all")
        Task { playFailed = !(await PlaylistPlayback.play(songs)) }
    }

    private func cancel() {
        runTask?.cancel()
        runTask = nil
    }

    /// id 列を行に出す実体にする。並びは id 列のまま。
    private func materialize(_ answer: NaturalSearchAnswer) async throws -> Results {
        let container = AppContainer.shared
        async let songs = container.songReading.songs(ids: answer.songIds)
        async let idols = container.idolReading.idols(ids: answer.idolIds)
        async let events = container.eventReading.eventsByIds(answer.eventIds)
        return Results(
            interpretation: answer.interpretation,
            songs: Self.ordered(try await songs, by: answer.songIds),
            idols: Self.ordered(try await idols, by: answer.idolIds),
            events: Self.ordered(try await events, by: answer.eventIds),
            unreadable: answer.unreadable
        )
    }

    /// 読み取りの口が返した並びに依らず、id 列の順に並べる。
    private static func ordered<T: Identifiable>(_ items: [T], by ids: [String]) -> [T] where T.ID == String {
        let byId = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return ids.compactMap { byId[$0] }
    }
}
