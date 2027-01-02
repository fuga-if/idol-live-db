import CoreText
import UIKit

/// お題の一覧を 1200×1600 の画像 1 枚に描く (1 列、書体は LINE Seed JP)。
///
/// 核の言葉を特大で左に置き、続きをその右に小さく置く。前置きがある題だけ、核の上に小さく載せる。
/// どの言葉を大きくするかはコアの `dailyPollPost` が決め、ここは字の大きさと折り返しだけを決める。
///
/// 毎朝の画像を作る `tools/daily_polls/draw.py` と同じ見た目にする (直すときは両方)。字の幅を測って
/// 大きさを決めるため、SwiftUI ではなく CoreText で描く。
struct DailyPollImageRenderer {
    static let size = CGSize(width: 1200, height: 1600)

    private static let margin: CGFloat = 48
    private static let header: CGFloat = 132
    private static let footer: CGFloat = 76
    /// 締切の時刻の列の幅。
    private static let closingColumn: CGFloat = 118

    private static let ink = color(0x17151C)
    private static let subInk = color(0x5D5866)
    private static let line = color(0xDCD8E0)
    private static let headerNote = color(0xD8D4DE)
    private static let song = color(0x1F55C4)
    private static let other = color(0xD0243A)
    private static let white = color(0xFFFFFF)

    private let type: DailyPollTypesetter
    private let logo: UIImage?

    init?(fonts: DailyPollFontFiles) {
        guard let type = DailyPollTypesetter(fonts: fonts) else { return nil }
        self.type = type
        logo = UIImage(named: "logo_mark")
    }

    /// 書体を用意して、画像を裏で描く。`sheets` と同じ並びで返す。
    static func render(_ sheets: [DailyPollSheet]) async throws -> [UIImage] {
        let fonts = try await DailyPollFontStore.prepare()
        return try await Task.detached(priority: .userInitiated) {
            guard let renderer = DailyPollImageRenderer(fonts: fonts) else { throw CocoaError(.fileReadCorruptFile) }
            return sheets.map(renderer.image(for:))
        }.value
    }

    func image(for sheet: DailyPollSheet) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: Self.size, format: format).image { context in
            draw(sheet, in: context.cgContext)
        }
    }

    // MARK: - 1 枚

    private func draw(_ sheet: DailyPollSheet, in context: CGContext) {
        let (width, height) = (Self.size.width, Self.size.height)
        let (margin, header) = (Self.margin, Self.header)
        fill(CGRect(origin: .zero, size: Self.size), Self.white, in: context)

        fill(CGRect(x: 0, y: 0, width: width, height: header), Self.ink, in: context)
        text(sheet.title, .extraBold, 76, Self.white, x: margin, baseline: header / 2 + 28, in: context)
        if let note = sheet.note {
            let x = margin + type.width(sheet.title, .extraBold, 76) + 28
            text(note, .regular, 34, Self.headerNote, x: x, baseline: header / 2 + 26, in: context)
        }
        text(sheet.dateLabel, .bold, 56, Self.white, right: width - margin, baseline: header / 2 + 22, in: context)

        let bottom = height - Self.footer
        let rowHeight = (bottom - header) / CGFloat(max(sheet.rows.count, 1))
        for (index, row) in sheet.rows.enumerated() {
            let y = header + CGFloat(index) * rowHeight
            if index > 0 {
                fill(CGRect(x: margin, y: y - 1, width: width - margin * 2, height: 2), Self.line, in: context)
            }
            draw(row, y: y, height: rowHeight, in: context)
        }

        fill(CGRect(x: 0, y: bottom - 2, width: width, height: 4), Self.ink, in: context)
        let middle = height - Self.footer / 2
        logo?.draw(in: CGRect(x: margin, y: middle - 21, width: 42, height: 42))
        text("アイドルライブDB", .bold, 32, Self.ink, x: 102, baseline: middle + 12, in: context)
        text("idollivedb.fugaapp.site/polls", .regular, 29, Self.subInk, right: width - margin, baseline: middle + 11, in: context)
    }

    // MARK: - 1 行

    private func draw(_ row: DailyPollRow, y: CGFloat, height: CGFloat, in context: CGContext) {
        let right = Self.size.width - Self.margin - (row.closing == nil ? 0 : Self.closingColumn)
        let layout = DailyPollRowLayout(row, height: height, left: Self.margin, right: right, type: type)
        let (size, sub) = (layout.size, layout.sub)
        let above = row.before.isEmpty ? 0 : sub
        let base = y + (height - (above + size * 0.86)) / 2 + above + size * 0.81
        if !row.before.isEmpty {
            text(row.before, .regular, sub * 0.86, Self.ink, x: Self.margin, baseline: base - size * 0.93, in: context)
        }
        // 字の左の余白を詰めて、行の頭をそろえる (開きかっこは左半分が空いている)。
        let inset: CGFloat = DailyPollRowLayout.startsWithBracket(layout.word) ? 0.45 : 0.03
        text(layout.word, .extraBold, size, row.isSong ? Self.song : Self.other,
             x: Self.margin - size * inset, baseline: base, in: context)
        if layout.lines.count == 1 {
            text(layout.lines[0], .regular, sub, Self.ink, x: layout.x, baseline: base - size * 0.03, in: context)
        } else {
            for (index, line) in layout.lines.enumerated() {
                let offset = (CGFloat(index) - CGFloat(layout.lines.count - 1) / 2) * sub * 1.22
                text(line, .regular, sub, Self.ink, x: layout.x,
                     baseline: base - size * 0.39 + offset + sub * 0.37, in: context)
            }
        }
        if let closing = row.closing {
            text(closing, .bold, 32, Self.subInk, right: Self.size.width - Self.margin, baseline: base - size * 0.03, in: context)
        }
    }

    // MARK: - 描く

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

    private func fill(_ rect: CGRect, _ color: UIColor, in context: CGContext) {
        context.setFillColor(color.cgColor)
        context.fill(rect)
    }

    private static func color(_ hex: UInt32) -> UIColor {
        UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

// MARK: - 字を組む

/// LINE Seed JP の 3 つの太さで 1 行の字を組む。かなの字詰め (palt) を使う。
/// 書体に無い字 (絵文字など) は OS が端末の書体で補う。
final class DailyPollTypesetter {
    enum Weight: Hashable { case regular, bold, extraBold }

    private struct FontKey: Hashable {
        let weight: Weight
        let size: CGFloat
    }

    private let descriptors: [Weight: CTFontDescriptor]
    private var fonts: [FontKey: CTFont] = [:]

    init?(fonts files: DailyPollFontFiles) {
        guard let regular = Self.descriptor(files.regular),
              let bold = Self.descriptor(files.bold),
              let extraBold = Self.descriptor(files.extraBold) else { return nil }
        descriptors = [.regular: regular, .bold: bold, .extraBold: extraBold]
    }

    /// 2 つの太さだけで組む画像 (お題の結果のシェア) 用。特太は太字で代える。
    init?(regular: URL, bold: URL) {
        guard let regular = Self.descriptor(regular), let bold = Self.descriptor(bold) else { return nil }
        descriptors = [.regular: regular, .bold: bold, .extraBold: bold]
    }

    func width(_ string: String, _ weight: Weight, _ size: CGFloat) -> CGFloat {
        CGFloat(CTLineGetTypographicBounds(line(string, weight, size, color: nil), nil, nil, nil))
    }

    func line(_ string: String, _ weight: Weight, _ size: CGFloat, color: CGColor?) -> CTLine {
        var attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font(weight, size),
        ]
        if let color {
            attributes[NSAttributedString.Key(kCTForegroundColorAttributeName as String)] = color
        }
        return CTLineCreateWithAttributedString(NSAttributedString(string: string, attributes: attributes))
    }

    private func font(_ weight: Weight, _ size: CGFloat) -> CTFont {
        let key = FontKey(weight: weight, size: size)
        if let font = fonts[key] { return font }
        // descriptors は 3 つの太さ全部をどちらの init でも入れている。
        let font = CTFontCreateWithFontDescriptor(descriptors[weight]!, size, nil)
        fonts[key] = font
        return font
    }

    private static func descriptor(_ file: URL) -> CTFontDescriptor? {
        guard let found = CTFontManagerCreateFontDescriptorsFromURL(file as CFURL) as? [CTFontDescriptor],
              let descriptor = found.first else { return nil }
        let palt: [CFString: Any] = [kCTFontOpenTypeFeatureTag: "palt", kCTFontOpenTypeFeatureValue: 1]
        return CTFontDescriptorCreateCopyWithAttributes(
            descriptor, [kCTFontFeatureSettingsAttribute: [palt]] as CFDictionary)
    }
}

// MARK: - 1 行の割り付け

/// 1 件分の字の大きさと、続きの折り方。
struct DailyPollRowLayout {
    /// 大きく見せる言葉。幅に入らないときは、入るところまでにして残りを続きに回す。
    private(set) var word: String
    private(set) var size: CGFloat
    /// 続きの行 (無ければ空)。
    private(set) var lines: [String] = []
    /// 続きの字の大きさ。前置きはこの 0.86 倍。
    private(set) var sub: CGFloat
    /// 続きの左端。
    private(set) var x: CGFloat = 0

    init(_ row: DailyPollRow, height: CGFloat, left: CGFloat, right: CGFloat, type: DailyPollTypesetter) {
        let before = row.before
        var word = row.word
        var after = row.after
        // 件数が少ない日は行が高くなるので、字の上限も上げる (12 件のとき height は 116)。
        let roomy = max(0, min(1, (height - 140) / 260))
        var sub = max(30, min(38 + 16 * roomy, height * 0.29))
        var size = min(96 + 54 * roomy, height * 0.68)
        if !before.isEmpty {
            size = min(size, (height - sub * 0.86 - height * 0.20) / 0.92)
            while sub > 22, type.width(before, .regular, sub * 0.86) > right - left { sub -= 1 }
        }
        size = size.rounded(.down)
        while size > 44, type.width(word, .extraBold, size) > right - left - (after.isEmpty ? 0 : 150) { size -= 2 }
        if type.width(word, .extraBold, size) > right - left {
            var keep = word.count
            while keep > 1, type.width(String(word.prefix(keep)), .extraBold, size) > right - left - 300 { keep -= 1 }
            after = String(word.dropFirst(keep)) + after
            word = String(word.prefix(keep))
        }

        var lines: [String] = []
        var x: CGFloat = 0
        /// 今の大きさで続きを折ってみて、収まれば true。
        func fits(wrap: (String, CGFloat, CGFloat) -> [String], most: Int = 2) -> Bool {
            // かぎかっこは字の半分が空いているので、そのぶん続きを寄せる。
            x = left + type.width(word, .extraBold, size) + 16
            if Self.endsWithBracket(word) { x -= size * 0.45 }
            if Self.startsWithBracket(word) { x -= size * 0.45 }
            lines = after.isEmpty ? [] : wrap(after, sub, right - x)
            // 前置きが続きの上まで伸びる題は、続きを 2 行にすると前置きに重なる。
            let isUnderBefore = !before.isEmpty && left + type.width(before, .regular, sub * 0.86) > x
            return lines.count <= (isUnderBefore ? 1 : most)
                && lines.allSatisfy { type.width($0, .regular, sub) <= right - x }
        }
        let wrapAtWords = { (text: String, size: CGFloat, room: CGFloat) in Self.wrap(text, size: size, room: room, type: type) }
        let wrapAnywhere = { (text: String, size: CGFloat, room: CGFloat) in Self.hardWrap(text, size: size, room: room, type: type) }

        var ok = fits(wrap: wrapAtWords)
        // 件数が少なくて続きの字を大きくしていた分は、核を縮める前に戻す。
        while !ok, sub > 38 { sub -= 1; ok = fits(wrap: wrapAtWords) }
        while !ok, size > 48 { size -= 2; ok = fits(wrap: wrapAtWords) }
        // とても長い題 (80 字まで付けられる) は、字を小さくしすぎないように 3 行まで折る。
        while !ok, sub > 22 {
            sub -= 1
            ok = fits(wrap: wrapAnywhere, most: height >= sub * 3.7 ? 3 : 2)
        }
        self.word = word
        self.size = size
        self.lines = lines
        self.sub = sub
        self.x = x
    }

    /// 全角のかぎかっこで始まるか (左半分が空いている。半角の ｢ は空いていない)。
    static func startsWithBracket(_ word: String) -> Bool {
        guard let first = word.first else { return false }
        return "「『《".contains(first)
    }

    private static func endsWithBracket(_ word: String) -> Bool {
        guard let last = word.last else { return false }
        return "」』》".contains(last)
    }

    /// 折ってよい所で分けたかたまり。ひらがな・句読点のあとの、ことばの切れ目で分ける。
    static func pieces(_ text: String) -> [String] {
        func isKana(_ c: Character) -> Bool { c >= "ぁ" && c <= "ん" }
        var out = [""]
        for c in text {
            if let last = out[out.count - 1].last,
               isKana(last) || "、。？」）".contains(last),
               !isKana(c), !"ー、。？」）".contains(c) {
                out.append("")
            }
            out[out.count - 1].append(c)
        }
        return out
    }

    private static func wrap(_ text: String, size: CGFloat, room: CGFloat, type: DailyPollTypesetter) -> [String] {
        func width(_ line: String) -> CGFloat { type.width(line, .regular, size) }
        if width(text) <= room { return [text] }
        let pieces = Self.pieces(text)
        // 「と / 言えば」のように 1 字だけの行は作らない。
        var best: (width: CGFloat, lines: [String])?
        for i in 1..<max(pieces.count, 1) {
            let halves = [pieces[..<i].joined(), pieces[i...].joined()]
            guard halves.allSatisfy({ $0.count > 1 }) else { continue }
            let wider = max(width(halves[0]), width(halves[1]))
            if wider <= room, wider < best?.width ?? .infinity { best = (wider, halves) }
        }
        if let best { return best.lines }
        var lines = [""]
        for piece in pieces {
            let last = lines[lines.count - 1]
            if !last.isEmpty, width(last + piece) > room {
                lines.append(piece)
            } else {
                lines[lines.count - 1] += piece
            }
        }
        return lines.allSatisfy { $0.count > 1 } ? lines : [text]
    }

    /// ことばの切れ目で 2 行に収まらない題の最後の手段。字の途中で折る
    /// (句読点・閉じかっこ・小さいかなは行頭に置かない)。
    private static func hardWrap(_ text: String, size: CGFloat, room: CGFloat, type: DailyPollTypesetter) -> [String] {
        var lines = [""]
        for c in text {
            if type.width(lines[lines.count - 1] + String(c), .regular, size) > room,
               !"、。？！」』》｣）ーぁぃぅぇぉっゃゅょァィゥェォッャュョ".contains(c) {
                lines.append("")
            }
            lines[lines.count - 1].append(c)
        }
        return lines
    }
}
