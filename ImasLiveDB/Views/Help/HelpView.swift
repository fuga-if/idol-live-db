import SwiftUI

// MARK: - Model

/// ヘルプの 1 機能カテゴリ。
struct HelpSection: Identifiable {
    let id = UUID()
    let icon: String
    /// カテゴリ識別用の装飾テーマ seed (hex)。`ImasTheme.derive(seed:scheme:)` に渡して
    /// ライト/ダーク双方で一貫したトークンを導出する (生の SwiftUI システムカラーは使わない)。
    let tint: String
    let title: String
    let summary: String
    let body: [HelpItem]

    init(icon: String, tint: String, title: LocalizedStringResource, summary: LocalizedStringResource, body: [HelpItem]) {
        self.icon = icon
        self.tint = tint
        self.title = String(localized: title)
        self.summary = String(localized: summary)
        self.body = body
    }
}

struct HelpItem: Identifiable {
    let id = UUID()
    let label: String
    let detail: String

    init(label: LocalizedStringResource, detail: LocalizedStringResource) {
        self.label = String(localized: label)
        self.detail = String(localized: detail)
    }
}

// MARK: - Data

enum HelpCatalog {
    static var sections: [HelpSection] { sectionsByLanguage.value }

    private static let sectionsByLanguage = PerLanguage<[HelpSection]> { [
        HelpSection(
            icon: "music.mic",
            tint: "#FF2D55",
            title: L10n.Help.liveTitle,
            summary: L10n.Help.liveSummary,
            body: [
                HelpItem(label: L10n.Help.liveYearsLabel,
                         detail: L10n.Help.liveYearsDetail),
                HelpItem(label: L10n.Help.liveBrandLabel,
                         detail: L10n.Help.liveBrandDetail),
                HelpItem(label: L10n.Help.liveKindLabel,
                         detail: L10n.Help.liveKindDetail),
                HelpItem(label: L10n.Help.liveShowLabel,
                         detail: L10n.Help.liveShowDetail),
                HelpItem(label: L10n.Help.liveAttendLabel,
                         detail: L10n.Help.liveAttendDetail),
                HelpItem(label: L10n.Help.liveCostumeLabel,
                         detail: L10n.Help.liveCostumeDetail),
                HelpItem(label: L10n.Help.livePredictionLabel,
                         detail: L10n.Help.livePredictionDetail),
            ]
        ),
        HelpSection(
            icon: "list.number",
            tint: "#FF6B3D",
            title: L10n.Help.setlistTitle,
            summary: L10n.Help.setlistSummary,
            body: [
                HelpItem(label: L10n.Help.setlistDensityLabel,
                         detail: L10n.Help.setlistDensityDetail),
                HelpItem(label: L10n.Help.setlistIntervalLabel,
                         detail: L10n.Help.setlistIntervalDetail),
                HelpItem(label: L10n.Help.setlistCollectLabel,
                         detail: L10n.Help.setlistCollectDetail),
                HelpItem(label: L10n.Help.setlistOriginalLabel,
                         detail: L10n.Help.setlistOriginalDetail),
                HelpItem(label: L10n.Help.setlistExcludedLabel,
                         detail: L10n.Help.setlistExcludedDetail),
            ]
        ),
        HelpSection(
            icon: "music.note.list",
            tint: "#5856D6",
            title: L10n.Help.songTitle,
            summary: L10n.Help.songSummary,
            body: [
                HelpItem(label: L10n.Help.songModeLabel,
                         detail: L10n.Help.songModeDetail),
                HelpItem(label: L10n.Help.songAppleLabel,
                         detail: L10n.Help.songAppleDetail),
                HelpItem(label: L10n.Help.songSpotifyLabel,
                         detail: L10n.Help.songSpotifyDetail),
                HelpItem(label: L10n.Help.songHistoryLabel,
                         detail: L10n.Help.songHistoryDetail),
                HelpItem(label: L10n.Help.songOriginalLabel,
                         detail: L10n.Help.songOriginalDetail),
                HelpItem(label: L10n.Help.songCollectedLabel,
                         detail: L10n.Help.songCollectedDetail),
                HelpItem(label: L10n.Help.songSortLabel,
                         detail: L10n.Help.songSortDetail),
                HelpItem(label: L10n.Help.songNoteLabel,
                         detail: L10n.Help.songNoteDetail),
                HelpItem(label: L10n.Help.songKamisabiLabel,
                         detail: L10n.Help.songKamisabiDetail),
            ]
        ),
        HelpSection(
            icon: "text.quote",
            tint: "#C2410C",
            title: L10n.Help.lyricsTitle,
            summary: L10n.Help.lyricsSummary,
            body: [
                HelpItem(label: L10n.Help.lyricsReadLabel,
                         detail: L10n.Help.lyricsReadDetail),
                HelpItem(label: L10n.Help.lyricsSearchLabel,
                         detail: L10n.Help.lyricsSearchDetail),
                HelpItem(label: L10n.Nav.destinationCallGuide,
                         detail: L10n.Help.lyricsCallDetail),
                HelpItem(label: L10n.Help.lyricsDashboardLabel,
                         detail: L10n.Help.lyricsDashboardDetail),
            ]
        ),
        HelpSection(
            icon: "person.3.fill",
            tint: "#FF9500",
            title: L10n.Help.idolTitle,
            summary: L10n.Help.idolSummary,
            body: [
                HelpItem(label: L10n.Help.idolLayoutLabel,
                         detail: L10n.Help.idolLayoutDetail),
                HelpItem(label: L10n.Help.idolNameLabel,
                         detail: L10n.Help.idolNameDetail),
                HelpItem(label: L10n.Help.idolAttributeLabel,
                         detail: L10n.Help.idolAttributeDetail),
                HelpItem(label: L10n.Help.idolShowLabel,
                         detail: L10n.Help.idolShowDetail),
                HelpItem(label: L10n.Help.idolAliasLabel,
                         detail: L10n.Help.idolAliasDetail),
            ]
        ),
        HelpSection(
            icon: "bookmark.fill",
            tint: "#FF3B30",
            title: L10n.Help.markTitle,
            summary: L10n.Help.markSummary,
            body: [
                HelpItem(label: L10n.Help.markPickLabel,
                         detail: L10n.Help.markPickDetail),
                HelpItem(label: L10n.Help.markCollectedLabel,
                         detail: L10n.Help.markCollectedDetail),
                HelpItem(label: L10n.Help.markAttendedLabel,
                         detail: L10n.Help.markAttendedDetail),
                HelpItem(label: L10n.Help.markLocalLabel,
                         detail: L10n.Help.markLocalDetail),
            ]
        ),
        HelpSection(
            icon: "yensign.circle.fill",
            tint: "#16A34A",
            title: L10n.Help.ledgerTitle,
            summary: L10n.Help.ledgerSummary,
            body: [
                HelpItem(label: L10n.Help.ledgerOpenLabel,
                         detail: L10n.Help.ledgerOpenDetail),
                HelpItem(label: L10n.Help.ledgerLinkLabel,
                         detail: L10n.Help.ledgerLinkDetail),
                HelpItem(label: L10n.Help.ledgerTicketLabel,
                         detail: L10n.Help.ledgerTicketDetail),
                HelpItem(label: L10n.Help.ledgerLocalLabel,
                         detail: L10n.Help.ledgerLocalDetail),
            ]
        ),
        HelpSection(
            icon: "chart.bar.fill",
            tint: "#0EA5E9",
            title: L10n.Help.masteryTitle,
            summary: L10n.Help.masterySummary,
            body: [
                HelpItem(label: L10n.Help.masteryOpenLabel,
                         detail: L10n.Help.masteryOpenDetail),
                HelpItem(label: L10n.Help.masteryStepLabel,
                         detail: L10n.Help.masteryStepDetail),
                HelpItem(label: L10n.Help.masteryLevelsLabel,
                         detail: L10n.Help.masteryLevelsDetail),
            ]
        ),
        HelpSection(
            icon: "square.and.pencil",
            tint: "#007AFF",
            title: L10n.Help.editTitle,
            summary: L10n.Help.editSummary,
            body: [
                HelpItem(label: L10n.Help.editDirectLabel,
                         detail: L10n.Help.editDirectDetail),
                HelpItem(label: L10n.Help.editSignInLabel,
                         detail: L10n.Help.editSignInDetail),
                HelpItem(label: L10n.Help.editHistoryLabel,
                         detail: L10n.Help.editHistoryDetail),
                HelpItem(label: L10n.Help.editThanksLabel,
                         detail: L10n.Help.editThanksDetail),
                HelpItem(label: L10n.Help.editRevertLabel,
                         detail: L10n.Help.editRevertDetail),
                HelpItem(label: L10n.Help.editContributionLabel,
                         detail: L10n.Help.editContributionDetail),
            ]
        ),
        HelpSection(
            icon: "tag.fill",
            tint: "#30B0C7",
            title: L10n.Songs.tag,
            summary: L10n.Help.tagSummary,
            body: [
                HelpItem(label: L10n.Help.tagAddLabel,
                         detail: L10n.Help.tagAddDetail),
                HelpItem(label: L10n.Help.tagBrowseLabel,
                         detail: L10n.Help.tagBrowseDetail),
                HelpItem(label: L10n.Help.tagDescriptionLabel,
                         detail: L10n.Help.tagDescriptionDetail),
            ]
        ),
        HelpSection(
            icon: "circle.hexagongrid.fill",
            tint: "#AF52DE",
            title: L10n.Help.penlightTitle,
            summary: L10n.Help.penlightSummary,
            body: [
                HelpItem(label: L10n.Help.penlightVoteLabel,
                         detail: L10n.Help.penlightVoteDetail),
                HelpItem(label: L10n.Help.penlightResultLabel,
                         detail: L10n.Help.penlightResultDetail),
                HelpItem(label: L10n.Help.penlightOnceLabel,
                         detail: L10n.Help.penlightOnceDetail),
            ]
        ),
        HelpSection(
            icon: "gamecontroller.fill",
            tint: "#FF2D55",
            title: L10n.Nav.destinationGames,
            summary: L10n.Help.gameSummary,
            body: [
                HelpItem(label: L10n.Help.gameKindsLabel,
                         detail: L10n.Help.gameKindsDetail),
                HelpItem(label: L10n.Help.gameLyricsLabel,
                         detail: L10n.Help.gameLyricsDetail),
                HelpItem(label: L10n.Help.gameSetlistLabel,
                         detail: L10n.Help.gameSetlistDetail),
                HelpItem(label: L10n.Help.gamePointsLabel,
                         detail: L10n.Help.gamePointsDetail),
                HelpItem(label: L10n.Help.gameIntroLabel,
                         detail: L10n.Help.gameIntroDetail),
                HelpItem(label: L10n.Help.gameLevelLabel,
                         detail: L10n.Help.gameLevelDetail),
                HelpItem(label: L10n.Help.gameVoiceLabel,
                         detail: L10n.Help.gameVoiceDetail),
            ]
        ),
        HelpSection(
            icon: "magnifyingglass",
            tint: "#8E8E93",
            title: L10n.Help.searchTitle,
            summary: L10n.Help.searchSummary,
            body: [
                HelpItem(label: L10n.Help.searchListLabel,
                         detail: L10n.Help.searchListDetail),
                HelpItem(label: L10n.Help.searchTargetLabel,
                         detail: L10n.Help.searchTargetDetail),
                HelpItem(label: L10n.Help.searchCrossLabel,
                         detail: L10n.Help.searchCrossDetail),
                HelpItem(label: L10n.Help.searchAliasLabel,
                         detail: L10n.Help.searchAliasDetail),
            ]
        ),
        HelpSection(
            icon: "calendar",
            tint: "#34C759",
            title: L10n.Calendar.calendarLabel,
            summary: L10n.Help.calendarSummary,
            body: [
                HelpItem(label: L10n.Help.calendarOpenLabel,
                         detail: L10n.Help.calendarOpenDetail),
                HelpItem(label: L10n.Help.calendarColorLabel,
                         detail: L10n.Help.calendarColorDetail),
            ]
        ),
        HelpSection(
            icon: "photo.on.rectangle.angled",
            tint: "#00C7BE",
            title: L10n.Help.imageTitle,
            summary: L10n.Help.imageSummary,
            body: [
                HelpItem(label: L10n.Help.imageOpenLabel,
                         detail: L10n.Help.imageOpenDetail),
                HelpItem(label: L10n.Help.imageTemplateLabel,
                         detail: L10n.Help.imageTemplateDetail),
                HelpItem(label: L10n.Help.searchAliasLabel,
                         detail: L10n.Help.imageAliasDetail),
                HelpItem(label: L10n.Help.imageResetLabel,
                         detail: L10n.Help.imageResetDetail),
            ]
        ),
        HelpSection(
            icon: "icloud.fill",
            tint: "#32ADE6",
            title: L10n.Help.accountTitle,
            summary: L10n.Help.accountSummary,
            body: [
                HelpItem(label: L10n.Help.accountSyncLabel,
                         detail: L10n.Help.accountSyncDetail),
                HelpItem(label: L10n.Help.accountSignInLabel,
                         detail: L10n.Help.accountSignInDetail),
                HelpItem(label: L10n.Help.accountDeleteLabel,
                         detail: L10n.Help.accountDeleteDetail),
            ]
        ),
    ] }
}

// MARK: - Top View

struct HelpView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ImasListSection {
                    VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                        Text(String(localized: L10n.Help.topTitle)).imasText(.cardTitle)
                        Text(String(localized: L10n.Help.topLead))
                            .imasText(.rowSubtitle)
                    }
                    .padding(.vertical, DS.Space.gapTight)
                }

                ImasListSection(String(localized: L10n.Help.topFeatured)) {
                    NavigationLink {
                        WidgetHowToView()
                    } label: {
                        ImasNavRow(
                            title: String(localized: L10n.Help.widgetTitle),
                            subtitle: String(localized: L10n.Help.widgetRowDetail),
                            systemImage: "person.crop.square.badge.camera",
                            iconTone: .themed,
                            seed: "#FF4D8C",
                            showsChevron: false,
                            subtitleLineLimit: 2
                        )
                    }
                    NavigationLink {
                        SpotifyHowToView()
                    } label: {
                        ImasNavRow(
                            title: String(localized: L10n.Help.spotifyTitle),
                            subtitle: String(localized: L10n.Help.spotifyRowDetail),
                            systemImage: "music.note.list",
                            showsChevron: false,
                            subtitleLineLimit: 2
                        )
                    }
                }

                ImasListSection(String(localized: L10n.Help.topCategories)) {
                    ForEach(HelpCatalog.sections) { section in
                        NavigationLink {
                            HelpDetailView(section: section)
                        } label: {
                            ImasNavRow(
                                title: section.title,
                                subtitle: section.summary,
                                systemImage: section.icon,
                                iconTone: .themed,
                                seed: section.tint,
                                showsChevron: false,
                                subtitleLineLimit: 2
                            )
                        }
                    }
                }

                ImasListSection {
                    ImasNote(String(localized: L10n.Help.topFooter))
                        .padding(.vertical, DS.Space.gapTight)
                }
            }
            .listStyle(.plain)
            .imasForm()
            .navigationTitle(String(localized: L10n.Help.topScreen))
            .navigationBarTitleDisplayMode(.inline)
            .trackScreen("help")
            .imasSheetToolbar(.read(onClose: { dismiss() }))
        }
    }
}

// MARK: - Detail View

private struct HelpDetailView: View {
    let section: HelpSection
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let t = ImasTheme.derive(seed: section.tint, scheme: scheme)
        List {
            ImasListSection {
                VStack(spacing: DS.Space.gapLoose) {
                    ImasIconTile(systemImage: section.icon, size: .s56, tone: .themed, seed: section.tint)
                    Text(section.title).imasText(.sectionTitle)
                    Text(section.summary)
                        .imasText(.rowSubtitle)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, DS.Space.gapLoose)
            }

            ImasListSection(String(localized: L10n.Help.topAbilities)) {
                ForEach(section.body) { item in
                    HStack(alignment: .top, spacing: DS.Space.gap) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(t.accent)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                            Text(item.label).imasText(.rowTitle)
                            Text(item.detail).imasText(.rowSubtitle)
                        }
                    }
                    .padding(.vertical, DS.Space.gapTight)
                }
            }
        }
        .listStyle(.plain)
        .imasForm()
        .navigationTitle(section.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    HelpView()
}
