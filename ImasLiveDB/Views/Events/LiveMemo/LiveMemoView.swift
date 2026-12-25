import SwiftUI

/// ライブを見ながらセトリをメモする画面 (運営だけ)。
///
/// 下の候補 (前の公演で同じころに歌った曲) か探した曲を押すと次の番号で足す。「MC」「アンコール」で区切り、
/// 「1つ戻す」で最後の行を消し、行は掴んで並べ替える。押すたびに端末に保存するので、電波が無くても書ける。
/// 終演後に「確認へ」から歌った人を確かめ、「まとめて反映する」でセトリにする (サーバに送るのはそこだけ)。
struct LiveMemoView: View {
    let show: Show
    /// 頭に添える `DAY2・Kアリーナ横浜`。
    let subtitle: String
    /// 反映できたとき (公演の画面がセトリを読み直す)。
    var onApplied: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(AppDatabase.self) private var database
    @State private var model: LiveMemoModel
    @State private var showsReview = false
    /// 補足と歌った人を直す行 (メモの並びの添字)。
    @State private var editing: LiveMemoPickTarget?
    @FocusState private var searchFocused: Bool

    private var texts: LiveMemoTexts { LiveMemoModel.texts }

    init(show: Show, subtitle: String, onApplied: @escaping () -> Void) {
        self.show = show
        self.subtitle = subtitle
        self.onApplied = onApplied
        _model = State(initialValue: LiveMemoModel(showId: show.id))
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                List {
                    ForEach(Array(model.rows.enumerated()), id: \.offset) { index, row in
                        ImasLiveMemoRow(
                            number: row.number,
                            label: row.label,
                            detail: row.detail,
                            isDivider: row.kind != .song,
                            isLatest: index == model.rows.count - 1 && row.kind == .song
                        )
                        .contentShape(Rectangle())
                        .onTapGesture {
                            guard row.kind == .song else { return }
                            editing = LiveMemoPickTarget(index: index)
                        }
                        .id(index)
                    }
                    .onMove { model.move(from: $0, to: $1) }
                    // 消すのは「1つ戻す」だけ (暗い会場で削除の丸を押し間違えないよう、行には出さない)。
                    .deleteDisabled(true)
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .background(DS.bg)
                // 並べ替えの掴みを常に出す (メモ中に編集モードへ切り替える手間を無くす)。
                .environment(\.editMode, .constant(.active))
                .onChange(of: model.rows.count) { _, count in
                    guard count > 0 else { return }
                    withAnimation(.imasStandard) { proxy.scrollTo(count - 1, anchor: .bottom) }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { panel }
            .toolbar { toolbar }
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(isPresented: $showsReview) {
                LiveMemoReviewView(show: show, entries: model.entries) {
                    model.discard()
                    onApplied()
                    dismiss()
                }
                .environment(database)
            }
            .imasErrorAlert(String(localized: L10n.Events.liveMemoCannotSave), message: $model.saveError)
            .sheet(item: $editing) { target in
                if model.entries.indices.contains(target.index), model.rows.indices.contains(target.index) {
                    let entry = model.entries[target.index]
                    LiveMemoItemEditor(
                        songTitle: model.rows[target.index].label,
                        units: model.units,
                        initialNote: entry.note,
                        initialSingerIds: entry.singerIds,
                        allowsReset: true
                    ) { note, singers in
                        model.update(at: target.index, note: note, singerIds: singers)
                    }
                    .environment(database)
                }
            }
            .task { await model.load() }
            .trackScreen("live_memo")
        }
        .interactiveDismissDisabled()
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button(String(localized: L10n.Common.actionClose)) { dismiss() }
        }
        ToolbarItem(placement: .principal) {
            VStack(spacing: 0) {
                Text(texts.memoTitle).font(.imasHeadline)
                if !subtitle.isEmpty {
                    Text(subtitle).font(.imasCaption).foregroundStyle(DS.ink3)
                }
            }
        }
        ToolbarItem(placement: .confirmationAction) {
            Button {
                AppAnalytics.tap("live_memo.review")
                searchFocused = false
                showsReview = true
            } label: {
                if model.isSaved && model.songCount == 0 {
                    ImasLiveMemoSavedMark(text: texts.saved)
                } else {
                    Text(texts.toReview)
                }
            }
            .disabled(model.songCount == 0)
        }
    }

    // MARK: - 下の面

    private var panel: some View {
        ImasLiveMemoPanel {
            HStack(spacing: 0) {
                ImasLiveMemoChipBar {
                    ImasLiveMemoChip(title: texts.mc) { model.addDivider(.mc) }
                    ImasLiveMemoChip(title: texts.encore) { model.addDivider(.encore) }
                    ImasLiveMemoChip(title: texts.announcement) { model.addDivider(.announcement) }
                    ImasLiveMemoChip(title: texts.costumeChange) { model.addDivider(.costumeChange) }
                    ImasLiveMemoChip(title: texts.undo, systemImage: "arrow.uturn.backward") { model.undo() }
                        .disabled(model.entries.isEmpty)
                }
                if model.isSaved && model.songCount > 0 {
                    ImasLiveMemoSavedMark(text: texts.saved)
                        .padding(.trailing, DS.sp5)
                        .padding(.bottom, DS.sp3)
                }
            }

            let searching = !model.query.trimmingCharacters(in: .whitespaces).isEmpty
            let songs = searching ? model.searchResults : model.candidates.songs
            let heading = searching ? texts.searchHeading : model.candidates.heading
            if !heading.isEmpty, !songs.isEmpty {
                ImasLiveMemoCaption(text: heading)
            }
            ForEach(songs, id: \.songId) { song in
                ImasLiveMemoCandidateRow(title: song.title) { model.add(song) }
            }
            ImasLiveMemoSearchField(placeholder: texts.searchPlaceholder, text: $model.query)
                .focused($searchFocused)
                .padding(.top, DS.sp3)
        }
    }
}
