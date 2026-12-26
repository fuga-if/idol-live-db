import SwiftUI

/// 編集の協力者に Discord のロールを渡す行 (「自分」の画面のアカウント)。セッションで本人を確かめるので
/// ログイン中だけ置く (未ログインで押しても 401 になるだけ)。
struct DiscordRoleRow: View {
    @State private var isLinking = false
    @State private var errorMessage: String?
    @Environment(\.openURL) private var openURL

    var body: some View {
        Button {
            Task { await openDiscordLink() }
        } label: {
            ImasNavRow(title: isLinking ? String(localized: L10n.Produce.discordLinking) : String(localized: L10n.Produce.discordLink),
                       subtitle: String(localized: L10n.Produce.discordLinkDetail), showsChevron: false)
        }
        .buttonStyle(.imasRow)
        .disabled(isLinking)
        .imasErrorAlert(String(localized: L10n.Produce.discordLinkFailed), message: $errorMessage)
    }

    /// Worker から 1 回限りの Discord 認可 URL をもらってブラウザで開く。
    /// ロール付与の結果は Worker のページが出すので、ここは開くところまで。
    private func openDiscordLink() async {
        guard !isLinking else { return }
        AppAnalytics.tap("my_page.discord_link")
        isLinking = true
        defer { isLinking = false }
        do {
            openURL(try await DiscordLinkService.authorizeURL())
        } catch {
            errorMessage = DiscordLinkService.errorMessage(for: error)
        }
    }
}

/// 入口の「しらべる」(統計・年表・用語辞典・コールガイド・歌詞の投稿状況・タグ・編集の動き)。横メニューの「しらべる」。
struct ResearchShortcutGroup: View {
    var seed: String?
    /// 年表を開くブランド (担当のブランド)。
    var timelineBrandId: String?
    /// 用語辞典 (詳細シートで開く)。
    let onGlossary: () -> Void

    var body: some View {
        ImasShortcutGroup(String(localized: L10n.Produce.explore)) {
            NavigationLink { StatsView() } label: {
                ImasShortcutTile(systemImage: "chart.bar.xaxis", label: String(localized: L10n.Produce.exploreStats), seed: seed)
            }
            NavigationLink { BrandTimelineView(initialBrandId: timelineBrandId) } label: {
                ImasShortcutTile(systemImage: "calendar.day.timeline.left", label: String(localized: L10n.Produce.exploreTimeline), seed: seed)
            }
            Button {
                AppAnalytics.tap("produce.glossary")
                onGlossary()
            } label: {
                ImasShortcutTile(systemImage: "text.book.closed", label: String(localized: L10n.Produce.exploreGlossary), seed: seed)
            }
            // 歌詞タブと同じ根拠 (JASRAC 許諾) で出し分ける。歌詞が出ないビルドでは
            // コールガイドを書く場所そのものが無いので、入口も出さない。
            if LyricsFeature.isAvailable {
                NavigationLink { CallGuideDashboardView() } label: {
                    ImasShortcutTile(systemImage: "hands.clap", label: String(localized: L10n.Produce.exploreCallGuide), seed: seed)
                }
            }
            if LyricsFeature.acceptsSubmissions {
                NavigationLink { LyricCoverageView() } label: {
                    ImasShortcutTile(systemImage: "text.quote", label: String(localized: L10n.Produce.exploreLyricCoverage), seed: seed)
                }
            }
            NavigationLink { TagActivityView() } label: {
                ImasShortcutTile(systemImage: "number", label: String(localized: L10n.Produce.exploreTags), seed: seed)
            }
            NavigationLink { RecentEditsView() } label: {
                ImasShortcutTile(systemImage: "person.2", label: String(localized: L10n.Produce.exploreEdits), seed: seed)
            }
        }
    }
}
