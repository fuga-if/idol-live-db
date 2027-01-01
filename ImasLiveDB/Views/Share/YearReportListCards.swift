import SwiftUI

// =============================================================================
// P 活動報告の画像のうち、公演と曲名を紙いっぱいに並べる物 (4:5 = 1080×1350px)。
//
// YearOverviewCard   「〈年〉 年のぜんぶ」: 参加した公演・初披露を見た曲・久しぶりに歌われた曲
// YearSongNamesCard  「はじめて回収した曲」「初披露を生で見た曲」: 公演ごとの曲名
// YearComebackCard   「久しぶりに歌われた曲」: 何年ぶりか・前はいつか
//
// 中身はコア (`yearReport`)、どの曲を何行目に置くかもコア (`yearOverviewSections` / `yearCollectedLayout`)。
// ここは曲名の幅を測って渡し、返ってきた基線に書くだけ。座標は 540×675 の画布の pt。
// =============================================================================

/// 画布に基線の高さで文字を置く筆。
private struct YearCardPen {
    let context: GraphicsContext

    private func resolve(_ string: String, _ size: CGFloat, _ weight: Font.Weight, _ color: Color)
        -> GraphicsContext.ResolvedText {
        context.resolve(Text(verbatim: string).font(.system(size: size, weight: weight)).foregroundStyle(color))
    }

    private static let unbounded = CGSize(width: 10_000, height: 1_000)

    func width(_ string: String, _ size: CGFloat, _ weight: Font.Weight = .bold) -> CGFloat {
        resolve(string, size, weight, .black).measure(in: Self.unbounded).width
    }

    enum Align { case leading, trailing }

    /// 文字を置き、使った幅を返す。`maxWidth` を超えるなら `minScale` まで縮め、それでも入らなければ末尾を省く。
    @discardableResult
    func text(_ string: String, x: CGFloat, y: CGFloat, size: CGFloat, weight: Font.Weight = .bold,
              color: Color = YearShareInk.ink, align: Align = .leading,
              maxWidth: CGFloat = .infinity, minScale: CGFloat = 0.86) -> CGFloat {
        var string = string
        var size = size
        var used = width(string, size, weight)
        if used > maxWidth {
            size *= max(minScale, maxWidth / used)
            used = width(string, size, weight)
        }
        if used > maxWidth + 0.5 {
            var kept = string.prefix(Int(CGFloat(string.count) * maxWidth / used) + 2)
            repeat {
                kept = kept.dropLast()
                string = kept.trimmingCharacters(in: .whitespaces) + "…"
                used = width(string, size, weight)
            } while used > maxWidth && !kept.isEmpty
        }
        let text = resolve(string, size, weight, color)
        let left = align == .leading ? x : x - used
        context.draw(text, at: CGPoint(x: left, y: y - text.firstBaseline(in: Self.unbounded)), anchor: .topLeading)
        return used
    }

    func fill(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ color: Color) {
        context.fill(Path(CGRect(x: x, y: y, width: width, height: height)), with: .color(color))
    }

    func box(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ color: Color) {
        context.stroke(Path(roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerRadius: 2),
                       with: .color(color), lineWidth: 0.8)
    }
}

/// 共通の寸法と、上の帯・題・下の帯。
private enum YearCardFrame {
    static let left: CGFloat = 28
    static let right: CGFloat = 512
    static var width: CGFloat { right - left }

    static func band(_ pen: YearCardPen, report: YearReport, assets: YearReportShareAssets) {
        let colors = report.brandIds.isEmpty ? [YearShareInk.ink] : report.brandIds.map { assets.brandColor($0) }
        let each = ShareCard.portrait.width / CGFloat(colors.count)
        for (i, color) in colors.enumerated() { pen.fill(CGFloat(i) * each, 0, each + 1, 10, color) }
    }

    /// 題と、右に大きな数。下に墨の線。
    static func head(_ pen: YearCardPen, card: YearShareCard) {
        let unit = pen.text(card.unit, x: right, y: 53, size: 13, color: YearShareInk.sub, align: .trailing)
        let count = pen.text(card.value, x: right - unit - 4, y: 54, size: 36, weight: .heavy, align: .trailing)
        pen.text(card.title, x: left, y: 54, size: 30, weight: .heavy, maxWidth: width - unit - count - 18, minScale: 0.5)
        pen.fill(left, 68, width, 2, YearShareInk.ink)
    }

    /// 名前とハッシュタグ (題に名前の無い画像の下の帯)。
    static func signature(_ report: YearReport) -> String {
        [report.name, report.hashtag].compactMap { $0 }.joined(separator: "  ")
    }

    static func footer(_ pen: YearCardPen, trailing: String) {
        pen.fill(0, 638, ShareCard.portrait.width, 37, YearShareInk.ink)
        let app = pen.text("アイドルライブDB", x: left, y: 661, size: 15, weight: .heavy, color: YearShareInk.paper)
        pen.text(trailing, x: right, y: 660.5, size: 12.5, color: YearShareInk.footerSub, align: .trailing,
                 maxWidth: width - app - 16)
    }
}

/// 画布 1 枚 (紙の地に描く)。
private struct YearCardCanvas: View {
    let label: String
    let draw: (YearCardPen) -> Void

    var body: some View {
        Canvas { context, _ in draw(YearCardPen(context: context)) }
            .frame(width: ShareCard.portrait.width, height: ShareCard.portrait.height)
            .background(YearShareInk.paper)
            .accessibilityElement()
            .accessibilityLabel(label)
    }
}

// MARK: - 「〈年〉 年のぜんぶ」

/// 1 年を 1 枚にまとめた画像。公演は省かずに並べ、残りを初披露と久しぶりの曲で埋める。
struct YearOverviewCard: View {
    let report: YearReport
    let assets: YearReportShareAssets

    private var overview: YearOverview { report.overview }

    var body: some View {
        YearCardCanvas(label: report.detailTitle) { pen in
            YearCardFrame.band(pen, report: report, assets: assets)
            head(pen)
            rows(pen)
            songs(pen)
            YearCardFrame.footer(pen, trailing: report.hashtag)
        }
    }

    private func head(_ pen: YearCardPen) {
        let left = YearCardFrame.left, right = YearCardFrame.right
        var room = YearCardFrame.width
        if let name = report.name {
            room -= pen.text(name, x: right, y: 57, size: 15, color: YearShareInk.sub, align: .trailing, maxWidth: 160) + 14
        }
        pen.text(report.detailTitle, x: left, y: 58, size: 36, weight: .heavy, maxWidth: room, minScale: 0.5)

        // 数。長い言語では全体を縮める。
        func line(scale: CGFloat, draws: Bool) -> CGFloat {
            var x = left
            func put(_ string: String, _ size: CGFloat, _ weight: Font.Weight, _ color: Color, after gap: CGFloat) {
                let size = size * scale
                x += (draws ? pen.text(string, x: x, y: 92, size: size, weight: weight, color: color)
                            : pen.width(string, size, weight)) + gap * scale
            }
            for figure in overview.figures {
                if let label = figure.label { put(label, 12, .bold, YearShareInk.sub, after: 4) }
                put(figure.value, 24, .heavy, YearShareInk.ink, after: 2)
                put(figure.unit, 12, .bold, YearShareInk.sub, after: 15)
            }
            return x - left - 15 * scale
        }
        let used = line(scale: 1, draws: false)
        _ = line(scale: min(1, YearCardFrame.width / max(used, 1)), draws: true)
        pen.fill(left, 104, YearCardFrame.width, 2, YearShareInk.ink)
    }

    // MARK: 参加した公演

    private func rows(_ pen: YearCardPen) {
        let layout = overview.layout
        let columns = CGFloat(layout.columns), gap: CGFloat = 18
        let width = (YearCardFrame.width - gap * (columns - 1)) / columns
        let perColumn = Int(layout.rowsPerColumn)
        for (i, row) in overview.rows.enumerated() where perColumn > 0 {
            let x = YearCardFrame.left + CGFloat(i / perColumn) * (width + gap)
            self.row(pen, row, x: x, y: 106 + CGFloat(i % perColumn) * CGFloat(layout.rowHeight), width: width)
        }
    }

    private func row(_ pen: YearCardPen, _ row: YearOverviewRow, x: CGFloat, y: CGFloat, width: CGFloat) {
        let layout = overview.layout
        let height = CGFloat(layout.rowHeight), font = CGFloat(layout.rowFont)
        let venue = layout.showsVenue ? row.venue : nil
        let base = y + height / 2 + font * 0.36 - (venue == nil ? 0 : font * 0.62)
        let dateWidth: CGFloat = layout.columns == 1 ? 62 : 50
        pen.text(row.dateLabel, x: x, y: base, size: font * 0.86, color: YearShareInk.sub, maxWidth: dateWidth - 5, minScale: 0.6)
        pen.fill(x + dateWidth, y + height * 0.2, 3.5, height * 0.6, assets.brandColor(row.brandId))

        var right = x + width
        if let stream = row.streamLabel {
            let size = font * 0.72, w = pen.width(stream, size)
            pen.box(right - w - 6, base - font * 0.82, w + 6, font * 1.02, YearShareInk.sub)
            pen.text(stream, x: right - w - 3, y: base - font * 0.08, size: size, color: YearShareInk.sub)
            right -= w + 11
        }
        if layout.showsDay, let day = row.dayLabel {
            right -= pen.text(day, x: right, y: base, size: font * 0.8, color: YearShareInk.sub, align: .trailing) + 7
        }
        let titleX = x + dateWidth + 9
        pen.text(row.title, x: titleX, y: base, size: font, maxWidth: right - titleX)
        if let venue {
            pen.text(venue, x: titleX, y: base + font * 1.25, size: font * 0.76, weight: .regular, color: YearShareInk.sub,
                     maxWidth: x + width - titleX)
        }
        pen.fill(x, y + height - 0.6, width, 0.6, YearShareInk.rule)
    }

    // MARK: 曲

    private func songs(_ pen: YearCardPen) {
        let layout = overview.layout
        let size = CGFloat(layout.songFont), collectedSize: CGFloat = 13
        let sections = yearOverviewSections(
            layout: layout,
            debutWidths: overview.debuts.map { Double(pen.width($0.title, size)) },
            debutOrder: overview.debutOrder,
            comebacks: UInt32(overview.comebacks.count),
            collectedWidths: overview.collected.map { Double(pen.width($0.title, collectedSize)) })

        if let y = sections.debutY.map({ CGFloat($0) }) {
            heading(pen, overview.debutTitle, count: overview.debuts.count, y: y)
            flow(pen, overview.debuts, lines: sections.debutLines, size: size)
        }
        if let y = sections.comebackY.map({ CGFloat($0) }) {
            heading(pen, overview.comebackTitle, count: nil, y: y)
            for (i, song) in overview.comebacks.enumerated() {
                let base = y + 25 + CGFloat(i) * 22
                pen.fill(YearCardFrame.left, base - 11.5, 3.5, 13.5, assets.brandColor(song.brandId))
                let note = pen.text(song.note ?? "", x: YearCardFrame.right, y: base, size: 15.5, weight: .heavy, align: .trailing)
                pen.text(song.title, x: YearCardFrame.left + 9, y: base, size: 15, maxWidth: YearCardFrame.width - note - 24)
            }
        }
        if let y = sections.collectedY.map({ CGFloat($0) }) {
            heading(pen, report.collectedTitle, count: Int(report.collectedSongCount), y: y)
            flow(pen, overview.collected, lines: sections.collectedLines, size: collectedSize)
        }
    }

    private func heading(_ pen: YearCardPen, _ title: String, count: Int?, y: CGFloat) {
        var room = YearCardFrame.width
        if let count {
            let unit = pen.text(overview.songUnit, x: YearCardFrame.right, y: y, size: 11, color: YearShareInk.sub, align: .trailing)
            let number = pen.text("\(count)", x: YearCardFrame.right - unit - 3, y: y, size: 21, weight: .heavy, align: .trailing)
            room -= unit + number + 14
        }
        pen.text(title, x: YearCardFrame.left, y: y, size: 16, weight: .heavy, maxWidth: room, minScale: 0.6)
    }

    /// 曲名をブランドの色の印つきで並べる。
    private func flow(_ pen: YearCardPen, _ songs: [YearOverviewSong], lines: [YearSongLine], size: CGFloat) {
        for line in lines {
            let y = CGFloat(line.y)
            var x = YearCardFrame.left
            for index in line.songs {
                let song = songs[Int(index)]
                pen.fill(x, y - size * 0.82, 3, size * 0.95, assets.brandColor(song.brandId))
                x += pen.text(song.title, x: x + 6.5, y: y, size: size, maxWidth: YearCardFrame.width - 9, minScale: 1) + 18
            }
        }
    }
}

// MARK: - 「はじめて回収した曲」「初披露を生で見た曲」

/// 曲の名前を公演ごとに全部並べた画像。曲が多い年は文字を小さくして入れる。
struct YearSongNamesCard: View {
    let report: YearReport
    let card: YearShareCard
    let groups: [YearReportCollectedGroup]
    let assets: YearReportShareAssets

    /// 曲名の幅を測る文字の大きさ (大きさに比べた幅にして渡す)。
    private static let measuringSize: CGFloat = 10

    var body: some View {
        YearCardCanvas(label: card.title) { pen in
            YearCardFrame.band(pen, report: report, assets: assets)
            YearCardFrame.head(pen, card: card)
            songs(pen)
            YearCardFrame.footer(pen, trailing: YearCardFrame.signature(report))
        }
    }

    private func songs(_ pen: YearCardPen) {
        func place(measuredAt size: CGFloat) -> YearCollectedLayout {
            yearCollectedLayout(
                songCounts: groups.map { UInt32($0.songs.count) },
                unitWidths: groups.flatMap(\.songs).map { Double(pen.width($0.title, size) / size) })
        }
        // 小さい文字ほど字の間が広がるので、決まった大きさで測り直してもう一度割り付ける。
        let layout = place(measuredAt: CGFloat(place(measuredAt: Self.measuringSize).font))
        let font = CGFloat(layout.font)
        let left = YearCardFrame.left, right = YearCardFrame.right
        for (group, placed) in zip(groups, layout.groups) {
            let headingSize = font * 0.95, headingY = CGFloat(placed.headingY)
            let titleX = left + pen.text(group.dateLabel, x: left, y: headingY, size: headingSize, weight: .heavy) + 5
            let title = pen.text(group.title, x: titleX, y: headingY, size: headingSize, weight: .heavy,
                                 maxWidth: YearCardFrame.width * 0.62, minScale: 1)
            let lineX = titleX + title + 7
            pen.fill(lineX, headingY - headingSize * 0.34, max(0, right - lineX), 0.7, YearShareInk.leader)
            for line in placed.lines {
                let y = CGFloat(line.y)
                var x = left
                for index in line.songs {
                    let song = group.songs[Int(index)]
                    pen.fill(x, y - font * 0.82, font * 0.22, font * 0.95, assets.brandColor(song.brandId))
                    x += pen.text(song.title, x: x + font * 0.5, y: y, size: font,
                                  maxWidth: YearCardFrame.width - font * 0.62, minScale: 1) + font * 1.22
                }
            }
        }
    }
}

// MARK: - 「久しぶりに歌われた曲」

/// 間隔の長い順に並べた画像 (載せる曲はコアの `comebackCardSongs`)。
struct YearComebackCard: View {
    let report: YearReport
    let card: YearShareCard
    let assets: YearReportShareAssets

    /// 1 曲の行の高さ (9 曲で下の帯の上まで埋まる)。
    private static let rowHeight: CGFloat = 61.7

    var body: some View {
        YearCardCanvas(label: card.title) { pen in
            YearCardFrame.band(pen, report: report, assets: assets)
            YearCardFrame.head(pen, card: card)
            for (i, song) in report.comebackCardSongs.enumerated() {
                row(pen, song, y: 74 + CGFloat(i) * Self.rowHeight, isLast: i == report.comebackCardSongs.count - 1)
            }
            YearCardFrame.footer(pen, trailing: YearCardFrame.signature(report))
        }
    }

    private func row(_ pen: YearCardPen, _ song: YearReportComeback, y: CGFloat, isLast: Bool) {
        let left = YearCardFrame.left, right = YearCardFrame.right, width = YearCardFrame.width
        let base = y + 29, textX = left + 13
        pen.fill(left, y + 11, 4, Self.rowHeight - 20, assets.brandColor(song.brandId))
        let since = pen.text(song.sinceLabel, x: right, y: base, size: 20, weight: .heavy, align: .trailing)
        pen.text(song.title, x: textX, y: base, size: 18, maxWidth: width - 13 - since - 14)
        let previous = pen.text(song.previousLabel, x: textX, y: base + 18, size: 12.5, color: YearShareInk.sub)
        pen.text(song.showLabel, x: right, y: base + 18, size: 12.5, color: YearShareInk.sub, align: .trailing,
                 maxWidth: width - 13 - previous - 14)
        if !isLast { pen.fill(left, y + Self.rowHeight - 0.5, width, 0.6, YearShareInk.rule) }
    }
}
