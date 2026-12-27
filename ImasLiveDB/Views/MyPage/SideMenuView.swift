import SwiftUI

/// 横メニューの開閉と、メニューから開く行き先 (アプリのルートが見て出す)。
@MainActor
@Observable
final class SideMenuState {
    static let shared = SideMenuState()
    var isOpen = false
    var destination: SideMenuDestination?

    func open() {
        AppAnalytics.tap("side_menu.open")
        isOpen = true
    }

    /// メニューを閉じてから行き先を出す (閉じる動きとシートが重ならないよう少し待つ)。
    func go(_ dest: SideMenuDestination) {
        isOpen = false
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(220))
            destination = dest
        }
    }
}

/// 横メニューから開く画面。
enum SideMenuDestination: String, Identifiable {
    case me, settings, oshi, notes, producerCard, gacha, help, login
    case polls, play, records, research
    var id: String { rawValue }
}

/// 横メニューの中身。上に自分 (押すと「自分」の画面)、真ん中に自分の入口、いちばん下に設定・使い方・ログイン/ログアウト。
struct SideMenuView: View {
    @State private var state = SideMenuState.shared
    @State private var showLogoutConfirm = false
    @State private var records = MyRecordsModel.shared
    @State private var gacha = GachaStore.shared
    private var auth: AuthService { AuthService.shared }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if auth.isSignedIn {
                ImasSideMenuHeader(
                    monogram: auth.avatarMonogram, imageURL: auth.avatarURL,
                    title: auth.userName ?? String(localized: L10n.Mypage.accountNoName),
                    subtitle: auth.writerHandle.map { "@\($0)" }
                ) { state.go(.me) }
            } else {
                ImasSideMenuHeader(
                    monogram: nil, title: String(localized: L10n.Mypage.accountSignedOut),
                    subtitle: String(localized: L10n.Mypage.accountSignedOutNote)
                ) { state.go(.login) }
            }
            ScrollView {
                VStack(spacing: 0) {
                    item(String(localized: L10n.Mypage.oshiTitle), "heart", .oshi, count: records.pickCount)
                    item(String(localized: L10n.Mypage.menuCard), "person.text.rectangle", .producerCard)
                    gachaItem
                    ImasRowDivider(inset: DS.Space.rowH)
                    // お題とブログは 1 行で直に開く。区分 (遊ぶ・記録・しらべる) は押すとその区分の一覧の画面 (タブとは別)。
                    item(String(localized: L10n.Mypage.menuPolls), "chart.bar.doc.horizontal", .polls)
                    item(String(localized: L10n.Mypage.menuNotes), "pencil.line", .notes)
                    item(String(localized: L10n.Mypage.menuPlay), "gamecontroller", .play)
                    item(String(localized: L10n.Mypage.menuRecords), "chart.bar.fill", .records, count: records.attendedCount, countLabel: String(localized: L10n.Mypage.menuAttended))
                    item(String(localized: L10n.Mypage.menuResearch), "magnifyingglass", .research)
                }
                .padding(.vertical, DS.Space.gap)
            }
            ImasRowDivider()
            VStack(spacing: 0) {
                item(String(localized: L10n.Mypage.settings), "gearshape", .settings)
                item(String(localized: L10n.Mypage.howToTitle), "questionmark.circle", .help)
                if auth.isSignedIn {
                    Button {
                        showLogoutConfirm = true
                    } label: {
                        ImasNavRow(title: String(localized: L10n.Mypage.accountLogout), systemImage: "rectangle.portrait.and.arrow.right", showsChevron: false)
                    }
                    .buttonStyle(.imasRow)
                } else {
                    item(String(localized: L10n.Common.actionLogin), "person.badge.key", .login)
                }
            }
            .padding(.vertical, DS.Space.gap)
        }
        .task(id: state.isOpen) { if state.isOpen { await records.loadLocal(); await gacha.refreshEntry() } }
        .imasConfirmDestructive(String(localized: L10n.Mypage.accountLogoutConfirm), isPresented: $showLogoutConfirm, actionTitle: String(localized: L10n.Mypage.accountLogout)) {
            AppAnalytics.tap("side_menu.logout")
            auth.signOut()
        }
    }

    /// 称号ガチャ。今日の無料が残っていれば右にそう書き、使った後は持っている pt。
    private var gachaItem: some View {
        Button {
            AppAnalytics.tap("side_menu.gacha")
            state.go(.gacha)
        } label: {
            if gacha.dailyFree {
                ImasNavRow(title: String(localized: L10n.Gacha.title), systemImage: "ticket",
                           value: String(localized: L10n.Gacha.entryFree), valueColor: DS.stamp, showsChevron: false)
            } else {
                ImasNavRow(title: String(localized: L10n.Gacha.title), systemImage: "ticket",
                           value: gacha.points.map { "\($0.balance)pt" }, showsChevron: false)
            }
        }
        .buttonStyle(.imasRow)
    }

    /// 行。右に数を薄く添える (0 なら出さない)。
    private func item(_ title: String, _ symbol: String, _ dest: SideMenuDestination,
                      count: Int = 0, countLabel: String? = nil) -> some View {
        Button {
            AppAnalytics.tap("side_menu.\(dest.rawValue)")
            state.go(dest)
        } label: {
            ImasNavRow(title: title, systemImage: symbol,
                       value: count > 0 ? [countLabel, "\(count)"].compactMap { $0 }.joined(separator: " ") : nil,
                       showsChevron: false)
        }
        .buttonStyle(.imasRow)
    }
}

/// 横メニューから開く画面 (シート)。自前のナビゲーションを持たない画面は包んで「閉じる」を付ける。
struct SideMenuDestinationScreen: View {
    let destination: SideMenuDestination
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        switch destination {
        case .me: MyPageView(scope: .me)
        case .settings: MyPageView(scope: .settings)
        case .help: HelpView()
        case .login: LoginToEditSheet()
        // ログイン中は自分のブログから、未ログインはみんなのブログから。
        case .notes: wrapped { NotesView(initialTab: AuthService.shared.isSignedIn ? 1 : 0) }
        case .producerCard: wrapped { MyProducerCardView() }
        case .gacha: NavigationStack { GachaView(onClose: { dismiss() }) }
        case .oshi: MyOshiView()
        case .polls: PollsHubView()
        case .play: PlayHubView()
        case .records: RecordsHubView()
        case .research: ResearchHubView()
        }
    }

    private func wrapped<V: View>(@ViewBuilder _ content: () -> V) -> some View {
        NavigationStack {
            content().imasSheetToolbar(.read(onClose: { dismiss() }))
        }
    }
}

/// タブのルート画面の左上に置く自分のアイコン。押すと横メニュー。
struct MeToolbarButton: View {
    private var auth: AuthService { AuthService.shared }

    var body: some View {
        Button {
            SideMenuState.shared.open()
        } label: {
            ImasMeAvatar(monogram: auth.avatarMonogram, imageURL: auth.avatarURL, size: 30)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(auth.isSignedIn
            ? String(localized: L10n.Mypage.menuSignedInA11y(name: auth.userName ?? String(localized: L10n.Mypage.menuNoName)))
            : String(localized: L10n.Mypage.menuA11y))
    }
}

extension View {
    /// タブのルート画面: 左上に自分のアイコン、左端から右へ払うと横メニュー。
    func sideMenuRoot() -> some View {
        self
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { MeToolbarButton() }
            }
            .imasSideMenuEdge { SideMenuState.shared.open() }
    }

    /// タブのルートのときだけ `sideMenuRoot()` を付ける。
    @ViewBuilder
    func sideMenuRoot(_ enabled: Bool) -> some View {
        if enabled { sideMenuRoot() } else { self }
    }
}
