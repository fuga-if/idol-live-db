import SwiftUI

/// ライブの「視聴」を公演 (show) 単位で付け外しするシート。
/// アーカイブ・円盤・レンタル…手段は問わない。参加 (`EventAttendanceSheet`) とは別の印で、回収には数えない。
/// 始まっていない公演は選べない (規則はコア `viewingMarksOffered`)。
struct EventWatchedSheet: View {
    let shows: [Show]
    var seed: String? = nil
    var brand: String? = nil
    /// 変更後に呼ぶ (呼び出し側で帯の点き方を再計算するため)。
    var onChange: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var watched: Set<String> = []

    private let markService = UserMarkService.shared

    /// 視聴を付けられる公演 (始まった公演)。
    private var offeredShows: [Show] {
        let today = JSTDay.today()
        return shows.filter { viewingMarksOffered(showDates: [$0.date], today: today) }
    }

    private var allWatched: Bool {
        !offeredShows.isEmpty && offeredShows.allSatisfy { watched.contains($0.id) }
    }

    var body: some View {
        NavigationStack {
            List {
                if offeredShows.count > 1 {
                    ImasListSection(footer: "アーカイブ配信・円盤・レンタルなど、見た手段は問いません。参加とは別の記録で、回収率には数えません。") {
                        ImasSelectableRow(
                            title: "全公演を視聴済みにする",
                            trailing: .value("\(offeredShows.count)公演"),
                            isSelected: allWatched,
                            seed: seed, brand: brand
                        ) {
                            AppAnalytics.tap("event_watched.toggle_all")
                            setAll(!allWatched)
                        }
                    }
                }

                ImasListSection(offeredShows.count > 1 ? "公演ごとに選ぶ" : nil,
                                footer: offeredShows.count > 1 ? nil : "アーカイブ配信・円盤・レンタルなど、見た手段は問いません。参加とは別の記録で、回収率には数えません。") {
                    ForEach(offeredShows) { show in
                        ImasSelectableRow(
                            title: show.name,
                            subtitle: [show.date, show.venue].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ・ "),
                            isSelected: watched.contains(show.id),
                            seed: seed, brand: brand
                        ) {
                            AppAnalytics.tap("event_watched.toggle_show")
                            set(show.id, !watched.contains(show.id))
                        }
                    }
                }
            }
            .imasForm()
            .navigationTitle("視聴した公演")
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.read(onClose: { dismiss() }))
            .onAppear(perform: reload)
            .trackScreen("event_watched")
        }
    }

    private func reload() {
        watched = Set(shows.map(\.id).filter { markService.bool(.watched, entity: .show, id: $0) })
    }

    private func set(_ showId: String, _ on: Bool) {
        do {
            try markService.setBool(.watched, entity: .show, id: showId, value: on)
        } catch {
            LocalWriteFailure.report(error, action: "視聴の記録")
        }
        reload()
        onChange()
    }

    private func setAll(_ on: Bool) {
        for show in offeredShows {
            do {
                try markService.setBool(.watched, entity: .show, id: show.id, value: on)
            } catch {
                LocalWriteFailure.report(error, action: "視聴の記録")
            }
        }
        reload()
        onChange()
    }
}
