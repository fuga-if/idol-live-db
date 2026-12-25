import SwiftUI

/// 楽曲一覧の検索欄を押したあとの画面 (検索モード)。
///
/// 上に「キャンセル」、大きな欄 (拾った語に色)。欄が空なら「最近」(確定した文の履歴) と
/// 「こんな探し方も」(例の文)、打ち始めたら候補 (シリーズ・ライブ・アイドル…) を出す。
/// 候補を押すと文の打っている語を候補の名前に置き換える (確定はしない)。
/// Return・履歴・例を押すと確定して一覧に戻る。候補も例の文もコアが返す。
struct SongSearchModeView: View {
    /// 入る前の文 (キャンセルで戻す)。
    let initialText: String
    let vm: SongListViewModel
    let dismissed: [String]
    let sheet: SongSearchQuery
    let onSubmit: (String) -> Void
    let onCancel: () -> Void

    @State private var draft = ""
    @State private var suggestions: [SongSearchSuggestion] = []
    @State private var highlights: [TextSpan] = []
    @State private var highlightsText = ""
    @State private var readTask: Task<Void, Never>?
    @State private var history: [String] = SongSearchHistory.load()

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button(String(localized: L10n.Common.actionCancel)) {
                    AppAnalytics.tap("song_list.search_cancel")
                    onCancel()
                }
                .imasText(.rowLabel)
                .frame(minHeight: DS.Size.touch)
                .padding(.horizontal, DS.Space.gap)
            }
            .padding(.horizontal, DS.Space.gapTight)
            ImasLargeSentenceField(
                prompt: songSearchExamples().first ?? "",
                text: $draft,
                highlights: highlights,
                highlightsText: highlightsText,
                onSubmit: { submit(draft) })
                .padding(.horizontal, DS.Space.screen)
                .padding(.bottom, DS.Space.gapLoose)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if draft.trimmingCharacters(in: .whitespaces).isEmpty {
                        if !history.isEmpty {
                            textSection(String(localized: L10n.Songs.searchRecent), history)
                        }
                        textSection(String(localized: L10n.Songs.searchExamples), songSearchExamples())
                    } else {
                        ForEach(Array(suggestions.enumerated()), id: \.offset) { _, s in
                            Button {
                                AppAnalytics.tap("song_list.search_suggestion")
                                draft = s.text
                            } label: {
                                ImasSuggestionRow(kind: s.kind, name: s.name, highlight: s.highlight, detail: s.detail)
                            }
                            .buttonStyle(.plain)
                            .padding(.horizontal, DS.Space.screen)
                            ImasRowDivider()
                        }
                    }
                }
                .frame(maxWidth: DS.readableContentWidth)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(DS.bg)
        .onAppear { draft = initialText; read(initialText) }
        .onChange(of: draft) { _, text in
            #if PERF_MEASURE
            PerfProbe.shared.begin("type")
            #endif
            read(text)
        }
        .perfShown("songs.suggest", when: !highlightsText.isEmpty, key: highlightsText)
        .onDisappear { readTask?.cancel() }
        .trackScreen("song_search_mode")
    }

    private func textSection(_ title: String, _ items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ImasSectionHeader(title, style: .small)
                .padding(.horizontal, DS.Space.screen)
                .padding(.top, DS.Space.gapLoose)
            ImasRowDivider()
            ForEach(items, id: \.self) { text in
                Button {
                    AppAnalytics.tap("song_list.search_pick")
                    submit(text)
                } label: {
                    ImasPlainTextRow(text: text)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, DS.Space.screen)
                ImasRowDivider()
            }
        }
    }

    /// 打つたびに、色の範囲と候補を読み直す (コアの読みは数 ms。少しだけ待って打鍵をまとめる)。
    private func read(_ text: String) {
        readTask?.cancel()
        readTask = Task {
            try? await Task.sleep(for: .milliseconds(80))
            guard !Task.isCancelled else { return }
            async let spans = vm.highlights(for: text, dismissed: dismissed, sheet: sheet)
            async let found = vm.suggestions(for: text)
            let (h, s) = await (spans, found)
            guard !Task.isCancelled else { return }
            highlights = h
            highlightsText = text
            suggestions = s
        }
    }

    private func submit(_ text: String) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !t.isEmpty { SongSearchHistory.add(t) }
        onSubmit(t)
    }
}

/// 楽曲の検索欄で確定した文の履歴 (端末に保存。新しい順に 5 件。同じ文は先頭に寄せる)。
enum SongSearchHistory {
    private static let key = "song_search_history"
    private static let limit = 5

    static func load() -> [String] {
        UserDefaults.standard.stringArray(forKey: key) ?? []
    }

    static func add(_ text: String) {
        #if PERF_MEASURE
        return  // 計測で打った語を「最近の検索」に残さない
        #else
        var list = load().filter { $0 != text }
        list.insert(text, at: 0)
        UserDefaults.standard.set(Array(list.prefix(limit)), forKey: key)
        #endif
    }
}
