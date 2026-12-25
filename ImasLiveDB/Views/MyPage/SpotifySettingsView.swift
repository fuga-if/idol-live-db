import SwiftUI
import UIKit

/// 設定の「Spotify」の行。状態を出して、案内の画面へ進む。
struct SpotifySettingsRow: View {
    private var spotify: SpotifyService { .shared }

    var body: some View {
        NavigationLink {
            SpotifySettingsView()
        } label: {
            ImasNavRow(
                title: spotify.isConnected ? (spotify.accountName ?? "Spotify") : String(localized: L10n.Mypage.spotifyConnect),
                subtitle: spotify.isConnected
                    ? String(localized: L10n.Mypage.spotifyConnectedNote)
                    : String(localized: L10n.Mypage.spotifyConnectNote),
                systemImage: "music.note.list",
                value: spotify.isConnected ? String(localized: L10n.Mypage.spotifyConnected) : nil,
                showsChevron: false
            )
        }
    }
}

/// Spotify 連携の案内と状態。手順・貼る値・注意の文言はコア (`spotifySetupGuide`) が持つ。
///
/// 連携していなければ、上から順にやれば終わるように「アプリを作る手順 → Client ID → ログイン」と並べる。
/// 手順の中で要る操作 (アプリを作る画面を開く・Redirect URI を写す) はその手順の真下に置く。
struct SpotifySettingsView: View {
    private var spotify: SpotifyService { .shared }
    private let guide = spotifySetupGuide(platform: .ios)

    @Environment(\.openURL) private var openURL
    @State private var clientIdInput = SpotifyService.shared.clientId ?? ""
    @State private var errorMessage: String?
    @State private var confirmSignOut = false

    private var check: SpotifyClientIdCheck { spotifyCheckClientId(input: clientIdInput) }

    var body: some View {
        List {
            if spotify.isConnected {
                connectedSections
            } else {
                setupSections
            }
        }
        .listStyle(.insetGrouped)
        .imasForm()
        .navigationTitle("Spotify")
        .navigationBarTitleDisplayMode(.inline)
        .imasErrorAlert(String(localized: L10n.Mypage.spotifySignInFailed), message: $errorMessage)
        .task { await MusicKitService.shared.checkSubscriptionIfAuthorized() }
    }

    // MARK: - 連携中

    @ViewBuilder
    private var connectedSections: some View {
        ImasListSection("Spotify") {
            ImasRow(
                title: spotify.accountName ?? String(localized: L10n.Mypage.spotifyAccount),
                subtitle: String(localized: L10n.Mypage.spotifyConnected),
                leading: .icon("checkmark.seal.fill", tone: .solid),
                titleRole: .rowLabel
            )
            if let clientId = spotify.clientId {
                ImasValueRow(key: "Client ID", value: Self.masked(clientId), monospaced: true)
            }
        }
        playbackSection
        ImasListSection(String(localized: L10n.Mypage.spotifyFeatures)) {
            ImasPointList(points: [
                .init("music.note.list", String(localized: L10n.Mypage.spotifyFeatureSetlist)),
                .init("text.badge.plus", String(localized: L10n.Mypage.spotifyFeatureExport)),
                .init("play.fill", String(localized: L10n.Mypage.spotifyFeaturePlay)),
                .init("arrow.up.right.square", String(localized: L10n.Mypage.spotifyFeatureOpen)),
            ])
            .padding(.vertical, DS.Space.gapTight)
        }
        ImasListSection(footer: String(localized: L10n.Mypage.spotifyDisconnectNote)) {
            ImasActionRow(title: String(localized: L10n.Mypage.spotifyDisconnect), systemImage: "rectangle.portrait.and.arrow.right", kind: .destructive) {
                confirmSignOut = true
            }
        }
        .confirmationDialog(String(localized: L10n.Mypage.spotifyDisconnectTitle), isPresented: $confirmSignOut, titleVisibility: .visible) {
            Button(String(localized: L10n.Mypage.spotifyDisconnectConfirm), role: .destructive) { spotify.signOut() }
            Button(String(localized: L10n.Mypage.spotifyDisconnectForget), role: .destructive) {
                spotify.forgetClientId()
                clientIdInput = ""
            }
            Button(String(localized: L10n.Mypage.stop), role: .cancel) {}
        }
    }

    /// フル尺をどちらで鳴らすか。鳴らす許可の無いログイン (プレイリストだけの頃) なら、ログインし直しを促す。
    @ViewBuilder
    private var playbackSection: some View {
        if spotify.canControlPlayback {
            ImasListSection(String(localized: L10n.Mypage.spotifyFullPlayback), footer: String(localized: L10n.Mypage.spotifyFullPlaybackNote)) {
                ImasMenuRow(title: String(localized: L10n.Mypage.spotifyFullPlaybackService), systemImage: "play.fill",
                            options: fullPlaybackOptions().map(\.service),
                            selection: fullPlaybackSelection) { service in
                    fullPlaybackOptions().first { $0.service == service }?.label ?? ""
                }
            }
        } else {
            ImasListSection(String(localized: L10n.Mypage.spotifyFullPlayback)) {
                ImasNotice(kind: .info, title: String(localized: L10n.Mypage.spotifySignInAgainTitle),
                           message: String(localized: L10n.Mypage.spotifySignInAgainNote))
                    .padding(.vertical, DS.Space.gapTight)
                if let clientId = spotify.clientId {
                    ImasActionRow(title: String(localized: L10n.Mypage.spotifySignInAgain), systemImage: "person.crop.circle.badge.checkmark",
                                  isLoading: spotify.isSigningIn) {
                        Task {
                            do { try await spotify.signIn(clientId: clientId) } catch { errorMessage = error.localizedDescription }
                        }
                    }
                }
            }
        }
    }

    private var fullPlaybackSelection: Binding<FullPlaybackService> {
        Binding(
            get: { MusicKitService.shared.fullPlaybackService ?? spotify.fullPlaybackPreference ?? .spotify },
            set: { spotify.fullPlaybackPreference = $0 }
        )
    }

    // MARK: - 連携の手順

    @ViewBuilder
    private var setupSections: some View {
        ImasListSection {
            Text(guide.lead)
                .imasText(.body)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, DS.Space.gapTight)
        }
        ImasListSection(String(localized: L10n.Mypage.spotifyCreateApp)) {
            ImasStepList(steps: steps)
                .padding(.vertical, DS.Space.gap)
            NavigationLink {
                SpotifyHowToView()
            } label: {
                ImasNavRow(title: String(localized: L10n.Mypage.spotifyHowTo), subtitle: String(localized: L10n.Mypage.spotifyHowToNote),
                           systemImage: "photo.on.rectangle", showsChevron: false)
            }
        }
        ImasListSection("Client ID", footer: guide.notes.joined(separator: "\n")) {
            ImasTextFieldRow(title: "Client ID", text: $clientIdInput, prompt: String(localized: L10n.Mypage.spotifyClientIdPrompt), error: check.problem)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            ImasButton(title: String(localized: L10n.Mypage.spotifySignIn), systemImage: "person.crop.circle.badge.checkmark",
                       role: .primary, size: .large, fillsWidth: true, isLoading: spotify.isSigningIn) {
                signIn()
            }
            .disabled(check.normalized == nil)
            .padding(.vertical, DS.Space.gapTight)
        }
        ImasListSection(String(localized: L10n.Mypage.spotifyTrouble)) {
            VStack(alignment: .leading, spacing: DS.Space.gap) {
                ForEach(guide.troubleshooting, id: \.self) { ImasNote($0) }
            }
            .padding(.vertical, DS.Space.gapTight)
        }
    }

    private var steps: [ImasStepList.Step] {
        guide.steps.enumerated().map { index, step in
            if index == 0 {
                return .init(title: step.title, detail: step.detail) {
                    ImasButton(title: String(localized: L10n.Mypage.spotifyOpenCreateApp), systemImage: "safari", role: .secondary, size: .small) {
                        if let url = URL(string: guide.createAppUrl) { openURL(url) }
                    }
                }
            }
            guard !step.values.isEmpty else { return .init(title: step.title, detail: step.detail) }
            return .init(title: step.title, detail: step.detail) {
                VStack(alignment: .leading, spacing: DS.Space.gap) {
                    ForEach(step.values, id: \.label) { ImasCopyField(label: $0.label, value: $0.value) }
                }
            }
        }
    }

    private func signIn() {
        guard let clientId = check.normalized else { return }
        Task {
            do {
                try await spotify.signIn(clientId: clientId)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    /// 長い値は頭と尾だけ見せる (どのアプリの ID かが分かれば足りる)。
    private static func masked(_ id: String) -> String {
        guard id.count > 8 else { return id }
        return "\(id.prefix(4))…\(id.suffix(4))"
    }
}
