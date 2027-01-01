import SwiftUI

/// 検索モードの開き閉じ。一覧の画面 (`SongListView`) の状態に置くと、開くたびに数千行の一覧まで
/// 組み直すので、ここに分けて持ち、重ねる側 (`SongSearchModeHost`) だけが読む。
@MainActor
@Observable
final class SongSearchPresenter {
    /// 重ねているか (閉じる動きの間も真)。
    private(set) var isPresented = false
    /// 広がった状態か。
    private(set) var isExpanded = false
    /// 押した欄の枠 (window の座標)。
    private(set) var source: CGRect = .zero

    /// 動きの長さと曲線。途中で向きが変わっても、いまの位置から続く。
    private static let motion = Animation.smooth(duration: 0.28)

    func open(from source: CGRect) {
        self.source = source
        isPresented = true
    }

    /// 重ねた画面が載ったとき・閉じている途中でもう一度押したとき。
    func expand(reduceMotion: Bool) {
        withAnimation(reduceMotion ? nil : Self.motion) { isExpanded = true }
    }

    func close(reduceMotion: Bool) {
        // キーボードは状態を変える前に下げる。画面の更新の中で下げると、SwiftUI が欄に
        // 入力を戻し、下がりかけたキーボードがもう一度出ようとする。
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        guard !reduceMotion else {
            isExpanded = false
            isPresented = false
            return
        }
        withAnimation(Self.motion, completionCriteria: .logicallyComplete) {
            isExpanded = false
        } completion: { [self] in
            // 閉じている途中でもう一度開いていたら残す。
            if !isExpanded { isPresented = false }
        }
    }
}

/// 検索モードを一覧の上に重ねる口。`presenter` を読むのはここだけ。
struct SongSearchModeHost: View {
    let presenter: SongSearchPresenter
    let text: String
    let vm: SongListViewModel
    let dismissed: [String]
    let sheet: SongSearchQuery
    let prompt: String
    let examples: [String]
    let onSubmit: (String) -> Void

    var body: some View {
        if presenter.isPresented {
            SongSearchModeView(presenter: presenter, initialText: text, vm: vm, dismissed: dismissed, sheet: sheet,
                               prompt: prompt, examples: examples, onSubmit: onSubmit)
                .transition(.identity)
        }
    }
}

/// 楽曲一覧の検索欄を押したあとの画面 (検索モード)。
///
/// 押した欄がその場から広がり、右に「キャンセル」。欄が空なら「最近」(確定した文の履歴) と
/// 「こんな探し方も」(例の文)、打ち始めたら候補 (シリーズ・ライブ・アイドル…) を出す。
/// 候補を押すと文の打っている語を候補の名前に置き換える (確定はしない)。
/// Return・履歴・例を押すと確定して一覧に戻る。候補も例の文もコアが返す。
struct SongSearchModeView: View {
    let presenter: SongSearchPresenter
    /// 入る前の文 (キャンセルで戻す)。
    let initialText: String
    let vm: SongListViewModel
    let dismissed: [String]
    let sheet: SongSearchQuery
    /// 一覧の検索欄にいま出ている例の文 (同じ文のまま広がるように受け取る)。
    let prompt: String
    let examples: [String]
    let onSubmit: (String) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var draft: String
    @State private var suggestions: [SongSearchSuggestion] = []
    @State private var highlights: [TextSpan]
    @State private var highlightsText: String
    @State private var readTask: Task<Void, Never>?
    @State private var history: [String] = SongSearchHistory.load()

    init(presenter: SongSearchPresenter, initialText: String, vm: SongListViewModel, dismissed: [String],
         sheet: SongSearchQuery, prompt: String, examples: [String], onSubmit: @escaping (String) -> Void) {
        self.presenter = presenter
        self.initialText = initialText
        self.vm = vm
        self.dismissed = dismissed
        self.sheet = sheet
        self.prompt = prompt
        self.examples = examples
        self.onSubmit = onSubmit
        // 最初のコマから、押した欄と同じ文・同じ色で出す。
        _draft = State(initialValue: initialText)
        _highlights = State(initialValue: vm.searchView?.highlights ?? [])
        _highlightsText = State(initialValue: vm.searchViewText)
    }

    private var expanded: Bool { presenter.isExpanded }

    var body: some View {
        GeometryReader { proxy in
            let origin = proxy.frame(in: .global).origin
            // 押した欄と同じ高さに置く。枠が分からないとき (撮影用の起動) は上端から。
            let top = presenter.source.isEmpty ? 0 : max(0, presenter.source.minY - origin.y)
            VStack(spacing: 0) {
                HStack(alignment: .top, spacing: 0) {
                    ImasLargeSentenceField(
                        prompt: prompt,
                        text: $draft,
                        highlights: highlights,
                        highlightsText: highlightsText,
                        source: presenter.source.isEmpty ? .zero : presenter.source
                            .offsetBy(dx: -origin.x - DS.Space.screen, dy: -origin.y - top),
                        progress: expanded ? 1 : 0,
                        isFocused: expanded,
                        onSubmit: { submit(draft) })
                        .zIndex(1)
                    Button(String(localized: L10n.Common.actionCancel)) {
                        AppAnalytics.tap("song_list.search_cancel")
                        cancel()
                    }
                    .imasText(.rowLabel)
                    .fixedSize()
                    .frame(minHeight: DS.Size.touch)
                    .padding(.horizontal, DS.Space.gapLoose)
                    .contentShape(Rectangle())
                    .opacity(expanded ? 1 : 0)
                }
                .padding(.leading, DS.Space.screen)
                .padding(.top, top)
                .padding(.bottom, DS.Space.gapLoose)
                results
                    .opacity(expanded ? 1 : 0)
            }
            .background { DS.bg.ignoresSafeArea().opacity(expanded ? 1 : 0) }
        }
        // 閉じている途中は触れない (下の検索欄をもう一度押せる)。
        .allowsHitTesting(expanded)
        // 重ねている間、読み上げが下の一覧に入らないように。
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .onAppear {
            presenter.expand(reduceMotion: reduceMotion)
            read(initialText)
        }
        .onChange(of: draft) { _, text in if expanded { read(text) } }
        .onDisappear { readTask?.cancel() }
        .trackScreen("song_search_mode")
    }

    private var results: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if draft.trimmingCharacters(in: .whitespaces).isEmpty {
                    if !history.isEmpty {
                        textSection(String(localized: L10n.Songs.searchRecent), history)
                    }
                    textSection(String(localized: L10n.Songs.searchExamples), examples)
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
        guard expanded else { return }
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !t.isEmpty { SongSearchHistory.add(t) }
        presenter.close(reduceMotion: reduceMotion)
        // 欄は決めた文を見せたまま縮む (下の検索欄も同じ文になる)。
        draft = t
        onSubmit(t)
    }

    private func cancel() {
        guard expanded else { return }
        presenter.close(reduceMotion: reduceMotion)
        draft = initialText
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
        var list = load().filter { $0 != text }
        list.insert(text, at: 0)
        UserDefaults.standard.set(Array(list.prefix(limit)), forKey: key)
    }
}
