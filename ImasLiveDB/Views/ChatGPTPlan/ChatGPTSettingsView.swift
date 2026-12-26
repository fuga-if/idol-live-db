import SwiftUI

/// 設定の「ChatGPT」の行。状態を出して、案内の画面へ進む。
struct ChatGPTSettingsRow: View {
    private var session: ChatGPTPlanSession { .shared }

    var body: some View {
        NavigationLink {
            ChatGPTSettingsView()
        } label: {
            ImasNavRow(
                title: session.isSignedIn ? (session.registration?.email ?? "ChatGPT") : String(localized: L10n.Assistant.connectTitle),
                subtitle: session.isSignedIn
                    ? String(localized: L10n.Assistant.connectRowOn)
                    : String(localized: L10n.Assistant.connectRowOff),
                systemImage: "text.magnifyingglass",
                value: session.isSignedIn ? String(localized: L10n.Assistant.connectConnected) : nil,
                showsChevron: false
            )
        }
    }
}

/// ChatGPT 連携の案内と状態。
///
/// 推論は利用者の ChatGPT プランで回る (このアプリからの請求は無い)。使えるのは
/// ChatGPT Plus / Pro のアカウントだけで、プラン外は推論時に ChatGPT 側で弾かれる。
struct ChatGPTSettingsView: View {
    private var session: ChatGPTPlanSession { .shared }

    @State private var errorMessage: String?
    @State private var signOutNote: String?
    @State private var confirmSignOut = false
    @State private var searchQuery: NaturalSearchQuery?
    @State private var assistantOrder: AssistantOrder?
    /// タブバーの並び (設定の「タブバー」と同じ保存先)。
    @AppStorage(TabBarSettings.storageKey) private var tabBarOrder: String = ""
    @State private var offersChatTab = false

    /// チャットをタブバーにどう入れられるか (入れ替えられる枠・空きの有無はコアが決める)。
    private var chatTab: ChatTabOffer {
        chatTabOffer(lyricsAvailable: LyricsFeature.isAvailable, tabKeys: TabBarSettings.keys(tabBarOrder))
    }

    private func putChatInTabBar(replacing key: String?) {
        AppAnalytics.tap(key == nil ? "assistant.tab_add" : "assistant.tab_replace")
        tabBarOrder = tabBarKeysWithChat(lyricsAvailable: LyricsFeature.isAvailable,
                                         tabKeys: TabBarSettings.keys(tabBarOrder), replaceKey: key)
            .joined(separator: ",")
    }

    private static let usageURL = URL(string: "https://chatgpt.com/#settings")!

    var body: some View {
        List {
            if session.isSignedIn {
                connectedSections
            } else {
                setupSections
            }
        }
        .listStyle(.insetGrouped)
        .imasForm()
        .navigationTitle("ChatGPT")
        .navigationBarTitleDisplayMode(.inline)
        .imasErrorAlert(String(localized: L10n.Assistant.connectFailed), message: $errorMessage)
        .sheet(item: $searchQuery) { NaturalSearchSheet(initialQuery: $0.text) }
        .sheet(item: $assistantOrder) { AssistantSheet(initialOrder: $0.text) }
        .task { try? await session.loadModelsIfNeeded() }
        // つないだら 1 回、チャットをタブバーに入れるかを訊く (勝手には入れ替えない)。
        .onChange(of: session.canUsePlan) { old, new in
            if !old, new, !chatTab.alreadyIn { offersChatTab = true }
        }
        .confirmationDialog(String(localized: L10n.Assistant.tabConfirmTitle), isPresented: $offersChatTab, titleVisibility: .visible) {
            if chatTab.hasRoom {
                Button(String(localized: L10n.Assistant.tabAddEmpty)) { putChatInTabBar(replacing: nil) }
            }
            ForEach(chatTab.replaceable, id: \.analyticsKey) { item in
                Button(String(localized: L10n.Assistant.tabReplace(tab: item.destination.label))) { putChatInTabBar(replacing: item.analyticsKey) }
            }
            Button(String(localized: L10n.Assistant.tabSkip), role: .cancel) {}
        } message: {
            Text(String(localized: L10n.Assistant.tabConfirmMessage))
        }
        .trackScreen("chatgpt_settings")
    }

    // MARK: - 連携中

    @ViewBuilder
    private var connectedSections: some View {
        ImasListSection("ChatGPT", footer: signOutNote) {
            ImasRow(
                title: session.registration?.email ?? String(localized: L10n.Assistant.connectAccount),
                subtitle: session.canUsePlan ? String(localized: L10n.Assistant.connectConnected) : String(localized: L10n.Assistant.connectPlanDenied),
                leading: .icon(session.canUsePlan ? "checkmark.seal.fill" : "exclamationmark.triangle.fill", tone: .solid),
                titleRole: .rowLabel
            )
            if !session.canUsePlan {
                ImasActionRow(title: String(localized: L10n.Assistant.connectAllowPlan), systemImage: "checkmark.seal",
                              isLoading: session.isSigningIn) {
                    startSignIn(.enablePlan)
                }
            } else if session.models.count > 1 {
                ImasMenuRow(title: String(localized: L10n.Assistant.connectModel), systemImage: "cpu",
                            options: session.models.map(\.slug),
                            selection: modelSelection) { slug in
                    session.models.first { $0.slug == slug }?.label ?? slug
                }
            }
        }
        if session.canUsePlan {
            ImasListSection(String(localized: L10n.Assistant.searchTitle), footer: String(localized: L10n.Assistant.searchFooter)) {
                ForEach(naturalSearchExamples(), id: \.self) { example in
                    Button {
                        AppAnalytics.tap("natural_search.example")
                        searchQuery = NaturalSearchQuery(text: example)
                    } label: {
                        ImasNavRow(title: example, systemImage: "text.magnifyingglass", iconTone: .neutral)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        if session.canUsePlan {
            ImasListSection(String(localized: L10n.Nav.destinationChat), footer: String(localized: L10n.Assistant.chatFooter)) {
                Button {
                    AppAnalytics.tap("assistant.open")
                    assistantOrder = AssistantOrder(text: "")
                } label: {
                    ImasNavRow(title: String(localized: L10n.Assistant.chatOpen), systemImage: "bubble.left.and.text.bubble.right", iconTone: .neutral)
                }
                .buttonStyle(.plain)
                if !chatTab.alreadyIn {
                    ImasActionRow(title: String(localized: L10n.Assistant.tabAdd), systemImage: "dock.rectangle") {
                        offersChatTab = true
                    }
                }
            }
        }
        ImasListSection(footer: String(localized: L10n.Assistant.connectUsageFooter)) {
            Link(destination: Self.usageURL) {
                ImasNavRow(title: String(localized: L10n.Assistant.connectOpenSettings), systemImage: "arrow.up.right.square", showsChevron: false)
            }
            ImasActionRow(title: String(localized: L10n.Assistant.connectDisconnect), systemImage: "rectangle.portrait.and.arrow.right", kind: .destructive) {
                confirmSignOut = true
            }
        }
        .confirmationDialog(String(localized: L10n.Assistant.connectDisconnectConfirm), isPresented: $confirmSignOut, titleVisibility: .visible) {
            Button(String(localized: L10n.Assistant.connectDisconnectAction), role: .destructive) {
                Task {
                    let revoked = await session.signOut()
                    signOutNote = revoked ? nil : String(localized: L10n.Assistant.connectRevokeUnknown)
                }
            }
            Button(String(localized: L10n.Assistant.stop), role: .cancel) {}
        }
    }

    private var modelSelection: Binding<String> {
        Binding(
            get: {
                naturalSearchPickModel(available: session.models.map(\.slug), saved: session.savedModel) ?? ""
            },
            set: { session.savedModel = $0 }
        )
    }

    // MARK: - つなぐ

    @ViewBuilder
    private var setupSections: some View {
        ImasListSection {
            Text(String(localized: L10n.Assistant.connectLead))
                .imasText(.body)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, DS.Space.gapTight)
        }
        ImasListSection(String(localized: L10n.Assistant.connectSection), footer: String(localized: L10n.Assistant.connectSectionFooter)) {
            ImasPointList(points: [
                .init("waveform", String(localized: L10n.Assistant.connectPointDj)),
                .init("person.crop.circle.badge.checkmark", String(localized: L10n.Assistant.connectPointPlan)),
                .init("yensign.circle", String(localized: L10n.Assistant.connectPointPrice)),
                .init("lock", String(localized: L10n.Assistant.connectPointPrivacy)),
            ])
            .padding(.vertical, DS.Space.gapTight)
            ImasButton(title: String(localized: L10n.Assistant.connectSignIn), systemImage: "person.crop.circle.badge.checkmark",
                       role: .primary, size: .large, fillsWidth: true, isLoading: session.isSigningIn) {
                startSignIn(.signIn)
            }
            .padding(.vertical, DS.Space.gapTight)
            if session.isSigningIn {
                ImasActionRow(title: String(localized: L10n.Assistant.connectCancelSignIn), systemImage: "xmark") { session.cancelSignIn() }
            } else if session.registration != nil {
                ImasActionRow(title: String(localized: L10n.Assistant.connectOtherAccount), systemImage: "person.2") { startSignIn(.newAccount) }
            }
        }
    }

    // MARK: - 処理

    private func startSignIn(_ intent: ChatGptSignInIntent) {
        errorMessage = nil
        signOutNote = nil
        AppAnalytics.tap("chatgpt.sign_in")
        Task {
            do {
                try await session.signIn(intent: intent)
                try? await session.loadModelsIfNeeded()
            } catch LoopbackCallbackServer.ServerError.cancelled {
                // 自分でやめた。何も出さない。
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
