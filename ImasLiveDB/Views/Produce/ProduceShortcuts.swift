import SwiftUI

/// 入口の「みんな」(お題・ノート・タグ・編集の動き・Discord のロール)。プロデュースと横メニューの「みんな」で同じもの。
struct CommunityShortcutGroup: View {
    var seed: String?

    @State private var isLinkingDiscord = false
    @State private var discordErrorMessage: String?
    @Environment(\.openURL) private var openURL

    var body: some View {
        ImasShortcutGroup("みんな") {
            // お題の一覧は値ベース (PollRoute.list) で積む。クロージャで PollListView() を積むと、
            // 中の値ベースの NavigationLink(value: PollRoute.detail) と混ざって、詳細を開いた
            // そばから一覧へ戻される。PollRoute の行き先は載せる側のスタックが登録する。
            NavigationLink(value: PollRoute.list) {
                ImasShortcutTile(systemImage: "chart.bar.doc.horizontal", label: "お題", seed: seed)
            }
            NavigationLink { NotesView() } label: {
                ImasShortcutTile(systemImage: "pencil.line", label: "ノート", seed: seed)
            }
            NavigationLink { TagActivityView() } label: {
                ImasShortcutTile(systemImage: "number", label: "タグ", seed: seed)
            }
            NavigationLink { RecentEditsView() } label: {
                ImasShortcutTile(systemImage: "person.2", label: "編集の動き", seed: seed)
            }
            // 編集の協力者に Discord のロールを渡す入口。セッションで本人を確かめるので
            // ログイン中だけ出す (未ログインで押しても 401 になるだけ)。
            if AuthService.shared.isSignedIn {
                Button {
                    Task { await openDiscordLink() }
                } label: {
                    ImasShortcutTile(systemImage: "rosette", label: "Discord のロールを受け取る",
                                     seed: seed, isLoading: isLinkingDiscord)
                }
            }
        }
        .imasErrorAlert("Discord と連携できませんでした", message: $discordErrorMessage)
    }

    /// Worker から 1 回限りの Discord 認可 URL をもらってブラウザで開く。
    /// ロール付与の結果は Worker のページが出すので、ここは開くところまで。
    private func openDiscordLink() async {
        guard !isLinkingDiscord else { return }
        AppAnalytics.tap("produce_tab.discord_link")
        isLinkingDiscord = true
        defer { isLinkingDiscord = false }
        do {
            openURL(try await DiscordLinkService.authorizeURL())
        } catch {
            discordErrorMessage = DiscordLinkService.errorMessage(for: error)
        }
    }
}

/// 入口の「しらべる」(統計・年表・用語辞典・コールガイド・歌詞の投稿状況)。プロデュースと横メニューの「しらべる」で同じもの。
struct ResearchShortcutGroup: View {
    var seed: String?
    /// 年表を開くブランド (担当のブランド)。
    var timelineBrandId: String?
    /// 用語辞典 (詳細シートで開く)。
    let onGlossary: () -> Void

    var body: some View {
        ImasShortcutGroup("しらべる") {
            NavigationLink { StatsView() } label: {
                ImasShortcutTile(systemImage: "chart.bar.xaxis", label: "統計", seed: seed)
            }
            NavigationLink { BrandTimelineView(initialBrandId: timelineBrandId) } label: {
                ImasShortcutTile(systemImage: "calendar.day.timeline.left", label: "年表", seed: seed)
            }
            Button {
                AppAnalytics.tap("produce.glossary")
                onGlossary()
            } label: {
                ImasShortcutTile(systemImage: "text.book.closed", label: "用語辞典", seed: seed)
            }
            // 歌詞タブと同じ根拠 (JASRAC 許諾) で出し分ける。歌詞が出ないビルドでは
            // コールガイドを書く場所そのものが無いので、入口も出さない。
            if LyricsFeature.isAvailable {
                NavigationLink { CallGuideDashboardView() } label: {
                    ImasShortcutTile(systemImage: "hands.clap", label: "コールガイド", seed: seed)
                }
            }
            if LyricsFeature.acceptsSubmissions {
                NavigationLink { LyricCoverageView() } label: {
                    ImasShortcutTile(systemImage: "text.quote", label: "歌詞の投稿状況", seed: seed)
                }
            }
        }
    }
}
