import SwiftUI

/// ライブの行のまとまり (曲の披露履歴・アイドルの出演)。1 行 = 同じ会場の続きの日 (コアがまとめる)。
///
/// 公演が 1 つの行はそのまま、2 つ以上の行は選んでもらってから `onOpen` に公演の id を返す。
struct LiveBoardGroup: View {
    /// 面の上の見出し。nil なら出さない (見出しを別に置くとき)。
    var heading: String? = nil
    var trailing: Text? = nil
    let rows: [SongLiveRow]
    var badges: (SongLiveRow) -> [ImasBadgeSpec] = { _ in [] }
    let onOpen: (String) -> Void

    @State private var picking: SongLiveRow?

    var body: some View {
        VStack(alignment: .leading, spacing: ImasQuiet.captionGap) {
            if let heading { ImasQuietSectionHeader(heading, trailing: trailing) }
            ImasStubGroup(rows, id: \.id) { liveRow($0) }
                .padding(.horizontal, ImasQuiet.groupInset)
        }
        .sheet(item: $picking) { row in
            ShowPickSheet(title: title(of: row), shows: row.shows, onPick: onOpen)
        }
    }

    private func liveRow(_ row: SongLiveRow) -> some View {
        Button {
            if row.shows.count > 1 { picking = row } else if let show = row.shows.first { onOpen(show.showId) }
        } label: {
            ImasStubRow(
                date: ImasStubDate(row.date),
                title: title(of: row),
                subtitle: row.place,
                brand: BrandColors.hex(for: row.brandId),
                status: row.status.map { ImasStubStatus(text: $0.text, isUrgent: $0.isUrgent) },
                seen: row.seen,
                banner: EventBannerService.shared.bannerURL(for: row.eventId),
                badges: badges(row),
                rainbow: row.isJoint,
                spokenDate: row.shows.count == 1 ? row.shows.first?.dateLine : nil,
                subtitleLineLimit: 2
            )
        }
        .buttonStyle(.imasRow)
    }

    private func title(of row: SongLiveRow) -> String {
        [eventDisplayName(row.eventName), row.legName].compactMap { $0 }.joined(separator: " ")
    }
}

extension SongLiveRow: Identifiable {}

/// 1 行にまとめた公演から、開く公演を選ぶ小さなシート。
private struct ShowPickSheet: View {
    let title: String
    let shows: [SongLiveShow]
    let onPick: (String) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: ImasQuiet.captionGap) {
                    ImasQuietSectionHeader(title)
                    ImasQuietGroup {
                        ForEach(Array(shows.enumerated()), id: \.element.showId) { index, show in
                            ImasQuietNavCell(title: show.label == show.dateLine ? show.label : "\(show.label)　\(show.dateLine)") {
                                dismiss()
                                onPick(show.showId)
                            }
                            .imasQuietDivider(index > 0, leading: ImasQuiet.cellInset)
                        }
                    }
                }
                .padding(.vertical, DS.sp5)
            }
            .background(DS.bg)
            .navigationTitle(String(localized: L10n.Songs.historyPickShow))
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.read(onClose: { dismiss() }))
        }
        .presentationDetents([.medium])
    }
}
