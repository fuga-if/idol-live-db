import SwiftUI

// 称号ガチャの部品 (docs/DESIGN_SYSTEM.md §6.23)。見た目の正本はキャンバス「Pポイントと楽曲ガチャ」。
//
// - 箔 (R の銀・SR の金・SSR のホロ) は **縞** で描く (ぼかしたグラデーション・光は使わない。§1)。
// - 会場 (演出) は 3D で描いた動画 (Views/Gacha/GachaVenueView)。ここは、その上に重ねる札だけ。

// MARK: - 色

enum GachaInk {
    static let lampWhite = Color(hexString: "#F6F1E7")
    static let gold = Color(hexString: "#F2D27A")
    /// 虹 (合図の文字を 1 字ずつ違う色で)。
    static let rainbow: [Color] = ["#FF6B8B", "#FFB34D", "#FFE24D", "#6EE07A", "#5EC8FF", "#9A7BFF", "#F28CE0"]
        .map { Color(hexString: $0) }

    /// 実体の色 (hex)。無ければ fallback。
    static func hex(_ s: String?, _ fallback: Color) -> Color { Color(hexString: s, default: fallback) }

    static func stage(_ s: GachaStage) -> [Color] {
        switch s {
        case .white: return [lampWhite]
        case .gold: return [gold]
        case .rainbow: return rainbow
        }
    }

    /// 箔の縞 (左から)。
    static func foil(_ r: GachaRarity) -> [Color] {
        switch r {
        case .n: return [Color(hexString: "#E4DCCD")]
        case .r: return ["#A9ACB6", "#ECEDF1", "#C9CBD3", "#ECEDF1", "#A9ACB6"].map { Color(hexString: $0) }
        case .sr, .ur: return ["#A87F1F", "#F2D27A", "#C9A227", "#F2D27A", "#B8912A"].map { Color(hexString: $0) }
        case .ssr: return ["#F2A7C6", "#A7D3F2", "#BFF0A7", "#F2E2A7", "#CFA7F2"].map { Color(hexString: $0) }
        }
    }

    static func chipInk(_ r: GachaRarity) -> Color {
        switch r {
        case .n: return Color(hexString: "#6B6478")
        case .r: return Color(hexString: "#3E4150")
        case .sr: return Color(hexString: "#4A3608")
        case .ssr, .ur: return Color(hexString: "#1B1822")
        }
    }

    /// 札の紙 (UR だけ黒い紙)。
    static func paper(_ r: GachaRarity) -> (bg: Color, ink: Color, sub: Color) {
        r == .ur ? (Color(hexString: "#1B1822"), QS.ink, QS.dim) : (QS.paper, QS.paperInk, QS.paperSub)
    }

    static func edge(_ r: GachaRarity) -> Color? {
        switch r {
        case .ssr: return Color(hexString: "#CFA7F2")
        case .ur: return Color(hexString: "#C9A227")
        default: return nil
        }
    }
}

// MARK: - 箔

/// 箔の帯 (縞)。N は紙の色 1 色。
struct ImasGachaFoil: View {
    let rarity: GachaRarity
    var body: some View {
        let colors = GachaInk.foil(rarity)
        HStack(spacing: 0) {
            ForEach(colors.indices, id: \.self) { colors[$0] }
        }
        .accessibilityHidden(true)
    }
}

/// レア度の札 (SSR など)。
struct ImasGachaRarityChip: View {
    let rarity: GachaRarity
    /// 吊りモニターの札だけ大きくする。
    var size: CGFloat = 13
    var body: some View {
        Text(gachaRarityLabel(rarity: rarity))
            .font(.imasScaled(size, weight: .heavy, design: .monospaced))
            .foregroundStyle(GachaInk.chipInk(rarity))
            .padding(.horizontal, size * 0.54).padding(.vertical, 1)
            .background(ImasGachaFoil(rarity: rarity))
            .clipShape(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
    }
}

/// 英字の小見出し (SONG / IDOL …)。
struct ImasGachaKindTag: View {
    let text: String
    var color: Color = QS.paperSub
    var body: some View {
        Text(text).font(QS.mono(12)).tracking(1.2).foregroundStyle(color)
    }
}

/// NEW の判子。
struct ImasGachaNewBadge: View {
    var body: some View {
        Text("NEW").font(QS.mono(10)).tracking(0.8).foregroundStyle(QS.ink)
            .padding(.horizontal, 5).padding(.vertical, 1)
            .background(QS.stamp, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
    }
}

/// 値段と出る割合のレア度の行 (札・箔の名前・割合)。
struct ImasGachaRateRow: View {
    let rarity: GachaRarity
    let note: String
    let rate: String

    var body: some View {
        HStack(spacing: DS.sp4) {
            ImasGachaRarityChip(rarity: rarity).frame(width: 52, alignment: .leading)
            Text(note).imasText(.value)
            Spacer()
            Text(rate).imasText(.value).monospacedDigit()
        }
        .padding(.horizontal, DS.Space.rowH)
        .frame(minHeight: 48)
        .accessibilityElement(children: .combine)
    }
}

/// 種類ごとの割合の行 (種類・1 つあたり・割合)。
struct ImasGachaKindRateRow: View {
    let label: String
    let each: String?
    let rate: String

    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: 10) {
            Text(label).imasText(.value)
            if let each { Text(each).imasText(.note) }
            Spacer(minLength: 4)
            Text(rate).imasText(.value).monospacedDigit()
        }
        .padding(.horizontal, DS.Space.rowH)
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }
}

/// ナビバーの右の、持っている pt。
struct ImasGachaBalance: View {
    let balance: Int
    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: 1) {
            Text("\(balance)").font(QS.num(20)).foregroundStyle(DS.ink).contentTransition(.numericText())
            Text("pt").font(QS.text(12)).foregroundStyle(DS.ink2)
        }
        .fixedSize()
        .accessibilityElement(children: .combine)
    }
}

/// 券の下に 2 つ並べる文字の入口 (値段と出る割合・集めた称号)。
struct ImasGachaLink: View {
    let title: String
    var count: Int? = nil
    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: 6) {
            Text(title).font(QS.text(14))
            if let count { Text(count.formatted()).font(QS.num(16)) }
        }
        .lineLimit(1).minimumScaleFactor(0.7)
        .foregroundStyle(DS.ink)
        .frame(maxWidth: .infinity, minHeight: 44)
        .contentShape(Rectangle())
    }
}

struct ImasGachaLinkDivider: View {
    var body: some View { Rectangle().fill(DS.sep).frame(width: 1, height: 24).accessibilityHidden(true) }
}

// MARK: - 引くボタン

/// 1 回引く・10 連引く (左は枠だけ、右は塗り)。明るい地 (ガチャ画面) とステージ (結果) の両方で使う。
struct ImasGachaDrawButtons: View {
    enum Surface { case page, stage }
    let buttons: [GachaDrawButton]
    var surface: Surface = .page
    /// ステージでは「もう1回」「もう10連」と書く。
    var again: Bool = false
    var disabled: Bool = false
    let onDraw: (GachaDrawButton) -> Void

    @Environment(\.colorScheme) private var scheme

    private var ink: Color { surface == .page ? DS.ink : QS.ink }
    /// 塗りのボタンの値段。無料は金 (塗りが明るくなるダークでは墨)。
    private func filledPrice(_ b: GachaDrawButton) -> Color {
        b.price > 0 ? QS.dim : scheme == .dark ? DS.bg : GachaInk.gold
    }
    private var sub: Color { surface == .page ? DS.ink2 : QS.dim }
    private var line: Color { surface == .page ? DS.ink : QS.line }

    var body: some View {
        ImasGachaDrawRow(spacing: 10) {
            ForEach(Array(buttons.enumerated()), id: \.offset) { i, b in
                Button { onDraw(b) } label: { label(b, filled: i == buttons.count - 1 && surface == .page) }
                    .buttonStyle(.plain)
                    .disabled(disabled || !b.affordable)
                    .opacity(disabled || !b.affordable ? 0.45 : 1)
            }
        }
    }

    private func title(_ b: GachaDrawButton) -> String {
        again ? (b.count == 1 ? String(localized: L10n.Design.gachaAgain) : String(localized: L10n.Design.gachaAgainCount(count: Int(b.count)))) : b.title
    }

    private func label(_ b: GachaDrawButton, filled: Bool) -> some View {
        VStack(spacing: 0) {
            Text(title(b)).font(QS.text(16, weight: .bold))
            Text(b.priceLabel).font(QS.num(14, weight: .bold))
                .foregroundStyle(filled ? filledPrice(b) : sub)
        }
        .foregroundStyle(filled ? DS.bg : ink)
        .frame(maxWidth: .infinity, minHeight: 58)
        .background {
            let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
            if filled { shape.fill(DS.ink) } else { shape.strokeBorder(line, lineWidth: 1.5) }
        }
        .contentShape(Rectangle())
        .accessibilityLabel("\(title(b)) \(b.priceLabel)")
    }
}

/// 引くボタンの並び。最後の 1 つ (多く引くほう) だけ 1.4 倍の幅にする。
/// `layoutPriority` では分けられない (高いほうが幅を全部取り、もう片方の幅が 0 になる)。
struct ImasGachaDrawRow: Layout {
    var spacing: CGFloat = 10

    static func widths(count: Int, total: CGFloat, spacing: CGFloat) -> [CGFloat] {
        guard count > 0 else { return [] }
        let unit = max(0, total - spacing * CGFloat(count - 1)) / (CGFloat(count - 1) + 1.4)
        return (0..<count).map { $0 == count - 1 ? unit * 1.4 : unit }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let ideal = subviews.map { $0.sizeThatFits(.unspecified).width }.reduce(0, +) + spacing * CGFloat(max(0, subviews.count - 1))
        let total = proposal.replacingUnspecifiedDimensions(by: CGSize(width: ideal, height: 0)).width
        let w = Self.widths(count: subviews.count, total: total, spacing: spacing)
        let height = zip(subviews, w).map { $0.sizeThatFits(.init(width: $1, height: nil)).height }.max() ?? 0
        return CGSize(width: total, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        var x = bounds.minX
        for (view, w) in zip(subviews, Self.widths(count: subviews.count, total: bounds.width, spacing: spacing)) {
            view.place(at: CGPoint(x: x, y: bounds.minY), proposal: .init(width: w, height: bounds.height))
            x += w + spacing
        }
    }
}

// MARK: - 結果の札

/// 札に出す絵。ほかの画面と同じ部品で描く。
enum ImasGachaArt {
    /// ジャケット (無ければブランドの色の面に曲名)。
    case song(title: String, brand: String?, url: URL?)
    /// 設定した写真か判子。マスタに居なければ名前の判子。
    case idol(Idol?, label: String, color: String?)
    case unit(Unit?)
    /// 初日の日付 (画像が無いので、半券の日付)。
    case event(ImasGachaDate?)
}

/// 半券の日付 (上に月、大きく日、下に曜日)。組み方はコア (`ticketStubDate`)。
/// ライブの一覧の日付欄 (`ImasStubDate`) は 2 段なので、3 段で出す札はこちらを使う。
struct ImasGachaDate: Hashable {
    let top: String
    let big: String
    let bottom: String
    let weekdayColor: Color

    /// `yyyy-MM-dd` (年月だけ・年だけも可) から。
    init(_ date: String) {
        let stub = ticketStubDate(date: date)
        top = stub.top
        big = stub.big
        bottom = stub.bottom
        switch stub.weekdayKind {
        case .saturday: weekdayColor = DS.saturday
        case .sunday: weekdayColor = DS.sunday
        case .weekday, .unknown: weekdayColor = DS.ink2
        }
    }
}

struct ImasGachaArtView: View {
    let art: ImasGachaArt
    let size: CGFloat

    var body: some View {
        switch art {
        case .song(let title, let brand, let url):
            ImasArtwork(title: title, brand: brand, size: size, imageURL: url)
        case .idol(let idol, let label, let color):
            if let idol {
                IdolAvatarView(idol: idol, size: size, reservesPickRing: false)
            } else {
                ImasAvatar(label: label, seed: color, size: size, reservesPickRing: false)
            }
        case .unit(let unit):
            if let unit { UnitAvatarView(unit: unit, size: size) } else { stub(nil) }
        case .event(let date):
            stub(date)
        }
    }

    private func stub(_ date: ImasGachaDate?) -> some View {
        let shape = RoundedRectangle(cornerRadius: min(10, max(3, size * 0.08)), style: .continuous)
        return VStack(spacing: size * 0.02) {
            if let date {
                if !date.top.isEmpty { Text(date.top).font(QS.mono(size * 0.14)).tracking(size * 0.011) }
                Text(date.big).font(QS.num(size * 0.44)).minimumScaleFactor(0.5)
                if size > 50, !date.bottom.isEmpty {
                    Text(date.bottom).font(QS.mono(size * 0.14)).tracking(size * 0.011).foregroundStyle(date.weekdayColor)
                }
            }
        }
        .lineLimit(1)
        .foregroundStyle(QS.paperInk)
        .frame(width: size, height: size)
        .background(QS.paper, in: shape)
        .overlay(shape.strokeBorder(QS.paperLine, lineWidth: 1))
        .accessibilityHidden(true)
    }
}

/// 結果の札 1 枚に出すもの。
struct ImasGachaTicketModel {
    let rarity: GachaRarity
    let kindTag: String
    let title: String
    let detail: String?
    let color: String?
    let isNew: Bool
    let dupBadge: String?
    let art: ImasGachaArt
}

/// 吊りモニターに出す札。大きさは決め打ち (呼び出し側でモニターの形に合わせて変形する)。
struct ImasGachaBoard: View {
    static let size = CGSize(width: 360, height: 206)
    static let ink = Color(hexString: "#10131A")

    let model: ImasGachaTicketModel
    /// いま見せるレア度 (昇格の前は 1 つ下)。
    var rarity: GachaRarity
    /// 称号の出方 (0→1)。
    var name: Double = 1
    /// レア度の札の弾み。
    var pop: Double = 1
    /// 押すと詳細が開く札に付ける矢印。
    var showsChevron = false

    var body: some View {
        let slide = Self.ease(name / 0.5)
        let show = min(max((name - 0.4) / 0.6, 0), 1)
        HStack(spacing: 14) {
            ImasGachaArtView(art: model.art, size: 104)
                .scaleEffect(show > 0 ? Self.back(show) : 0.01)
                .opacity(show > 0 ? 1 : 0)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    ImasGachaRarityChip(rarity: rarity, size: 22).scaleEffect(pop)
                    ImasGachaKindTag(text: model.kindTag, color: Self.ink)
                    if model.isNew { ImasGachaNewBadge() } else if let dup = model.dupBadge {
                        Text(dup).font(QS.text(12, weight: .bold))
                    }
                }
                .fixedSize()
                .offset(x: (1 - slide) * -50, y: (1 - slide) * 36)
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.title).font(QS.text(titleSize, weight: .heavy))
                        .lineLimit(3).minimumScaleFactor(0.5)
                    if let d = model.detail {
                        Text(d).font(QS.text(15, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6)
                    }
                }
                .padding(.top, 8)
                .opacity(min(show * 2.5, 1))
                .scaleEffect(1.18 - 0.18 * (1 - pow(1 - show, 3)), anchor: .leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if showsChevron {
                Image(systemName: "chevron.right").font(.imasScaled(18, weight: .semibold)).opacity(0.6)
                    .accessibilityHidden(true)
            }
        }
        .foregroundStyle(Self.ink)
        .padding(.leading, 16).padding(.trailing, showsChevron ? 12 : 14)
        .frame(width: Self.size.width, height: Self.size.height)
        .dynamicTypeSize(.large)
        .environment(\.colorScheme, .light)
    }

    /// 欄の幅に 1 行で入る大きさ。長いものは折り返す。
    private var titleSize: CGFloat {
        if case .event = model.art { return 23 }
        let em = model.title.reduce(0.0) { $0 + ($1.isASCII ? 0.6 : 1) }
        return min(44, max(24, (showsChevron ? 186 : 206) / max(em, 1)))
    }

    static func ease(_ v: Double) -> Double {
        let u = min(max(v, 0), 1)
        return u * u * (3 - 2 * u)
    }

    private static func back(_ u: Double) -> Double {
        1 + 2.5 * pow(u - 1, 3) + 1.5 * pow(u - 1, 2)
    }
}

/// 試聴の帯 (結果の札の中)。
struct ImasGachaPreviewBar: View {
    let title: String
    let isPlaying: Bool
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            ImasGachaEqualizer(isPlaying: isPlaying)
            Text(title).font(QS.text(14, weight: .bold)).lineLimit(1)
            Text(String(localized: L10n.Design.previewLabel)).font(QS.text(12)).foregroundStyle(QS.paperSub)
            Spacer(minLength: 0)
            Button(action: onToggle) {
                Image(systemName: isPlaying ? "stop.fill" : "play.fill")
                    .font(.imasScaled(12, weight: .bold))
                    .foregroundStyle(QS.paper)
                    .frame(width: 32, height: 32)
                    .background(QS.paperInk, in: Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isPlaying ? String(localized: L10n.Design.previewStopA11y) : String(localized: L10n.Design.previewPlayA11y))
        }
        .foregroundStyle(QS.paperInk)
        .padding(.leading, 12).padding(.trailing, 2)
        .frame(height: 44)
        .background(QS.paperTile, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

/// 鳴っている印 (縦の棒が上下する)。
struct ImasGachaEqualizer: View {
    let isPlaying: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: !isPlaying || reduceMotion)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(0..<4, id: \.self) { i in
                    let base: [CGFloat] = [9, 15, 11, 17]
                    let k = isPlaying && !reduceMotion ? 0.4 + 0.6 * (0.5 + 0.5 * sin(t * 7 + Double(i) * 1.1)) : 0.5
                    RoundedRectangle(cornerRadius: 1).fill(QS.paperInk)
                        .frame(width: 3, height: base[i] * k)
                }
            }
            .frame(height: 18, alignment: .bottom)
        }
        .accessibilityHidden(true)
    }
}

/// 1 回の結果で、モニターの下に出す紙 (試聴と「名刺に付ける」)。
struct ImasGachaResultBar<Preview: View>: View {
    let rarity: GachaRarity
    /// 試聴の帯を出すか (曲の無い称号では出さない)。
    let hasPreview: Bool
    @ViewBuilder var preview: () -> Preview
    var wearLabel: String = String(localized: L10n.Design.gachaWear)
    let onWear: () -> Void

    var body: some View {
        let p = GachaInk.paper(rarity)
        VStack(spacing: 0) {
            ImasGachaFoil(rarity: rarity).frame(height: 8)
            if hasPreview {
                preview().padding(.horizontal, 18).padding(.vertical, 14)
                Line().stroke(QS.paperDash, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])).frame(height: 1.5)
            }
            Button(action: onWear) {
                HStack {
                    Text(wearLabel).font(QS.text(15, weight: .bold))
                    Spacer()
                    Image(systemName: "chevron.right").font(.imasScaled(13, weight: .bold))
                }
                .foregroundStyle(p.ink)
                .padding(.horizontal, 18)
                .frame(minHeight: 48)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .background(p.bg)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private struct Line: Shape {
        func path(in r: CGRect) -> Path {
            Path { $0.move(to: CGPoint(x: 0, y: r.midY)); $0.addLine(to: CGPoint(x: r.maxX, y: r.midY)) }
        }
    }
}

/// 10 回の結果の 1 行 (半券の形)。押すと詳細が開く。
struct ImasGachaResultRow: View {
    let model: ImasGachaTicketModel
    /// 詳細を開けるか。手元のマスタにまだ無いものには矢印を付けない。
    var showsChevron = true

    var body: some View {
        let p = GachaInk.paper(model.rarity)
        HStack(spacing: 0) {
            ImasGachaFoil(rarity: model.rarity).frame(width: 6)
            Rectangle().fill(Color(hexString: model.color, default: QS.faint)).frame(width: 4)
            HStack(spacing: 8) {
                ImasGachaRarityChip(rarity: model.rarity).frame(minWidth: 40, alignment: .leading)
                ImasGachaArtView(art: model.art, size: 34).environment(\.colorScheme, .light)
                VStack(alignment: .leading, spacing: 1) {
                    Text(model.title).font(QS.text(14, weight: .bold)).foregroundStyle(p.ink).lineLimit(1)
                    HStack(spacing: 6) {
                        ImasGachaKindTag(text: model.kindTag, color: p.sub)
                        if let d = model.detail { Text(d).font(QS.text(11)).foregroundStyle(p.sub).lineLimit(1) }
                    }
                }
                Spacer(minLength: 4)
                if let dup = model.dupBadge { Text(dup).font(QS.text(11, weight: .bold)).foregroundStyle(p.sub) }
                if model.isNew { ImasGachaNewBadge() }
                Image(systemName: "chevron.right").font(.imasScaled(13, weight: .semibold)).foregroundStyle(p.sub)
                    .opacity(showsChevron ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 10)
        }
        .frame(minHeight: 44)
        .background(p.bg)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            if let e = GachaInk.edge(model.rarity) {
                RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(e, lineWidth: 1.5)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 称号の一覧

/// レア度 1 つ分の称号の束 (紙の札に行を並べる)。
struct ImasGachaTitleGroupCard: View {
    let group: GachaTitleGroup
    let onSelect: (GachaTitleRow) -> Void

    var body: some View {
        let p = GachaInk.paper(group.rarity)
        VStack(spacing: 0) {
            ImasGachaFoil(rarity: group.rarity).frame(height: 6)
            HStack(spacing: 8) {
                ImasGachaRarityChip(rarity: group.rarity)
                Text("\(group.rows.count)").font(QS.num(15, weight: .bold)).foregroundStyle(p.sub)
                Spacer()
            }
            .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 6)
            ForEach(Array(group.rows.enumerated()), id: \.offset) { i, row in
                if i > 0 {
                    Rectangle().fill(group.rarity == .ur ? QS.rowLine : QS.paperLine).frame(height: 1).padding(.leading, 16)
                }
                Button { onSelect(row) } label: {
                    HStack(spacing: 10) {
                        Rectangle().fill(Color(hexString: row.color, default: QS.faint)).frame(width: 4, height: 22)
                        Text(row.title).font(QS.text(15, weight: row.isWorn ? .bold : .regular))
                            .foregroundStyle(p.ink).lineLimit(1)
                        Spacer(minLength: 4)
                        if row.isWorn {
                            Text(String(localized: L10n.Design.gachaWorn)).font(QS.text(11, weight: .bold)).foregroundStyle(QS.paper)
                                .padding(.horizontal, 6).padding(.vertical, 1)
                                .background(QS.paperInk, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                        }
                        if let dup = row.dupLabel { Text(dup).font(QS.text(12)).foregroundStyle(p.sub) }
                        ImasGachaKindTag(text: row.kindTag, color: p.sub)
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(row.isWorn
                    ? String(localized: L10n.Design.gachaWornRowA11y(title: row.title, rarity: gachaRarityLabel(rarity: row.rarity)))
                    : "\(row.title) \(gachaRarityLabel(rarity: row.rarity))")
            }
            Spacer().frame(height: 6)
        }
        .background(p.bg)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(GachaInk.edge(group.rarity) ?? DS.line, lineWidth: 1)
        }
    }
}

// MARK: - 合図の文字

/// 「タップで開演」。合図の色で予告する (虹は 1 字ずつ違う色)。
struct ImasGachaCueText: View {
    let text: String
    let cue: GachaStage

    var body: some View {
        let colors = GachaInk.stage(cue)
        HStack(spacing: 0) {
            ForEach(Array(text.enumerated()), id: \.offset) { i, ch in
                Text(String(ch)).foregroundStyle(colors[i % colors.count])
            }
        }
        .font(QS.text(20, weight: .heavy))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }
}
