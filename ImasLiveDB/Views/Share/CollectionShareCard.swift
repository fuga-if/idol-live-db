import SwiftUI

// =============================================================================
// 回収率と未回収の一覧のシェア画像 (4:5 = 1080×1350px)。
//
// CollectionRateCard    回収率: 全体・ブランド別・担当のオリ曲
// UncollectedListCard   未回収の曲名の一覧。1 枚に収まらなければコアが 3 枚まで分ける
//
// 数え方はコア (`collection_dashboard`)、どの曲をどこに置くかもコア (`collectionShareLayout`)。
// ここは文字の幅を測って渡し、返ってきた所に書くだけ。座標は 540×675 の画布の pt。
// 見た目は P 活動報告の曲名の画像 (`YearReportListCards`) と揃える。
// =============================================================================

/// 画像に載せる回収率。
struct CollectionShareStats {
    struct Line: Identifiable {
        let id: String
        let name: String
        let color: String?
        let collected: Int
        let total: Int

        var fraction: Double { total > 0 ? Double(collected) / Double(total) : 0 }
    }

    let overall: CollectionProgress
    /// 曲のあるブランド (表示順)。
    let brands: [Line]
    /// 担当のオリ曲 (先頭 4 人まで)。
    let picks: [Line]
    /// 配信の参加も数える設定か (題の言い方が変わる)。
    let includesStream: Bool

    /// 上の帯の色。「その他」は出さない。
    var bandColors: [String?] { brands.filter { $0.id != "other" }.map(\.color) }

    @MainActor
    static func load() async -> CollectionShareStats? {
        let pickIds = UserMarkService.shared.allMarked(kind: .myPick, entity: .idol)
        guard let dashboard = try? await AppContainer.shared.statsReading.collectionDashboard(
            collectedSongIds: UserMarkService.shared.autoCollectedSongIds(),
            pickIdolIds: Set(pickIds), today: JSTDay.today(), chanceLimit: 0) else { return nil }
        let idols = (try? await AppContainer.shared.idolReading.idols(ids: pickIds)) ?? []
        return CollectionShareStats(
            overall: dashboard.overall,
            brands: dashboard.brandProgress.filter { $0.total > 0 }.map {
                Line(id: $0.brandId, name: $0.shortName, color: $0.color, collected: $0.collected, total: $0.total)
            },
            picks: idols.prefix(4).map { idol in
                let p = dashboard.pickProgress[idol.id]
                return Line(id: idol.id, name: idol.name, color: idol.color, collected: p?.collected ?? 0, total: p?.total ?? 0)
            },
            includesStream: CollectionAttendance.includeStream)
    }
}

private func percentText(_ fraction: Double) -> String { "\(Int((fraction * 100).rounded()))%" }

/// 画布 1 枚 (紙の地)。上の帯と下の帯、題と右の一言は 2 種類で同じ。
private struct CollectionCanvas: View {
    let title: String
    let note: String
    let bandColors: [String?]
    let draw: (YearCardPen) -> Void

    /// 見本で決めた紙の白と、棒の地 (P 活動報告の紙より明るい)。
    static let paper = Color(.sRGB, red: 0xFF / 255, green: 0xFD / 255, blue: 0xF8 / 255)
    static let track = Color(.sRGB, red: 0xEC / 255, green: 0xE5 / 255, blue: 0xD8 / 255)
    static let left: CGFloat = 28
    static let right: CGFloat = 512

    var body: some View {
        Canvas { context, _ in
            let pen = YearCardPen(context: context)
            let colors = bandColors.isEmpty ? [YearShareInk.ink] : bandColors.map { Color(hexString: $0, default: YearShareInk.ink) }
            let each = ShareCard.portrait.width / CGFloat(colors.count)
            for (i, color) in colors.enumerated() { pen.fill(CGFloat(i) * each, 0, each + 0.5, 10, color) }
            let used = pen.text(note, x: Self.right, y: 56, size: 13, color: YearShareInk.sub, align: .trailing, maxWidth: 230)
            pen.text(title, x: Self.left, y: 57, size: 27, weight: .heavy,
                     maxWidth: Self.right - Self.left - used - 14, minScale: 0.5)
            draw(pen)
            pen.fill(0, 638, ShareCard.portrait.width, 37, YearShareInk.ink)
            pen.text("アイドルライブDB", x: Self.left, y: 661, size: 15, weight: .heavy, color: Self.paper)
            pen.text("#アイドルライブDB", x: Self.right, y: 660.5, size: 12.5, color: YearShareInk.footerSub, align: .trailing)
        }
        .frame(width: ShareCard.portrait.width, height: ShareCard.portrait.height)
        .background(Self.paper)
        .accessibilityElement()
        .accessibilityLabel(title)
    }
}

/// 回収率の 1 枚。
struct CollectionRateCard: View {
    let stats: CollectionShareStats
    /// 右上の一言 (名前・日付)。
    let note: String

    private var title: String {
        stats.includesStream ? String(localized: L10n.Stats.shareImageHeardAny) : String(localized: L10n.Stats.shareImageHeard)
    }

    var body: some View {
        CollectionCanvas(title: title, note: note, bandColors: stats.bandColors) { pen in
            let left = CollectionCanvas.left, right = CollectionCanvas.right
            pen.fill(left, 70, right - left, 2, YearShareInk.ink)
            let o = stats.overall
            var x = left + pen.text(String(format: "%.1f", o.fraction * 100), x: left, y: 168, size: 104, weight: .black, face: .compressed)
            x += 3 + pen.text("%", x: x + 3, y: 168, size: 42, weight: .heavy, face: .compressed) + 20
            figure(pen, String(localized: L10n.Stats.shareImageAll), o.collected, o.total, x: x, y: 142, tail: String(localized: L10n.Stats.unitSongs))
            figure(pen, String(localized: L10n.Stats.shareImagePerformed), o.performedCollected, o.performedTotal,
                   x: x, y: 168, tail: "\(String(localized: L10n.Stats.unitSongs))（\(percentText(o.performedFraction))）")

            let rows = CGFloat(stats.brands.count + stats.picks.count) + (stats.picks.isEmpty ? 0 : 1.2)
            let height = min(30, (626 - 190) / max(1, rows))
            var y: CGFloat = 190
            for line in stats.brands {
                bar(pen, line, y: y, height: height)
                y += height
            }
            if !stats.picks.isEmpty {
                y += height * 0.2
                pen.text(String(localized: L10n.Stats.scopeMyPick), x: left, y: y + height * 0.66, size: 14, weight: .heavy)
                y += height
                for line in stats.picks {
                    bar(pen, line, y: y, height: height)
                    y += height
                }
            }
        }
    }

    private func figure(_ pen: YearCardPen, _ label: String, _ value: Int, _ total: Int, x: CGFloat, y: CGFloat, tail: String) {
        let at = x + pen.text(label, x: x, y: y, size: 14, maxWidth: 90, minScale: 0.6) + 6
        let end = at + pen.text("\(value)/\(total)", x: at, y: y, size: 20, weight: .heavy, face: .condensed) + 7
        pen.text(tail, x: end - 3, y: y, size: 13, maxWidth: CollectionCanvas.right - end + 3, minScale: 0.6)
    }

    private func bar(_ pen: YearCardPen, _ line: CollectionShareStats.Line, y: CGFloat, height: CGFloat) {
        let base = y + height * 0.66, middle = y + height / 2
        pen.text(line.name, x: CollectionCanvas.left, y: base, size: 14, maxWidth: 130, minScale: 0.6)
        pen.fill(164, middle - 4.5, 214, 9, CollectionCanvas.track)
        pen.fill(164, middle - 4.5, 214 * min(1, line.fraction), 9, Color(hexString: line.color, default: YearShareInk.ink))
        pen.text("\(line.collected)/\(line.total)", x: 460, y: base, size: 17, weight: .heavy, align: .trailing, face: .condensed)
        pen.text(percentText(line.fraction), x: CollectionCanvas.right, y: base, size: 15, color: YearShareInk.sub, align: .trailing, face: .condensed)
    }
}

/// 未回収の一覧の画像の中身。
struct UncollectedShareList {
    struct Row {
        let title: String
        let count: String
    }

    let name: String
    let colors: [String?]
    let progress: CollectionProgress
    /// 披露されたことのある未回収の曲 (披露の多い順)。
    let rows: [Row]
    let layout: CollectionShareLayout

    init(name: String, colors: [String?], list: UncollectedSongList) {
        self.name = name
        self.colors = colors
        progress = list.progress
        let rows = list.performed.map { Row(title: $0.song.title, count: "\($0.playCount)") }
        self.rows = rows
        let widths = collectionShareFonts().map { font in
            rows.map { Self.width($0.title, CGFloat(font.title)) + 3 + Self.width($0.count, CGFloat(font.count), .condensed) }
        }
        layout = collectionShareLayout(normal: widths.first ?? [], tight: widths.last ?? [])
    }

    /// 画布 (`YearCardPen`) と同じ書体で測る。
    private static func width(_ string: String, _ size: CGFloat, _ width: UIFont.Width = .standard) -> Double {
        let font = UIFont.systemFont(ofSize: size, weight: .bold, width: width)
        return Double((string as NSString).size(withAttributes: [.font: font]).width)
    }
}

/// 未回収の一覧の 1 枚。
struct UncollectedListCard: View {
    let list: UncollectedShareList
    let pageIndex: Int
    let note: String

    var body: some View {
        let pages = list.layout.pages
        let page = pages[pageIndex]
        let corner = pages.count > 1 ? [note, "\(pageIndex + 1) / \(pages.count)"].joined(separator: "　") : note
        CollectionCanvas(title: String(localized: L10n.Stats.shareImageUncollected(name: list.name)), note: corner, bandColors: list.colors) { pen in
            let left = CollectionCanvas.left, right = CollectionCanvas.right
            let p = list.progress
            var x = left
            for (label, value, total, fraction) in [
                (String(localized: L10n.Stats.shareImageAll), p.collected, p.total, p.fraction),
                (String(localized: L10n.Stats.shareImagePerformed), p.performedCollected, p.performedTotal, p.performedFraction),
            ] {
                x += pen.text(label, x: x, y: 88, size: 13, color: YearShareInk.sub) + 5
                x += pen.text("\(value)/\(total)", x: x, y: 88, size: 20, weight: .heavy, face: .condensed) + 5
                x += pen.text("（\(percentText(fraction))）", x: x - 2, y: 88, size: 13, color: YearShareInk.sub) + 10
            }
            pen.fill(left, 98, right - left, 2, YearShareInk.ink)
            if let y = page.headingY {
                let all = list.rows.count, shown = Int(list.layout.shown)
                let heading = shown == all
                    ? String(localized: L10n.Stats.shareImageList(count: all))
                    : String(localized: L10n.Stats.shareImageListPart(all: all, shown: shown))
                pen.text(heading, x: left, y: CGFloat(y), size: 14, weight: .heavy, maxWidth: right - left)
                pen.fill(left, CGFloat(y) + 6, right - left, 1, YearShareInk.rule)
            }
            let font = list.layout.font
            for item in page.items {
                let row = list.rows[Int(item.index)]
                let count = pen.width(row.count, CGFloat(font.count), face: .condensed)
                let used = pen.text(row.title, x: CGFloat(item.x), y: CGFloat(item.y), size: CGFloat(font.title),
                                    maxWidth: CGFloat(item.width) - count - 2, minScale: 0.7)
                pen.text(row.count, x: CGFloat(item.x) + used + 3, y: CGFloat(item.y), size: CGFloat(font.count),
                         color: YearShareInk.sub, face: .condensed)
            }
        }
    }
}
