import CoreText
import UIKit

/// お題の結果のシェア画像 (全体・ブランド別 1 位・ブランド別まとめ・コメント・各ブランド) を描く。
///
/// 縦長 (幅 1080px、高さは中身で 1350〜1920px)。地は 1 位の色を暗くした 1 色だけで、飾りは置かない。
/// 上に主役の絵・名前とお題、1〜3 位は順に小さくなる大きな絵、4 位からは 2 列。
/// ペアの 2 人は同じ大きさで横に並べ、重ねない。ユニットは全員の顔を枠の中に同じ大きさで並べる (1 人も省かない)。
///
/// 何を載せるか・色・折ってよい所はコア (`pollShareSet` / `sharePosterColors` / `sharePosterText`)。
/// 字の幅を測って大きさと高さを決めるので、SwiftUI ではなく CoreText で描く (`DailyPollImageRenderer` と同じ)。
/// 書体は LINE Seed JP (同梱の Regular と Bold)。書体に無い字は OS が端末の書体で補う。
@MainActor
struct PollSharePoster {
    static let width: CGFloat = 1080
    static let heights: ClosedRange<CGFloat> = 1350...1920

    private static let margin: CGFloat = 72
    private static let top: CGFloat = 88
    /// いちばん下の行から画像の下端まで (足下の 1 行を含む)。
    private static let bottom: CGFloat = 142
    /// 順位の列の幅。
    private static let rankColumn: CGFloat = 66
    private static let inner = width - margin * 2
    /// ユニットの顔を並べる枠の、高さに対する幅 (1〜3 位 / 4 位からの 1 列 / ブランド別まとめ・コメント)。
    private static let bigWide: CGFloat = 1.8
    private static let lineWide: CGFloat = 3.6
    private static let smallWide: CGFloat = 1.8

    let image: PollShareImage
    let items: [String: PollResultShareItem]
    let subject: PollShareSubject?
    private let type: DailyPollTypesetter
    private let ground: UIColor
    private let sub: UIColor
    private let tile: UIColor
    private let unit: String

    /// `winner` は全体の 1 位 (ブランド別 1 位・まとめ・コメントの地の色にする)。
    init(image: PollShareImage, items: [String: PollResultShareItem], subject: PollShareSubject?, winner: String?,
         type: DailyPollTypesetter) {
        self.image = image
        // 各ブランドの画像では、ペアのそのブランドの子を先に出す (地の色もその子の色になる)。
        let items = image.brandId == nil ? items : items.mapValues { $0.led(by: image.brandId) }
        self.items = items
        self.subject = subject
        self.type = type
        let first = image.card.podium.first?.entityId ?? winner
        let colors = sharePosterColors(seed: first.flatMap { items[$0]?.seed })
        ground = Self.color(colors.ground)
        sub = Self.color(colors.sub)
        tile = Self.color(colors.tile)
        let unit = String(localized: L10n.Polls.unitVotes)
        // 「11票」はそのまま、「11 votes」は間を空ける。
        self.unit = unit.first?.isASCII == true ? " \(unit)" : unit
    }

    /// 同梱の書体。読めなければ nil (画像を作れない)。
    static func bundledType(in bundle: Bundle = .main) -> DailyPollTypesetter? {
        guard let regular = bundle.url(forResource: "LINESeedJP-Regular", withExtension: "ttf"),
              let bold = bundle.url(forResource: "LINESeedJP-Bold", withExtension: "ttf") else { return nil }
        return DailyPollTypesetter(regular: regular, bold: bold)
    }

    /// `scale` 1 で幅 1080px。見本の表示には小さくして使う。
    func render(scale: CGFloat = 1) -> UIImage {
        let plan = self.plan()
        let size = CGSize(width: Self.width, height: plan.height.rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            let context = renderer.cgContext
            fill(CGRect(origin: .zero, size: size), ground, in: context)
            plan.draw(context)
            footer(height: size.height, in: context)
        }
    }

    /// 測り終えた 1 枚。高さが決まってから描く。
    private struct Plan {
        let height: CGFloat
        let draw: (CGContext) -> Void
    }

    private func plan() -> Plan {
        if let comments = image.comments { return commentsPlan(comments) }
        if let tops = image.brandTops { return topsPlan(tops.flatMap { $0 }) }
        if let digest = image.digest { return digestPlan(digest) }
        return rankingPlan(image.card.podium + image.card.rest)
    }

    // MARK: - 上の部分

    private struct Header {
        /// 中身を置き始める所。
        let bottom: CGFloat
        let draw: (CGContext) -> Void
    }

    /// 主役があれば左に大きな絵、右に名前とお題。無ければお題だけ。`heading` は何の画像か (「ブランド別 1位」)。
    private func header(heading: String?) -> Header {
        let margin = Self.margin, top = Self.top
        let white = UIColor.white
        let body: (bottom: CGFloat, draw: (CGContext) -> Void)
        if let subject {
            let grouped = !subject.item.members.isEmpty
            // ユニットは全員を 1 行に並べるので、枠を広く取る。
            let side: CGFloat = hasVisual(subject.item) ? (grouped ? 340 : 232) : 0
            let x = margin + (side > 0 ? side + 36 : 0)
            let room = Self.width - margin - x
            let name = title(subject.item.name, size: side > 0 ? 82 : 92, room: room, min: 46)
            let question = title(image.card.title, size: 56, room: room, min: 40)
            let nameHeight = name.height(1.16), questionHeight = question.height(1.26)
            let total = nameHeight + 30 + questionHeight
            let height = max(grouped ? 160 : side, total)
            body = (top + height + 60, { context in
                if side > 0 { visual(subject.item, x: margin, y: top + (height - side) / 2, side: side, radius: 12, in: context) }
                let y = top + (height - total) / 2
                lines(name, .bold, white, x: x - 3, baseline: y + name.size * 0.88, step: 1.16, in: context)
                lines(question, .bold, white, x: x - 2, baseline: y + nameHeight + 30 + question.size * 0.9, step: 1.26, in: context)
            })
        } else {
            let question = title(image.card.title, size: 76, room: Self.inner, min: 48)
            body = (top + question.height(1.26) + 60, { context in
                lines(question, .bold, white, x: margin - 2, baseline: top + question.size * 0.9, step: 1.26, in: context)
            })
        }
        guard let heading else { return Header(bottom: body.bottom + 12, draw: body.draw) }
        return Header(bottom: body.bottom + 52) { context in
            body.draw(context)
            text(heading, .regular, 38, sub, x: margin, baseline: body.bottom - 4, in: context)
        }
    }

    private func hasVisual(_ item: PollResultShareItem) -> Bool {
        item.image != nil || item.monogram != nil || item.stubDate != nil || !item.partners.isEmpty || !item.members.isEmpty
    }

    private func footer(height: CGFloat, in context: CGContext) {
        let tag = "#アイドルライブDB"
        let baseline = height - 58
        let right = Self.width - Self.margin
        let tagWidth = type.width(tag, .bold, 25)
        text(tag, .bold, 25, .white.withAlphaComponent(0.95), x: right - tagWidth, baseline: baseline, in: context)
        let note = image.card.subtitle
        text(note, .regular, shrink(note, .regular, 25, room: Self.inner - tagWidth - 32, min: 16),
             .white.withAlphaComponent(0.8), x: Self.margin, baseline: baseline, in: context)
    }

    // MARK: - 全体・各ブランド

    private func rankingPlan(_ rows: [PollCardRow]) -> Plan {
        // 1〜3 位は同じ順位なら同じ大きさ (3 位が 3 人なら 3 人とも)。
        let big = rows.filter { $0.rank <= 3 }
        let rest = rows.filter { $0.rank > 3 }
        let paired = rows.contains { !(items[$0.entityId]?.partners.isEmpty ?? true) }
        let head = header(heading: image.brandId == nil ? nil : image.label)

        // 4 位から: 名前が 2 行に入れば 2 列、1 つでも入らなければ 1 列。ペアは絵が 2 枚並ぶので 1 列。
        let gutter: CGFloat = 44
        let column = (Self.inner - gutter) / 2
        let votesWidth = rest.map { type.width(votes($0.voteCount), .regular, 36) }.max() ?? 0
        let grouped = rows.contains { !(items[$0.entityId]?.members.isEmpty ?? true) }
        let two = paired || grouped ? nil : fitAll(rest, room: column - Self.rankColumn - 100 - 22, size: 40, rows: 2, min: 26)
        let isTwo = two != nil && !rest.isEmpty
        let side: CGFloat = isTwo || grouped ? 100 : paired ? 96 : 88
        // ユニットは人数で絵の幅が変わるので、いちばん広い組に名前の頭をそろえる。
        let facesColumn = rest.map { facesWidth(faces($0.entityId, wide: Self.lineWide), side: side) }.max() ?? 0
        let names = two ?? rest.map { row in
            let room = Self.inner - Self.rankColumn - facesColumn - 22 - votesWidth - 24
            return restName(row, size: paired ? 40 : 38, room: room, rows: 2, min: 24)
                ?? squeeze(name(row), .bold, 24, room: room)
        }
        let count = CGFloat(isTwo ? (rest.count + 1) / 2 : rest.count)
        let restGap: CGFloat = isTwo ? 34 : paired || grouped ? 22 : 14

        let base: [UInt32: CGFloat] = paired || grouped ? [1: 236, 2: 196, 3: 172] : [1: 312, 2: 236, 3: 206]
        var sides = big.map { base[$0.rank] ?? 206 }
        var gap: CGFloat = 30
        var middle: CGFloat = rest.isEmpty ? 0 : 64
        let gaps = CGFloat(max(big.count - 1, 0))
        func total() -> CGFloat {
            head.bottom + sides.reduce(0, +) + gap * gaps + middle + count * side + max(0, count - 1) * restGap + Self.bottom
        }
        let (shortest, tallest) = (Self.heights.lowerBound, Self.heights.upperBound)
        if total() > tallest {
            // 先に間を詰め、足りなければ上の絵を小さくする。
            let slack = (gap - 14) * gaps + max(0, middle - 36)
            let used = slack > 0 ? min(1, (total() - tallest) / slack) : 0
            gap -= (gap - 14) * used
            if middle > 36 { middle -= (middle - 36) * used }
            let over = total() - tallest, sum = sides.reduce(0, +)
            if over > 0 { sides = sides.map { ($0 * (sum - over) / sum).rounded(.down) } }
        }
        if total() < shortest, let first = sides.first {
            let sum = sides.reduce(0, +)
            let grow = min((paired || grouped ? 256 : 440) / first, (sum + shortest - total()) / sum)
            sides = sides.map { ($0 * grow).rounded() }
            if total() < shortest { gap += min(50, (shortest - total()) / max(1, gaps + (rest.isEmpty ? 0 : 1))) }
        }

        let bigTop = head.bottom
        return Plan(height: max(shortest, total())) { [sides, gap, middle] context in
            head.draw(context)
            var y = bigTop
            for (row, size) in zip(big, sides) {
                bigRow(row, y: y, side: size, in: context)
                y += size + gap
            }
            y += middle - gap
            let half = isTwo ? (rest.count + 1) / 2 : rest.count
            for (index, row) in rest.enumerated() {
                // 左の列を上から下、次に右の列。
                let x = Self.margin + (index >= half ? column + gutter : 0)
                restRow(row, name: names[index], x: x, y: y + CGFloat(index % max(half, 1)) * (side + restGap),
                        side: side, facesColumn: isTwo ? nil : facesColumn, in: context)
            }
        }
    }

    /// 1〜3 位のユニット。名前と票を上に、全員の顔をその下に幅いっぱいの 1 行で。
    private func bigUnitRow(_ row: PollCardRow, members: [PollResultShareItem], y: CGFloat, side: CGFloat, in context: CGContext) {
        let x = Self.margin + Self.rankColumn, room = Self.width - Self.margin - x
        let head = (side * 0.36).rounded(), baseline = y + head * 0.72
        let votesSize = max(38, (side * 0.17).rounded())
        let count = votes(row.voteCount)
        text("\(row.rank)", .bold, 50, .white, x: Self.margin, baseline: baseline, in: context)
        let name = self.name(row), left = room - type.width(count, .bold, votesSize) - 28
        text(name, .bold, shrink(name, .bold, (side * 0.27).rounded(), room: left, min: 12), .white, x: x - 2, baseline: baseline, in: context)
        text(count, .bold, votesSize, sub, right: Self.width - Self.margin, baseline: baseline, in: context)
        drawMembers(members, x: x, y: y + head, width: room, height: side - head, in: context)
    }

    private func bigRow(_ row: PollCardRow, y: CGFloat, side: CGFloat, in context: CGContext) {
        if let members = items[row.entityId]?.members, !members.isEmpty {
            return bigUnitRow(row, members: members, y: y, side: side, in: context)
        }
        let middle = y + side / 2
        let faces = self.faces(row.entityId)
        text("\(row.rank)", .bold, 50, .white, x: Self.margin, baseline: middle + 18, in: context)
        drawFaces(faces, x: Self.margin + Self.rankColumn, y: y, side: side, in: context)
        let x = Self.margin + Self.rankColumn + facesWidth(faces, side: side) + 34
        let name = bigName(row, side: side, room: Self.width - Self.margin - x)
        let votesSize = max(38, (side * 0.16).rounded())
        let start = middle - (name.height(1.16, trailing: true) + votesSize * 1.3) / 2
        lines(name, .bold, .white, x: x - 2, baseline: start + name.size * 0.93, step: 1.16, in: context)
        text(votes(row.voteCount), .bold, votesSize, sub, x: x,
             baseline: start + name.height(1.16, trailing: true) + votesSize * 1.02, in: context)
    }

    /// 1〜3 位の名前。1 行に入れば大きく、入らなければ 2〜3 行に折る。ペアは「×」のあとで必ず折る。
    private func bigName(_ row: PollCardRow, side: CGFloat, room: CGFloat) -> Fitted {
        if let pair = pairNames(row.entityId) {
            let two = largest(["\(pair.0) ×", pair.1], .bold, from: (side * 0.29).rounded(), to: 28, room: room)
            if two.fits, two.size >= 44 { return two }
            let split = splitAtSpaces(two.lines)
            return split.count > 2 ? largest(split, .bold, from: (side * 0.24).rounded(), to: 24, room: room) : two
        }
        let text = name(row)
        var fitted = wrap(text, .bold, size: max(56, min(124, side * 0.4)), room: room, min: 0.5, oneLine: 0.72)
        if fitted.size < 44 || !fitted.fits { fitted = fold(text, .bold, size: 64, room: room, rows: 3, min: 24) ?? fitted }
        if fitted.lines.count > 1 { fitted.size = min(fitted.size, side * (fitted.lines.count > 2 ? 0.2 : 0.24)) }
        return fitted
    }

    /// 「エミリー スチュアート ×」を空白で 2 行にする (「×」だけの行は作らない)。
    private func splitAtSpaces(_ lines: [String]) -> [String] {
        lines.flatMap { line -> [String] in
            guard let space = line.firstIndex(of: " "), line.index(after: space) < line.endIndex,
                  line[line.index(after: space)] != "×" else { return [line] }
            return [String(line[..<space]), String(line[line.index(after: space)...])]
        }
    }

    private func restRow(_ row: PollCardRow, name: Fitted, x: CGFloat, y: CGFloat, side: CGFloat, facesColumn: CGFloat?,
                         in context: CGContext) {
        let middle = y + side / 2
        // 2 列のときは票を名前の下に置く。
        let votesBelow = facesColumn == nil
        let faces = self.faces(row.entityId, wide: Self.lineWide)
        text("\(row.rank)", .regular, 36, sub, x: x, baseline: middle + 13, in: context)
        drawFaces(faces, x: x + Self.rankColumn, y: y, side: side, in: context)
        let left = x + Self.rankColumn + (facesColumn ?? facesWidth(faces, side: side)) + 22
        let height = name.height(1.2, trailing: true)
        if votesBelow {
            let votesSize: CGFloat = name.lines.count > 1 ? 30 : 34
            let start = middle - (height + votesSize * 1.25) / 2
            lines(name, .bold, .white, x: left, baseline: start + name.size * 0.95, step: 1.2, in: context)
            text(votes(row.voteCount), .regular, votesSize, sub, x: left, baseline: start + height + votesSize, in: context)
        } else {
            lines(name, .bold, .white, x: left,
                  baseline: middle + name.size * 0.36 - CGFloat(name.lines.count - 1) / 2 * name.size * 1.2, step: 1.2, in: context)
            text(votes(row.voteCount), .regular, 36, sub, right: Self.width - Self.margin, baseline: middle + 13, in: context)
        }
    }

    private func fitAll(_ rows: [PollCardRow], room: CGFloat, size: CGFloat, rows limit: Int, min: CGFloat) -> [Fitted]? {
        let fitted = rows.compactMap { restName($0, size: size, room: room, rows: limit, min: min) }
        return fitted.count == rows.count ? fitted : nil
    }

    /// 4 位からの名前。入らなければ nil。
    private func restName(_ row: PollCardRow, in brandId: String? = nil, size: CGFloat, room: CGFloat, rows: Int, min: CGFloat) -> Fitted? {
        let text = name(row, in: brandId)
        let single = shrink(text, .bold, size, room: room, min: size * 0.84)
        if type.width(text, .bold, single) <= room { return Fitted(size: single, lines: [text]) }
        if let pair = pairNames(row.entityId, in: brandId) {
            let two = largest(["\(pair.0) ×", pair.1], .bold, from: size * 0.9, to: min, room: room)
            if two.fits, two.size >= 24 { return two }
            let split = splitAtSpaces(two.lines)
            if split.count > 2 {
                let three = largest(split, .bold, from: size * 0.72, to: min, room: room)
                if three.fits, three.size > two.size || !two.fits { return three }
            }
            if two.fits { return two }
        }
        let wrapped = wrap(text, .bold, size: size * 0.84, room: room, min: min / (size * 0.84), oneLine: 1)
        if wrapped.fits, wrapped.size >= min, wrapped.lines.count <= rows { return wrapped }
        return fold(text, .bold, size: size * 0.84, room: room, rows: rows, min: min)
    }

    // MARK: - ブランド別 1 位

    private func topsPlan(_ tops: [PollBrandTop]) -> Plan {
        let head = header(heading: image.label)
        return tops.count <= 3 ? topsList(tops, head: head) : topsGrid(tops, head: head)
    }

    /// 1 位の絵。同票の 2 つも重ねずに並べる (ユニットは組ごとに分ける)。
    private func topFaces(_ top: PollBrandTop) -> Faces {
        let all = top.entityIds.map { faces($0, in: top.brandId) }
        return Faces(groups: all.flatMap(\.groups), wide: all.contains { $0.wide != nil } ? Self.bigWide : nil)
    }

    private func topNames(_ top: PollBrandTop) -> [String] {
        let names = top.entityIds.map { items[$0]?.led(by: top.brandId).name ?? "" }
        guard names.count > 1 else { return names }
        return [names[0], top.moreLabel ?? names[1]]
    }

    /// 3 ブランドまでは縦に並べる。
    private func topsList(_ tops: [PollBrandTop], head: Header) -> Plan {
        // ユニットは枠の中に並べるので、1 つの絵と数える。
        let most = tops.map { top in
            let faces = topFaces(top)
            return faces.wide == nil ? faces.items.count : 1
        }.max() ?? 1
        let side: CGFloat = most == 1 ? 260 : most == 2 ? 200 : 120
        let top = head.bottom + 8
        let free = Self.heights.lowerBound - Self.bottom - top - side * CGFloat(tops.count)
        let gap = min(96, max(44, free / CGFloat(max(tops.count, 1))))
        let height = top + side * CGFloat(tops.count) + gap * CGFloat(max(tops.count - 1, 0)) + Self.bottom
        return Plan(height: max(Self.heights.lowerBound, height)) { context in
            head.draw(context)
            for (index, entry) in tops.enumerated() {
                let y = top + CGFloat(index) * (side + gap)
                let faces = topFaces(entry)
                drawFaces(faces, x: Self.margin, y: y, side: side, in: context)
                let x = Self.margin + facesWidth(faces, side: side) + 34
                let room = Self.width - Self.margin - x
                let names = topNames(entry)
                let name = names.count == 1
                    ? wrapOrFold(names[0], size: 64, room: room, min: 28)
                    : largest(names, .bold, from: 46, to: 20, room: room)
                let tall = 30 * 1.5 + name.height(1.18, trailing: true) + 40 * 1.3
                let start = y + (side - tall) / 2
                text(entry.label, .bold, shrink(entry.label, .bold, 30, room: room, min: 18), sub, x: x, baseline: start + 28, in: context)
                lines(name, .bold, .white, x: x - 2, baseline: start + 45 + name.size * 0.95, step: 1.18, in: context)
                text(votes(entry.voteCount), .regular, 38, sub, x: x,
                     baseline: start + 45 + name.height(1.18, trailing: true) + 40, in: context)
            }
        }
    }

    private func topsGrid(_ tops: [PollBrandTop], head: Header) -> Plan {
        let paired = tops.contains { $0.entityIds.contains { !(items[$0]?.partners.isEmpty ?? true) } }
        let columns = paired || tops.count == 4 ? 2 : tops.count <= 9 ? 3 : 4
        let gutter: CGFloat = columns == 2 ? 48 : 34
        let column = ((Self.inner - gutter * CGFloat(columns - 1)) / CGFloat(columns)).rounded(.down)
        let nameSize: CGFloat = columns == 4 ? 32 : 42

        struct Slot {
            let top: PollBrandTop
            let faces: Faces
            let name: Fitted
        }
        let rows: [[Slot]] = stride(from: 0, to: tops.count, by: columns).map { start in
            tops[start..<min(start + columns, tops.count)].map { top in
                let names = topNames(top)
                let fitted = names.count > 1
                    ? largest(names, .bold, from: nameSize * 0.86, to: 18, room: column)
                    : gridName(names.first ?? "", size: nameSize, room: column)
                return Slot(top: top, faces: topFaces(top), name: fitted)
            }
        }
        /// 絵を除いた 1 段の高さ (ブランド名・名前・票)。
        func textHeight(_ row: [Slot]) -> CGFloat {
            44 + 14 + (row.map { $0.name.height(1.16, trailing: true) }.max() ?? 0) + 46
        }
        let widest = column
        // ユニットは列の幅いっぱいの 1 行に並べる。
        func natural(_ faces: Faces) -> CGFloat {
            guard faces.wide != nil else { return facesSide(faces.items.count, room: widest) }
            let room = groupRoom(faces, width: widest)
            return faces.groups.map { CGFloat(faceRow($0, width: room, height: widest).side) }.max() ?? 0
        }
        let photos = rows.map { row in row.map { natural($0.faces) }.max() ?? 0 }
        let gap: CGFloat = 52
        let fixed = head.bottom + rows.map(textHeight).reduce(0, +) + gap * CGFloat(rows.count - 1) + Self.bottom
        // 高さに入らないときは絵を小さくする。
        let limit = (Self.heights.upperBound - fixed) / CGFloat(rows.count)
        let capped = photos.map { min($0, max(90, photos.reduce(0, +) + fixed > Self.heights.upperBound ? limit : $0)) }
        let height = fixed + capped.reduce(0, +)
        let spare = max(0, Self.heights.lowerBound - height) / CGFloat(rows.count)

        return Plan(height: max(Self.heights.lowerBound, height)) { context in
            head.draw(context)
            var y = head.bottom
            for (index, row) in rows.enumerated() {
                for (slotIndex, slot) in row.enumerated() {
                    let x = Self.margin + CGFloat(slotIndex) * (column + gutter)
                    text(slot.top.label, .bold, shrink(slot.top.label, .bold, 28, room: column, min: 16), sub, x: x, baseline: y + 26, in: context)
                    let side = min(natural(slot.faces), capped[index])
                    let faces = Faces(groups: slot.faces.groups, wide: slot.faces.wide.map { _ in column / max(side, 1) })
                    drawFaces(faces, x: x, y: y + 44, side: side, in: context)
                    let start = y + 44 + side + 14
                    lines(slot.name, .bold, .white, x: x, baseline: start + slot.name.size * 0.86, step: 1.16, in: context)
                    text(votes(slot.top.voteCount), .regular, 32, sub, x: x,
                         baseline: start + slot.name.height(1.16, trailing: true) + 32, in: context)
                }
                y += textHeight(row) + capped[index] + gap + min(spare, 60)
            }
        }
    }

    private func gridName(_ text: String, size: CGFloat, room: CGFloat) -> Fitted {
        let single = shrink(text, .bold, size, room: room, min: size * 0.72)
        if type.width(text, .bold, single) <= room { return Fitted(size: single, lines: [text]) }
        return fold(text, .bold, size: size * 0.76, room: room, rows: 2, min: 20) ?? squeeze(text, .bold, 20, room: room)
    }

    // MARK: - ブランド別まとめ

    private func digestPlan(_ brands: [PollDigestBrand]) -> Plan {
        let head = header(heading: image.label)
        let paired = brands.contains { $0.rows.contains { !(items[$0.entityId]?.partners.isEmpty ?? true) } }
        let gutter: CGFloat = 52
        let column = (Self.inner - gutter) / 2
        let blocks = stride(from: 0, to: brands.count, by: 2).map { Array(brands[$0..<min($0 + 2, brands.count)]) }
        let (firstRow, otherRow): (CGFloat, CGFloat) = paired ? (112, 96) : (108, 84)
        func blockHeight(_ brand: PollDigestBrand) -> CGFloat {
            56 + brand.rows.indices.reduce(0) { $0 + ($1 == 0 ? firstRow : otherRow) }
        }
        let tall = blocks.map { $0.map(blockHeight).max() ?? 0 }
        let gap: CGFloat = 40
        let natural = tall.reduce(0, +) + gap * CGFloat(max(blocks.count - 1, 0))
        let available = Self.heights.upperBound - head.bottom - Self.bottom
        let k = min(1, available / natural)
        let height = head.bottom + natural * k + Self.bottom
        let spare = min(60, max(0, Self.heights.lowerBound - height) / CGFloat(max(blocks.count, 1)))

        return Plan(height: max(Self.heights.lowerBound, height)) { context in
            head.draw(context)
            var y = head.bottom
            for (index, pair) in blocks.enumerated() {
                for (side, brand) in pair.enumerated() {
                    let x = Self.margin + CGFloat(side) * (column + gutter)
                    text(brand.label, .bold, shrink(brand.label, .bold, 30 * k, room: column, min: 16), sub, x: x, baseline: y + 26 * k, in: context)
                    fill(CGRect(x: x, y: y + 42 * k, width: column, height: 2), .white.withAlphaComponent(0.2), in: context)
                    var rowTop = y + 56 * k
                    // 名前の頭を、そのブランドでいちばん幅の広い絵にそろえる (人数の違うユニット)。
                    let large = ((paired ? 84 : 92) * k).rounded()
                    let facesColumn = brand.rows.map { facesWidth(faces($0.entityId, in: brand.brandId, wide: Self.smallWide), side: large) }.max() ?? 0
                    for (rank, row) in brand.rows.enumerated() {
                        let rowHeight = (rank == 0 ? firstRow : otherRow) * k
                        digestRow(row, in: brand.brandId, isFirst: rank == 0, paired: paired, facesColumn: facesColumn, x: x, y: rowTop, width: column, height: rowHeight, k: k, in: context)
                        rowTop += rowHeight
                    }
                }
                y += tall[index] * k + gap * k + spare
            }
        }
    }

    private func digestRow(_ row: PollCardRow, in brandId: String, isFirst: Bool, paired: Bool, facesColumn column: CGFloat, x: CGFloat, y: CGFloat, width: CGFloat,
                           height: CGFloat, k: CGFloat, in context: CGContext) {
        let weight: DailyPollTypesetter.Weight = .bold
        // 2 位・3 位の絵は 1 位の絵の幅の真ん中に置き、名前の頭をそろえる。
        let (large, small): (CGFloat, CGFloat) = paired ? (84, 66) : (92, 70)
        let side = ((isFirst ? large : small) * k).rounded()
        let faces = self.faces(row.entityId, in: brandId, wide: Self.smallWide)
        let middle = y + height / 2
        drawFaces(faces, x: x + (column - facesWidth(faces, side: side)) / 2, y: middle - side / 2, side: side, in: context)
        let count = "\(row.voteCount)"
        let countSize: CGFloat = (isFirst ? 36 : 32) * k
        text(count, isFirst ? .bold : .regular, countSize, sub, right: x + width, baseline: middle + countSize * 0.36, in: context)
        let left = x + column + 16
        let room = x + width - type.width(count, .bold, countSize) - 14 - left
        let size: CGFloat = (isFirst ? (paired ? 33 : 40) : (paired ? 30 : 35)) * k
        let fitted = restName(row, in: brandId, size: size, room: room, rows: 2, min: 18) ?? squeeze(name(row, in: brandId), weight, 18, room: room)
        lines(fitted, weight, .white.withAlphaComponent(isFirst ? 1 : 0.92), x: left,
              baseline: middle + fitted.size * 0.36 - CGFloat(fitted.lines.count - 1) / 2 * fitted.size * 1.2, step: 1.2, in: context)
    }

    // MARK: - コメント

    private struct CommentBlock {
        let body: Fitted
        let faces: Faces
        let by: [String]
        let side: CGFloat
        let x: CGFloat
        let height: CGFloat
    }

    /// 文は途中で切らない。入る中でいちばん大きい字にする。
    private func commentsPlan(_ comments: [PollCardComment]) -> Plan {
        let head = header(heading: image.card.kicker)
        let only = comments.count == 1
        let sizes: [CGFloat] = [60, 56, 52, 48, 42, 38, 35, 32, 29, 26, 23, 20]
            .filter { $0 <= (only ? 60 : comments.count == 2 ? 52 : comments.count == 3 ? 42 : 38) }
        let side: CGFloat = only ? 240 : comments.count == 2 ? 160 : 124
        let least: CGFloat = 56
        var blocks: [CommentBlock] = []
        for size in sizes {
            blocks = comments.map { commentBlock($0, size: size, side: side, isOnly: only) }
            let total = head.bottom + blocks.map(\.height).reduce(0, +) + least * CGFloat(comments.count - 1) + Self.bottom
            if total <= Self.heights.upperBound { break }
        }
        let used = blocks.map(\.height).reduce(0, +)
        let gaps = CGFloat(max(comments.count - 1, 0))
        let free = Self.heights.lowerBound - head.bottom - Self.bottom - used
        let gap = gaps > 0 ? min(160, max(least, free / (gaps + 0.5))) : 0
        let height = head.bottom + used + gap * gaps + Self.bottom
        // 1 件だけのときは、余った高さの上寄りに置く。
        let start = head.bottom + (only ? max(0, free) * 0.3 : 8)
        return Plan(height: max(Self.heights.lowerBound, height)) { context in
            head.draw(context)
            var y = start
            for (index, block) in blocks.enumerated() {
                if index > 0 {
                    fill(CGRect(x: Self.margin, y: y - gap / 2, width: Self.inner, height: 2), .white.withAlphaComponent(0.16), in: context)
                }
                draw(block, y: y, isOnly: only, in: context)
                y += block.height + gap
            }
        }
    }

    private func commentBlock(_ comment: PollCardComment, size: CGFloat, side full: CGFloat, isOnly: Bool) -> CommentBlock {
        // 投票先を伏せるお題と、引けなかった投票先では絵を置かない。
        let faces = comment.entityId.flatMap { items[$0] == nil ? nil : self.faces($0, wide: isOnly ? Self.lineWide : Self.smallWide) }
            ?? Faces(groups: [], wide: nil)
        let side: CGFloat = faces.items.isEmpty ? 0 : full
        let x = Self.margin + (isOnly || faces.items.isEmpty ? 0 : facesWidth(faces, side: side) + 34)
        let room = Self.width - Self.margin - x
        let rows = comment.body.components(separatedBy: .newlines).flatMap { paragraph($0, .bold, size: size, room: room) }
        let body = Fitted(size: size, lines: rows)
        var by = [comment.authorName]
        if let id = comment.entityId, let voted = items[id] {
            let label = String(localized: L10n.Polls.resultShareVotedFor(name: voted.name))
            let joined = "\(comment.authorName) \(label)"
            by = type.width(joined, .regular, 28) <= room ? [joined]
                : [comment.authorName, label.trimmingCharacters(in: CharacterSet(charactersIn: " ・·"))]
        }
        let text = body.height(1.42, trailing: true) + 8 + CGFloat(by.count) * 38
        return CommentBlock(body: body, faces: faces, by: by, side: side, x: x,
                            height: isOnly ? side + (side > 0 ? 44 : 0) + text : max(side, text))
    }

    private func draw(_ block: CommentBlock, y: CGFloat, isOnly: Bool, in context: CGContext) {
        drawFaces(block.faces, x: Self.margin, y: y, side: block.side, in: context)
        let top = y + (isOnly && block.side > 0 ? block.side + 44 : 0)
        lines(block.body, .bold, .white, x: block.x, baseline: top + block.body.size * 0.98, step: 1.42, in: context)
        var baseline = top + block.body.height(1.42, trailing: true) + 8 + 26
        for line in block.by {
            let size = shrink(line, .regular, 28, room: Self.width - Self.margin - block.x, min: 16)
            text(line, .regular, size, sub, x: block.x, baseline: baseline, in: context)
            baseline += 38
        }
    }

    // MARK: - 候補の絵と名前

    /// `brandId` はブランド別 1 位・まとめのブランド (ペアのそのブランドの子を先に出す)。
    private func name(_ row: PollCardRow, in brandId: String? = nil) -> String { items[row.entityId]?.led(by: brandId).name ?? "" }
    private func votes(_ count: UInt32) -> String { "\(count)\(unit)" }

    /// 候補 1 つぶんの絵。`wide` が無ければ同じ大きさで横 1 列、あれば高さの `wide` 倍の幅の 1 行に、入らない分は重ねて並べる (ユニット)。
    /// `groups` は候補ごとの絵。同票の 2 ユニットは 2 つになり、枠を分けて間を空ける (1 つの大きなユニットに見せない)。
    private struct Faces {
        let groups: [[PollResultShareItem]]
        let wide: CGFloat?

        var items: [PollResultShareItem] { groups.flatMap { $0 } }
    }

    /// 同票のユニットの間。
    private static let groupGap: CGFloat = 28

    /// 枠の幅 `width` のうち、1 組が使える幅。
    private func groupRoom(_ faces: Faces, width: CGFloat) -> CGFloat {
        let count = CGFloat(max(faces.groups.count, 1))
        return (width - Self.groupGap * (count - 1)) / count
    }

    /// 1 組を並べたときに実際に使う幅。
    private func groupWidth(_ group: [PollResultShareItem], width: CGFloat, height: CGFloat) -> CGFloat {
        CGFloat(faceRow(group, width: width, height: height).width)
    }

    private func faceRow(_ group: [PollResultShareItem], width: CGFloat, height: CGFloat) -> UnitFaceRow {
        unitFaceRow(count: UInt32(group.count), width: Double(width), height: Double(height))
    }

    /// 並べる絵。ペアは 2 人 (左が先の名前)、ユニットは全員。
    private func faces(_ id: String, in brandId: String? = nil, wide: CGFloat = PollSharePoster.bigWide) -> Faces {
        guard let item = items[id]?.led(by: brandId) else { return Faces(groups: [[PollResultShareItem(name: "", seed: nil)]], wide: nil) }
        if !item.members.isEmpty { return Faces(groups: [item.members], wide: wide) }
        return Faces(groups: [item.partners.isEmpty ? [item] : item.partners], wide: nil)
    }

    private func pairNames(_ id: String, in brandId: String? = nil) -> (String, String)? {
        guard let partners = items[id]?.led(by: brandId).partners, partners.count == 2 else { return nil }
        return (partners[0].name, partners[1].name)
    }

    private func faceGap(_ side: CGFloat) -> CGFloat { max(6, (side * 0.045).rounded()) }

    private func facesWidth(_ faces: Faces, side: CGFloat) -> CGFloat {
        if let wide = faces.wide {
            let room = groupRoom(faces, width: side * wide)
            return faces.groups.map { groupWidth($0, width: room, height: side) }.reduce(0, +)
                + Self.groupGap * CGFloat(max(faces.groups.count - 1, 0))
        }
        let count = faces.items.count
        return CGFloat(count) * side + CGFloat(max(count - 1, 0)) * faceGap(side)
    }

    /// 幅いっぱいに並べたときの 1 枚の大きさ。
    private func facesSide(_ count: Int, room: CGFloat) -> CGFloat {
        let n = CGFloat(max(count, 1))
        return min(440, ((room - (n - 1) * 10) / n).rounded(.down))
    }

    private func drawFaces(_ faces: Faces, x: CGFloat, y: CGFloat, side: CGFloat, in context: CGContext) {
        if let wide = faces.wide {
            let room = groupRoom(faces, width: side * wide)
            var left = x
            for group in faces.groups {
                drawMembers(group, x: left, y: y, width: room, height: side, in: context)
                left += groupWidth(group, width: room, height: side) + Self.groupGap
            }
            return
        }
        for (index, face) in faces.items.enumerated() {
            visual(face, x: x + CGFloat(index) * (side + faceGap(side)), y: y, side: side, radius: min(14, side * 0.1), in: context)
        }
    }

    /// ユニットの全員を 1 行に。入らない分だけ重ね、左の人ほど手前に置く。余った高さは上下に分ける。
    private func drawMembers(_ members: [PollResultShareItem], x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat, in context: CGContext) {
        let row = faceRow(members, width: width, height: height)
        let side = CGFloat(row.side), edge = CGFloat(row.edge), top = y + (height - side) / 2, radius = min(14, side * 0.1)
        for (index, member) in members.enumerated().reversed() {
            let left = x + CGFloat(index) * CGFloat(row.step)
            if edge > 0 {
                let frame = CGRect(x: left, y: top, width: side, height: side).insetBy(dx: -edge, dy: -edge)
                context.setFillColor(ground.cgColor)
                context.addPath(UIBezierPath(roundedRect: frame, cornerRadius: radius + edge).cgPath)
                context.fillPath()
            }
            // 写真の無い人は、その人の色の地に頭の字。
            let fill = member.image == nil && member.seed != nil ? Self.color(sharePosterColors(seed: member.seed).tile) : tile
            visual(member, x: left, y: top, side: side, radius: radius, ground: fill, in: context)
        }
    }

    /// 絵は上寄せで切る (縦長の写真で顔が切れにくい)。絵が無ければ、ライブは日付、ほかは名前の頭の字。
    private func visual(_ item: PollResultShareItem, x: CGFloat, y: CGFloat, side: CGFloat, radius: CGFloat, ground: UIColor? = nil,
                        in context: CGContext) {
        if !item.members.isEmpty {
            drawMembers(item.members, x: x, y: y, width: side, height: side, in: context)
            return
        }
        if item.partners.count == 2 {
            let half = (side - faceGap(side / 2)) / 2
            drawFaces(Faces(groups: [item.partners], wide: nil), x: x, y: y + (side - half) / 2, side: half, in: context)
            return
        }
        let frame = CGRect(x: x, y: y, width: side, height: side)
        context.saveGState()
        context.addPath(UIBezierPath(roundedRect: frame, cornerRadius: radius).cgPath)
        context.clip()
        defer { context.restoreGState() }
        if let image = item.image, image.size.width > 0, image.size.height > 0 {
            context.interpolationQuality = .high
            let scale = max(side / image.size.width, side / image.size.height)
            let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            image.draw(in: CGRect(x: x + (side - size.width) / 2, y: y, width: size.width, height: size.height))
            return
        }
        fill(frame, ground ?? tile, in: context)
        let ink = UIColor.white.withAlphaComponent(0.9)
        if let date = item.stubDate {
            text(date.month, .bold, side * 0.2, ink, center: x + side / 2, baseline: y + side * 0.34, in: context)
            text(date.day, .bold, side * 0.42, ink, center: x + side / 2, baseline: y + side * 0.76, in: context)
        } else if let first = item.name.first {
            text(String(first), .bold, side * 0.42, ink, center: x + side / 2, baseline: y + side * 0.65, in: context)
        }
    }

    // MARK: - 字を組む

    /// 大きさの決まった字。
    private struct Fitted {
        var size: CGFloat
        var lines: [String]
        var fits = true

        /// 行の高さの合計。`trailing` は最後の行の下の間も含める。
        func height(_ step: CGFloat, trailing: Bool = false) -> CGFloat {
            size * step * CGFloat(lines.count) - (trailing ? 0 : size * (step - 1))
        }
    }

    /// `room` に入るところまで小さくした大きさ (`min` より下げない)。
    private func shrink(_ text: String, _ weight: DailyPollTypesetter.Weight, _ size: CGFloat, room: CGFloat, min: CGFloat) -> CGFloat {
        let width = type.width(text, weight, size)
        return width <= room ? size : max(min, (size * room / width * 2).rounded(.down) / 2)
    }

    /// 1 行に、入るまで小さくする。最後の手段。
    private func squeeze(_ text: String, _ weight: DailyPollTypesetter.Weight, _ size: CGFloat, room: CGFloat) -> Fitted {
        Fitted(size: shrink(text, weight, size, room: room, min: 8), lines: [text])
    }

    /// 決まった行を、全部が入るいちばん大きい字で。
    private func largest(_ lines: [String], _ weight: DailyPollTypesetter.Weight, from: CGFloat, to: CGFloat, room: CGFloat) -> Fitted {
        let size = lines.map { shrink($0, weight, from, room: room, min: to) }.min() ?? from
        return Fitted(size: size, lines: lines, fits: lines.allSatisfy { type.width($0, weight, size) <= room + 1 })
    }

    /// 題と主役の名前。2 行まで、とても長いときだけ 3 行。
    private func title(_ text: String, size: CGFloat, room: CGFloat, min: CGFloat) -> Fitted {
        wrapOrFold(text, size: size, room: room, min: min)
    }

    private func wrapOrFold(_ text: String, size: CGFloat, room: CGFloat, min: CGFloat) -> Fitted {
        // 「Kアリー / ナ」のように語の途中で折るのは、3 行でも入らないときだけ。
        let natural = wrap(text, .bold, size: size, room: room, min: min / size, oneLine: 0.8, naturalOnly: true)
        if natural.fits, natural.size > min + 1 { return natural }
        if let three = fold(text, .bold, size: size * 0.8, room: room, rows: 3, min: min * 0.7) { return three }
        let broken = wrap(text, .bold, size: size, room: room, min: min / size, oneLine: 0.8)
        if broken.fits, broken.size > min + 1 { return broken }
        return fold(text, .bold, size: min * 0.7, room: room, rows: 5, min: min * 0.45)
            ?? squeeze(text, .bold, min, room: room)
    }

    /// 1 行 (`oneLine` 倍まで小さくしてよい) か、ことばの切れ目で 2 行。どちらも入らなければ `fits` が false。
    private func wrap(_ text: String, _ weight: DailyPollTypesetter.Weight, size: CGFloat, room: CGFloat, min: CGFloat, oneLine: CGFloat,
                      naturalOnly: Bool = false) -> Fitted {
        let single = type.width(text, weight, 100) / 100
        if single * size * oneLine <= room { return Fitted(size: shrink(text, weight, size, room: room, min: size * oneLine), lines: [text]) }
        // 幅は大きさに比例するので、1 度だけ測る。
        let breaks = sharePosterText(text: text).breaks.map { candidate in
            (lines: [candidate.head, candidate.tail], penalty: CGFloat(candidate.penalty),
             width: max(type.width(candidate.head, weight, 100), type.width(candidate.tail, weight, 100)) / 100)
        }
        // ことばの切れ目で折れるなら、少し小さくなってもそちらを選ぶ。
        for limit in naturalOnly ? [0.1, 0.3] : [0.1, 0.3, CGFloat.infinity] {
            var current = size
            while current >= size * (limit.isFinite ? max(min, 0.6) : min) {
                let best = breaks.filter { $0.width * current <= room && $0.penalty <= limit }
                    .map { (lines: $0.lines, cost: $0.width * current / room + $0.penalty) }
                    .min { $0.cost < $1.cost }
                if let best { return Fitted(size: current, lines: best.lines) }
                current -= 2
            }
        }
        return Fitted(size: size * min, lines: [text], fits: single * size * min <= room)
    }

    /// 語の途中で切らずに、`rows` 行までに折る。入らなければ nil。
    private func fold(_ text: String, _ weight: DailyPollTypesetter.Weight, size: CGFloat, room: CGFloat, rows: Int, min: CGFloat) -> Fitted? {
        let pieces = sharePosterText(text: text).pieces
        var current = size
        while current >= min {
            let lines = pack(pieces, weight, size: current, room: room)
            if lines.count <= rows, lines.allSatisfy({ type.width($0, weight, current) <= room }) {
                return Fitted(size: current, lines: lines)
            }
            current -= 2
        }
        return nil
    }

    /// コメントの 1 段落。文節のような切れ目で折り、それで幅を超える所は語で、1 語で幅を超える所 (長い英数字など) は字で折る。
    private func paragraph(_ text: String, _ weight: DailyPollTypesetter.Weight, size: CGFloat, room: CGFloat) -> [String] {
        var phrases: [String] = []
        for phrase in DailyPollRowLayout.pieces(text) {
            // 「盛り / 上がり」は 1 語なので離さない。
            if let last = phrases.last, last.count == 2, let end = last.last, "りきちみびぎけげせべめれえっ".contains(end) {
                phrases[phrases.count - 1] += phrase
            } else {
                phrases.append(phrase)
            }
        }
        let pieces = phrases.flatMap { phrase -> [String] in
            guard type.width(phrase, weight, size) > room else { return [phrase] }
            return sharePosterText(text: phrase).pieces.flatMap { piece -> [String] in
                type.width(piece, weight, size) <= room ? [piece] : piece.map { String($0) }
            }
        }
        let lines = pack(pieces, weight, size: size, room: room)
        return lines.isEmpty ? [""] : lines
    }

    private func pack(_ pieces: [String], _ weight: DailyPollTypesetter.Weight, size: CGFloat, room: CGFloat) -> [String] {
        var lines: [String] = []
        var line = ""
        for piece in pieces {
            let next = line + piece
            if !line.isEmpty, type.width(next.trimmingCharacters(in: .whitespaces), weight, size) > room {
                lines.append(line.trimmingCharacters(in: .whitespaces))
                line = piece
            } else {
                line = next
            }
        }
        if !line.isEmpty { lines.append(line.trimmingCharacters(in: .whitespaces)) }
        return lines
    }

    // MARK: - 描く

    private func lines(_ fitted: Fitted, _ weight: DailyPollTypesetter.Weight, _ color: UIColor, x: CGFloat, baseline: CGFloat,
                       step: CGFloat, in context: CGContext) {
        for (index, line) in fitted.lines.enumerated() {
            text(line, weight, fitted.size, color, x: x, baseline: baseline + CGFloat(index) * fitted.size * step, in: context)
        }
    }

    private func text(_ string: String, _ weight: DailyPollTypesetter.Weight, _ size: CGFloat, _ color: UIColor,
                      x: CGFloat, baseline: CGFloat, in context: CGContext) {
        context.saveGState()
        // 画像の座標は下向き、CoreText は上向きなので、字だけ上下を返す。
        context.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        context.textPosition = CGPoint(x: x, y: baseline)
        CTLineDraw(type.line(string, weight, size, color: color.cgColor), context)
        context.restoreGState()
    }

    private func text(_ string: String, _ weight: DailyPollTypesetter.Weight, _ size: CGFloat, _ color: UIColor,
                      right: CGFloat, baseline: CGFloat, in context: CGContext) {
        text(string, weight, size, color, x: right - type.width(string, weight, size), baseline: baseline, in: context)
    }

    private func text(_ string: String, _ weight: DailyPollTypesetter.Weight, _ size: CGFloat, _ color: UIColor,
                      center: CGFloat, baseline: CGFloat, in context: CGContext) {
        text(string, weight, size, color, x: center - type.width(string, weight, size) / 2, baseline: baseline, in: context)
    }

    private func fill(_ rect: CGRect, _ color: UIColor, in context: CGContext) {
        context.setFillColor(color.cgColor)
        context.fill(rect)
    }

    private static func color(_ c: ThemeRgb) -> UIColor {
        UIColor(red: CGFloat(c.r), green: CGFloat(c.g), blue: CGFloat(c.b), alpha: 1)
    }
}
