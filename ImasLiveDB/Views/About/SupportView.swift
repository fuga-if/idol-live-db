import SwiftUI

struct SupportView: View {
    @Environment(\.openURL) private var openURL

    private let githubIssueURL = URL(string: "https://github.com/fuga-if/imas-live-privacy/issues/new")!

    private let faqs: [(q: String, a: String)] = [
        (String(localized: L10n.Help.supportDataQuestion),
         String(localized: L10n.Help.supportDataAnswer)),
        (String(localized: L10n.Help.supportArtworkQuestion),
         String(localized: L10n.Help.supportArtworkAnswer)),
        (String(localized: L10n.Help.supportSyncQuestion),
         String(localized: L10n.Help.supportSyncAnswer)),
        (String(localized: L10n.Help.supportScannerQuestion),
         String(localized: L10n.Help.supportScannerAnswer)),
        (String(localized: L10n.Help.supportOfficialQuestion),
         String(localized: L10n.Help.supportOfficialAnswer)),
    ]

    var body: some View {
        List {
            ImasListSection(String(localized: L10n.Help.supportFeedback)) {
                ImasActionRow(title: String(localized: L10n.Help.supportReport), systemImage: "arrow.up.right.square") {
                    AppAnalytics.tap("support.github_issue")
                    openURL(githubIssueURL)
                }
            }

            ImasListSection(String(localized: L10n.Help.supportFaq)) {
                ImasProse(blocks: faqs.flatMap { [.heading("Q. \($0.q)"), .paragraph("A. \($0.a)")] })
                    .padding(.horizontal, DS.Space.rowH)
                    .padding(.vertical, DS.Space.rowV)
            }
        }
        .imasForm()
        .navigationTitle(String(localized: L10n.Help.supportTitle))
        .navigationBarTitleDisplayMode(.inline)
        .trackScreen("support")
    }
}
