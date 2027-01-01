import SwiftUI

/// タグ画面の push 遷移先。値ベース push にして二重 push をスロットルで防ぐ。
enum TagRoute: Hashable {
    case detail(id: String, name: String)
}

struct TagListView: View {
    @State private var navPath = NavigationPath()
    @State private var vm = TagListViewModel()
    @State private var selectedCategory = ""
    @State private var selectedSort = "popular"
    @Environment(AppDatabase.self) private var database
    @State private var showsGlossary = false
    @State private var showCreateSheet = false
    @State private var showFilterSheet = false
    /// 一覧の名前絞り込み。タグは全件 (limit 1000) を取得済みなのでクライアント側で絞る。
    @State private var nameFilter = ""
    /// 1 本の一覧か、カテゴリ (ムード・シーン …) ごとの見出しに分けるか。
    @State private var layout: TagListLayout = .flat

    private let categories: [(value: String, label: String)] = [
        ("", String(localized: L10n.Tags.listCategoryAll)), ("mood", String(localized: L10n.Tags.listCategoryMood)), ("scene", String(localized: L10n.Tags.listCategoryScene)), ("special", String(localized: L10n.Tags.listCategorySpecial)), ("free", String(localized: L10n.Tags.listCategoryFree))
    ]
    private let sortOptions: [(value: String, label: String)] = [
        ("popular", String(localized: L10n.Tags.listSortPopular)), ("recent", String(localized: L10n.Tags.listSortRecent)), ("name", String(localized: L10n.Tags.listSortName))
    ]

    private var activeFilterCount: Int {
        (selectedCategory.isEmpty ? 0 : 1) + (nameFilter.isEmpty ? 0 : 1)
    }

    /// 名前絞り込み用の索引。`vm.tags` が入れ替わった時だけ組み直す。
    /// 照合はコア (`domain/text_search_index.rs`) に一任するので、他の一覧と同じく
    /// ひらがな↔カタカナを畳む (タグ名はユーザーが打つ自由文字列なので揺れが大きい)。
    @State private var catalog: TextSearchCatalog?

    /// 名前絞り込み適用後のタグ。名前・説明の部分一致で絞る。
    private var filteredTags: [CommunityTag] {
        let trimmed = nameFilter.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return vm.tags }
        // 索引が無い間は絞り込まない (黙って 0 件にする方が悪い)。
        guard let catalog else { return vm.tags }
        return catalog.filter(vm.tags, needle: trimmed)
    }

    var body: some View {
        NavigationStack(path: $navPath) {
            List {
                Section {
                    ImasNameFilterField(prompt: String(localized: L10n.Tags.listNameFilter), text: $nameFilter)
                        .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 8, trailing: 16))
                }
                .listRowBackground(Color.clear)

                ImasTabs(options: TagListLayout.allCases, selection: $layout) { $0.label }
                    .listRowInsets(EdgeInsets(top: 0, leading: DS.Space.screen, bottom: 0, trailing: DS.Space.screen))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)

                if vm.isLoading {
                    ImasInlineLoading()
                        .listRowBackground(Color.clear)
                } else if filteredTags.isEmpty {
                    ImasEmptyState(
                        systemImage: nameFilter.isEmpty ? "tag" : "line.3.horizontal.decrease",
                        title: nameFilter.isEmpty ? String(localized: L10n.Tags.listEmptyTitle) : String(localized: L10n.Tags.listNoMatchTitle),
                        message: nameFilter.isEmpty ? nil : String(localized: L10n.Tags.listNoMatchMessage(query: nameFilter))
                    )
                    .listRowBackground(Color.clear)
                } else if layout == .byCategory {
                    // カテゴリごとに見出しを分ける。中は選んだ並び順のまま。順位は一覧のときだけ。
                    ForEach(filteredTags.groupedByCategory { songTagCategoryGroups(tags: $0) }) { group in
                        ImasListSection(group.label, count: "\(group.tags.count)") {
                            ForEach(group.tags) { tag in tagLink(tag, rank: nil) }
                        }
                    }
                } else {
                    ForEach(Array(filteredTags.enumerated()), id: \.element.id) { idx, tag in
                        // 人気ソート時は順位を出して「人気ランキング」として見せる。
                        tagLink(tag, rank: selectedSort == "popular" ? idx + 1 : nil)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(DS.bg)
            .navigationTitle(String(localized: L10n.Tags.listTitle))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: DS.sp3) {
                        ImasToolbarButton(systemImage: "text.book.closed", label: String(localized: L10n.Articles.glossaryTitle)) {
                            AppAnalytics.tap("tag_list.glossary")
                            showsGlossary = true
                        }
                        FilterBarButton(activeCount: activeFilterCount) {
                            showFilterSheet = true
                        }

                        // 未サインイン時は押しても汎用エラーになりログイン導線も出ないため、
                        // PollListView と同様にボタン自体を出し分ける。
                        if AuthService.shared.isSignedIn {
                            ImasToolbarButton(systemImage: "plus", label: String(localized: L10n.Tags.listCreate)) {
                                AppAnalytics.tap("tag_list.create")
                                showCreateSheet = true
                            }
                        }
                    }
                }
                ToolbarItem(placement: .topBarLeading) {
                    Picker(String(localized: L10n.Tags.listSort), selection: $selectedSort) {
                        ForEach(sortOptions, id: \.value) { opt in
                            Text(opt.label).tag(opt.value)
                        }
                    }
                    .pickerStyle(.menu)
                }
            }
            .navigationDestination(for: TagRoute.self) { route in
                switch route {
                case let .detail(id, name):
                    TagDetailView(tagId: id, tagName: name, navigate: { navPath.append($0) })
                }
            }
            // タグ詳細・記事のリンクの先 (曲・ほかのタグ・言葉) も同じスタックに積む (シートを重ねない)。
            .navigationDestination(for: DetailDestination.self) { dest in
                DetailContentView(destination: dest) { navPath.append($0) }
            }
            .sheet(isPresented: $showsGlossary) {
                DetailSheetView(destination: .glossaryIndex)
                    .environment(database)
            }
            .sheet(isPresented: $showCreateSheet) {
                TagCreateSheet(onCreated: { newTag in
                    vm.insertCreated(newTag)
                })
            }
            .sheet(isPresented: $showFilterSheet) {
                TagFilterSheet(
                    categories: categories,
                    sortOptions: sortOptions,
                    selectedCategory: $selectedCategory,
                    selectedSort: $selectedSort
                )
                .presentationDetents([.medium, .large])
                .onDisappear { vm.scheduleLoad(category: selectedCategory, sort: selectedSort, debounce: false) }
            }
            .task { await vm.load(category: selectedCategory, sort: selectedSort) }
            // タグは category / sort を変えるたびに読み直す。索引もそれに追随させる
            // (id 列を鍵にするので、件数が同じで中身だけ入れ替わっても組み直る)。
            .onChange(of: vm.tags.map(\.id), initial: true) { _, _ in
                catalog = TextSearchCatalog(fieldsPerItem: vm.tags.map { [$0.name, $0.description] })
            }
            .onChange(of: selectedCategory) { _, _ in vm.scheduleLoad(category: selectedCategory, sort: selectedSort, debounce: false) }
            .onChange(of: selectedSort) { _, _ in vm.scheduleLoad(category: selectedCategory, sort: selectedSort, debounce: false) }
            .trackScreen("tag_list")
        }
    }

    private func tagLink(_ tag: CommunityTag, rank: Int?) -> some View {
        NavigationLink(value: TagRoute.detail(id: tag.id, name: tag.name)) {
            TagRowView(tag: tag, rank: rank)
        }
        .listRowBackground(DS.surface)
        .listRowSeparatorTint(DS.sep)
    }
}

struct TagRowView: View {
    let tag: CommunityTag
    /// 人気ランキングでの順位 (1始まり)。nil の時は順位を出さない。
    var rank: Int? = nil

    var body: some View {
        HStack(spacing: DS.Space.gapTight) {
            if let rank {
                ImasRankBadge(rank: rank)
            }
            ImasRow(
                title: tag.name,
                subtitle: tag.description.flatMap { $0.isEmpty ? nil : String($0.prefix(40)) },
                // 色の無いタグでも幅は空けて、タグ名の頭を全行でそろえる。
                leading: .custom(AnyView(Group {
                    if let color = tag.color { ImasSwatch(hex: color.rawValue, size: .small) } else { Color.clear }
                }.frame(width: 16)), width: 16),
                trailing: .custom(AnyView(
                    HStack(spacing: DS.Space.gapTight) {
                        // 生値 (mood 等) ではなく語彙の言葉で出す。語彙に無い値はそのまま。
                        if let cat = tag.category {
                            ImasBadge(text: TagCategoryOptions.label(for: cat.rawValue, in: .song), kind: .neutral)
                        }
                        if let uses = tag.totalUses, uses > 0 {
                            Text(String(localized: L10n.Tags.listUses(count: uses))).imasText(.meta)
                        }
                    }
                )),
                density: .compact,
                titleAccessibilityLabel: String(localized: L10n.Tags.listRowA11y(name: tag.name))
            )
        }
    }
}
