import SwiftUI
import StoreKit

struct AboutView: View {

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
    }

    private var buildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "—"
    }

    var body: some View {
        List {
            ImasListSection {
                VStack(spacing: DS.Space.gap) {
                    ImasIconTile(systemImage: "music.mic.circle.fill", size: .s56, tone: .solid)
                    Text("ImasLiveDB").imasText(.sectionTitle)
                    Text(String(localized: L10n.Help.aboutUnofficial)).imasText(.rowSubtitle)
                    Text("ver. \(appVersion) (\(buildNumber))").imasText(.meta)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, DS.Space.gapLoose)
            }

            ImasListSection(String(localized: L10n.Help.aboutDeveloper)) {
                ImasValueRow(key: String(localized: L10n.Help.aboutDeveloper), value: "fuga-if")
                Link(destination: URL(string: "https://github.com/fuga-if")!) {
                    ImasNavRow(title: String(localized: L10n.Help.aboutGithub), systemImage: "arrow.up.right.square")
                }
            }

            ImasListSection(footer: String(localized: L10n.Help.aboutDonateFooter)) {
                Link(destination: URL(string: "https://ko-fi.com/fugaapp")!) {
                    ImasNavRow(title: String(localized: L10n.Help.aboutDonate), systemImage: "heart.fill")
                }
            }

            ImasListSection(
                String(localized: L10n.Help.aboutData),
                footer: String(localized: L10n.Help.aboutDataFooter)
            ) {
                ossCredit(
                    name: "アイマスDB",
                    license: String(localized: L10n.Help.aboutSourceSongLive),
                    url: "https://imas-db.jp/"
                )
                ossCredit(
                    name: "music765plus",
                    license: String(localized: L10n.Help.aboutSourceSetlist),
                    url: "https://music765plus.com/"
                )
                ossCredit(
                    name: "im@sparql",
                    license: String(localized: L10n.Help.aboutSourceProfile),
                    url: "https://sparql.crssnky.xyz/imas/"
                )
                ossCredit(
                    name: "imas-palette",
                    license: String(localized: L10n.Help.aboutSourceColor),
                    url: "https://github.com/arrow2nd/imas-palette"
                )
            }

            ImasListSection(String(localized: L10n.Help.aboutLicense)) {
                // 許諾条件で掲示が要る。歌詞タブを畳んでも消さないこと
                // (許諾期間中は掲載し続けるのが条件)。
                JASRACLicenseNotice(placement: .about)
                ossCredit(name: "GRDB.swift", license: "MIT License", url: "https://github.com/groue/GRDB.swift")
                ossCredit(name: "Nuke", license: "MIT License", url: "https://github.com/kean/Nuke")
                ossCredit(name: "Spotify iOS SDK", license: "Spotify Developer Terms", url: "https://github.com/spotify/ios-sdk")
                ossCredit(name: String(localized: L10n.Help.aboutBundledLibrary), license: "MIT License", url: "https://github.com/gabriel/MPMessagePack")
                // P名刺の名前の書体 (同梱。一覧はコア)。
                ForEach(cardNameFonts(), id: \.key) { font in
                    ossCredit(name: String(localized: L10n.Help.aboutCardFont(font: font.familyName)), license: font.license, url: font.sourceUrl)
                }
                ossCredit(name: String(localized: L10n.Help.aboutShareFont(font: "LINE Seed JP")),
                          license: "SIL Open Font License 1.1", url: "https://seed.line.me/index_jp.html")
            }

            ImasListSection(
                String(localized: L10n.Help.aboutAppInfo),
                footer: String(localized: L10n.Help.aboutFooter)
            ) {
                NavigationLink {
                    PrivacyPolicyView()
                } label: {
                    ImasNavRow(title: String(localized: L10n.Help.aboutPrivacy), showsChevron: false)
                }
                NavigationLink {
                    TermsOfServiceView()
                } label: {
                    ImasNavRow(title: String(localized: L10n.Help.aboutTerms), showsChevron: false)
                }
                NavigationLink {
                    SupportView()
                } label: {
                    ImasNavRow(title: String(localized: L10n.Help.supportTitle), showsChevron: false)
                }
                // ⚠️ ここで requestReview() を呼ばないこと。OS の都合 (年3回の上限等) で
                //    無視されることがあり、押しても何も起きないボタンになる。
                //    自分から評価しに来た人には App Store の投稿画面を直接開く。
                //    requestReview() は「こちらから声を掛ける」側 (ContentView) の担当。
                if let url = ReviewPrompt.writeReviewURL {
                    Link(destination: url) {
                        ImasNavRow(title: String(localized: L10n.Help.aboutRate), systemImage: "star.fill")
                    }
                    .simultaneousGesture(TapGesture().onEnded {
                        AppAnalytics.tap("about.rate_app")
                    })
                }
            }
        }
        .imasForm()
        .navigationTitle(String(localized: L10n.Help.aboutTitle))
        .navigationBarTitleDisplayMode(.inline)
        .trackScreen("about")
    }

    private func ossCredit(name: String, license: String, url: String) -> some View {
        Link(destination: URL(string: url)!) {
            ImasNavRow(title: name, subtitle: license)
        }
    }
}
