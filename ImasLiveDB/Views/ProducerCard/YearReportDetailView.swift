import SwiftUI

/// 「〈年〉 年のぜんぶ」。1 年の記録を省かずに縦に並べる (公演全件・参加した公演で歌われた曲・現地の公演で歌ったアイドル・
/// 使った金額の内訳・会場ごとの回数・UO の曲順位・交換した名刺・はじめて回収した曲の全曲名)。
/// 節と並びはコア (`yearReport` の `detailSections` と各一覧)、部品は DS (`ImasYearLedger*`)。
struct YearReportDetailView: View {
    let report: YearReport
    let assets: YearReportShareAssets

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                ledger().padding(DS.Space.screen)
            }
            .background(DS.board)
            .navigationTitle(report.detailTitle)
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.read(onClose: { dismiss() }))
            .trackScreen("year_report_detail")
        }
    }

    /// 紙ぜんぶ。`only` を渡すとその節だけ (撮るときに節ごとに焼く)。
    func ledger(only: Int? = nil) -> some View {
        ImasYearLedgerSheet(
            imprint: report.imprint,
            name: report.name,
            title: report.detailTitle,
            bandColors: report.brandIds.map { assets.brandColor($0) }
        ) {
            ForEach(Array(report.detailSections.enumerated()).filter { only == nil || $0.offset == only },
                    id: \.offset) { i, section in
                ImasYearLedgerHeading(title: section.title, value: section.value, unit: section.unit,
                                      isFirst: i == 0)
                rows(section.kind)
            }
        }
    }

    @ViewBuilder
    private func rows(_ kind: YearDetailKind) -> some View {
        switch kind {
        case .shows:
            ForEach(report.showRows, id: \.eventId) { show in
                ImasYearLedgerRow(lead: .date(show.dateLabel), bar: assets.brandColor(show.brandId),
                                  title: show.title,
                                  note: Self.showNote(show))
            }
        case .songs:
            ForEach(report.songs, id: \.songId) { song in
                ImasYearLedgerRow(lead: .rank(Int(song.rank)), bar: assets.brandColor(song.brandId),
                                  title: song.title, trailing: song.countLabel)
            }
        case .idols:
            ForEach(report.idols, id: \.idolId) { idol in
                ImasYearLedgerRow(lead: .rank(Int(idol.rank)), title: idol.name, trailing: idol.countLabel) {
                    ImasAvatar(label: idol.shortName, seed: idol.color, brand: BrandColors.hex(for: idol.brandId),
                               size: 24, isPick: idol.isOshi,
                               imageURL: CustomImageService.shared.imageURL(for: idol.idolId, kind: .idol))
                }
            }
        case .money:
            ForEach(report.expenses, id: \.label) { line in
                ImasYearLedgerRow(title: line.label, trailing: line.amountLabel)
            }
        case .venues:
            ForEach(Array(report.venues.enumerated()), id: \.offset) { _, venue in
                ImasYearLedgerRow(lead: .rank(Int(venue.rank)), title: venue.name, note: venue.prefecture,
                                  trailing: "\(venue.count)")
            }
        case .glowsticks:
            ForEach(report.glowstickSongs, id: \.songId) { song in
                ImasYearLedgerRow(lead: .rank(Int(song.rank)), bar: YearShareInk.uo, title: song.title,
                                  trailing: "\(song.count)")
            }
        case .cards:
            ForEach(report.cardShows, id: \.showId) { show in
                ImasYearLedgerRow(lead: .rank(Int(show.rank)), bar: assets.brandColor(show.brandId),
                                  title: show.title, trailing: "\(show.count)")
            }
        case .collected:
            ForEach(report.collectedSongs, id: \.songId) { song in
                ImasYearLedgerRow(bar: assets.brandColor(song.brandId), title: song.title)
            }
        }
    }
}

extension YearReportDetailView {
    /// 公演の行の添え (会場 · 一部配信)。
    static func showNote(_ show: YearReportShowRow) -> String? {
        let parts = [show.venue, show.streamLabel].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
