import SwiftUI

/// 下のタブバーの並び (ユーザーが選ぶ)。保存は行き先の計測キーをカンマで繋いだ文字列。
/// 整え方 (プロデュースは必ず載る・上限・出せない行き先を落とす) はコアが決める。
enum TabBarSettings {
    static let storageKey = "tab_bar_order"

    /// ChatGPT とつないでいるか。つないでいる人にだけチャットを出す (出し方はコアが決める)。
    @MainActor static var chatConnected: Bool { ChatGPTPlanSession.shared.canUsePlan }

    static func keys(_ raw: String) -> [String] {
        raw.split(separator: ",").map(String.init)
    }

    /// 行き先を見出しごとに。先頭 (見出しなし) がタブバー、タブから外した主な画面は「そのほか」。
    @MainActor static func sections(_ raw: String) -> [NavSection] {
        appNavigationSectionsWithTabs(lyricsAvailable: LyricsFeature.isAvailable, chatConnected: chatConnected, tabKeys: keys(raw))
    }

    /// 整えた並び (保存する値)。
    @MainActor static func normalized(_ keys: [String]) -> [String] {
        normalizeTabBarKeys(lyricsAvailable: LyricsFeature.isAvailable, chatConnected: chatConnected, tabKeys: keys)
    }
}

extension AppDestination: Identifiable {
    public var id: String { analyticsKey }
}

/// 設定の「タブバー」。載せる画面を選び、並べ替える。
struct TabBarSettingsView: View {
    @AppStorage(TabBarSettings.storageKey) private var raw: String = ""

    private var tabs: [String] { TabBarSettings.normalized(TabBarSettings.keys(raw)) }
    private var choices: [NavItem] {
        tabBarChoices(lyricsAvailable: LyricsFeature.isAvailable, chatConnected: TabBarSettings.chatConnected)
    }
    private var maxCount: Int { Int(maxTabBarCount()) }

    private func item(_ key: String) -> NavItem? { choices.first { $0.analyticsKey == key } }

    private func save(_ keys: [String]) {
        raw = TabBarSettings.normalized(keys).joined(separator: ",")
    }

    var body: some View {
        List {
            ImasListSection(String(localized: L10n.AppShell.tabBarTitle), count: "\(tabs.count) / \(maxCount)",
                            footer: String(localized: L10n.AppShell.tabBarFooter)) {
                ForEach(tabs, id: \.self) { key in
                    if let item = item(key) {
                        ImasRow(title: item.label,
                                leading: .icon(item.destination.systemImage, tone: .neutral),
                                density: .compact)
                            .deleteDisabled(item.destination == .produce)
                    }
                }
                .onMove { from, to in
                    var next = tabs
                    next.move(fromOffsets: from, toOffset: to)
                    save(next)
                }
                .onDelete { offsets in
                    var next = tabs
                    next.remove(atOffsets: offsets)
                    save(next)
                }
            }

            let rest = choices.filter { !tabs.contains($0.analyticsKey) }
            if !rest.isEmpty {
                ImasListSection(String(localized: L10n.AppShell.tabBarAddable),
                                footer: tabs.count >= maxCount ? String(localized: L10n.AppShell.tabBarFull(max: maxCount)) : nil) {
                    ForEach(rest, id: \.analyticsKey) { item in
                        Button {
                            save(tabs + [item.analyticsKey])
                        } label: {
                            ImasRow(title: item.label,
                                    leading: .icon(item.destination.systemImage, tone: .neutral),
                                    trailing: .value(String(localized: L10n.AppShell.tabBarAdd)),
                                    density: .compact)
                        }
                        .buttonStyle(.plain)
                        .disabled(tabs.count >= maxCount)
                        .opacity(tabs.count >= maxCount ? 0.45 : 1)
                        .accessibilityLabel(String(localized: L10n.AppShell.tabBarAddA11y(name: item.label)))
                    }
                }
            }

            ImasListSection {
                ImasActionRow(title: String(localized: L10n.AppShell.tabBarReset), systemImage: "arrow.counterclockwise") { raw = "" }
            }
        }
        .environment(\.editMode, .constant(.active))
        .scrollContentBackground(.hidden)
        .background(DS.bg)
        .navigationTitle(String(localized: L10n.AppShell.tabBarTitle))
        .navigationBarTitleDisplayMode(.inline)
    }
}
