import SwiftUI

struct SongTagPicker: View {
    @Environment(\.dismiss) private var dismiss
    /// タグ色なしチップの背景 .accentColor (= 推しカラー tint) を実色解決するために保持。
    let songId: String
    /// 対象曲（どの曲にタグを付けているか明示する見出し用）。汎用の SongRowView で表示する。
    var song: SongWithArtists?
    var onApplied: (() -> Void)?

    @State private var vm: SongTagPickerViewModel
    @State private var searchText = ""
    @State private var selectedTagIds: Set<String> = []
    /// 選択された CommunityTag の実体辞書。検索で tags が差し替わっても選択済みを保持する。
    @State private var selectedTagsById: [String: CommunityTag] = [:]
    @State private var showCreateSheet = false
    /// 適用完了後のシェア導線。非 nil で完了 + シェア画面に切り替わる。
    @State private var appliedShare: TagShareContext?

    init(songId: String, song: SongWithArtists? = nil, onApplied: (() -> Void)? = nil) {
        self.songId = songId
        self.song = song
        self.onApplied = onApplied
        _vm = State(initialValue: SongTagPickerViewModel(songId: songId))
    }

    private var trimmedSearch: String { searchText.trimmingCharacters(in: .whitespaces) }
    private var exactMatchExists: Bool { vm.pool.containsName(trimmedSearch) }
    private var candidates: [CommunityTag] { vm.pool.matching(trimmedSearch) }

    var body: some View {
        NavigationStack {
            if let share = appliedShare {
                TagShareCompletionView(context: share, onClose: { dismiss() })
                    .navigationTitle(String(localized: L10n.Tags.pickerTitle))
                    .navigationBarTitleDisplayMode(.inline)
                    .imasSheetToolbar(.read(onClose: { dismiss() }))
            } else {
                pickerContent
            }
        }
    }

    private var pickerContent: some View {
            ImasFormPage {
                // 対象曲を汎用の曲行コンポーネントで表示 (どの曲に付けているか明示)。
                if let song {
                    ImasCardList {
                        SongRowView(item: song)
                    }
                }

                // 検索語をそのまま新規タグ名にできる導線 (デザインの「このタグを作成」)。
                if !trimmedSearch.isEmpty && !exactMatchExists {
                    ImasCardList {
                        ImasActionRow(title: String(localized: L10n.Tags.pickerCreateNamed(name: trimmedSearch)), systemImage: "plus.circle.fill") {
                            AppAnalytics.tap("song_tag_picker.create_from_search")
                            showCreateSheet = true
                        }
                    }
                }

                if trimmedSearch.isEmpty && !vm.isLoading && !vm.pool.all.isEmpty {
                    // 検索していないときはカテゴリ (ムード・シーン …) ごとに見出しを分ける。中はよく使われる順。
                    ForEach(vm.categoryGroups) { group in
                        VStack(alignment: .leading, spacing: DS.Space.header) {
                            ImasSectionHeader(group.label, style: .small)
                            ImasChipFlow {
                                ForEach(group.tags) { tag in tagChip(tag) }
                            }
                        }
                    }
                } else {
                    VStack(alignment: .leading, spacing: DS.Space.header) {
                        ImasSectionHeader(trimmedSearch.isEmpty ? String(localized: L10n.Tags.pickerPopular) : String(localized: L10n.Tags.pickerCandidates), style: .small)
                        if vm.isLoading {
                            ImasInlineLoading()
                        } else if candidates.isEmpty {
                            ImasNote(String(localized: L10n.Tags.pickerNoResults))
                        } else {
                            ImasChipFlow {
                                ForEach(candidates) { tag in tagChip(tag) }
                            }
                        }
                    }
                }

                // 作成だけしたい場合のフォールバック (色やカテゴリも付けたいとき)。
                ImasActionRow(title: String(localized: L10n.Tags.pickerCreateFull), systemImage: "plus") {
                    AppAnalytics.tap("song_tag_picker.create_full")
                    showCreateSheet = true
                }
            }
            .navigationTitle(String(localized: L10n.Tags.pickerTitle))
            .navigationBarTitleDisplayMode(.inline)
            .trackScreen("song_tag_picker")
            .searchable(text: $searchText, prompt: String(localized: L10n.Tags.pickerSearch))
            .imasSheetToolbar(.submit(canSubmit: !selectedTagIds.isEmpty && !vm.isApplying, onCancel: { dismiss() }, onSubmit: {
                // タップ直後に同期的にガードを立てる。Task 起動〜isApplying=true までの
                // 間隙での連打による二重送信を防ぐ (サーバは冪等だが UI 上のフラッシュ防止)。
                guard !vm.isApplying else { return }
                AppAnalytics.tap("song_tag_picker.apply")
                Task {
                    if let share = await vm.applyTags(selectedTagIds, selectedTagsById: selectedTagsById, song: song) {
                        onApplied?()
                        // 即 dismiss せず、完了 + シェア導線に切り替える (閉じるのはユーザー操作)。
                        appliedShare = share
                    }
                }
            }))
            .sheet(isPresented: $showCreateSheet) {
                TagCreateSheet(onCreated: { newTag in
                    vm.insertCreated(newTag)
                    selectedTagIds.insert(newTag.id)
                    selectedTagsById[newTag.id] = newTag
                }, initialName: trimmedSearch)
            }
            .alert(String(localized: L10n.Tags.pickerFailed), isPresented: Binding(get: { vm.applyError != nil }, set: { if !$0 { vm.applyError = nil } })) {
                Button("OK") { vm.applyError = nil }
            } message: {
                Text(vm.applyError ?? "")
            }
            .task { await vm.loadData() }
    }

    @ViewBuilder
    private func tagChip(_ tag: CommunityTag) -> some View {
        TagSelectChip(
            tag: tag,
            isApplied: vm.myTagIds.contains(tag.id),
            isSelected: selectedTagIds.contains(tag.id)
        ) {
            if selectedTagIds.contains(tag.id) {
                selectedTagIds.remove(tag.id)
                selectedTagsById.removeValue(forKey: tag.id)
            } else {
                selectedTagIds.insert(tag.id)
                selectedTagsById[tag.id] = tag
            }
        }
    }

}
