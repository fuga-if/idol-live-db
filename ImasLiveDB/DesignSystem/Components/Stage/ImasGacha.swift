import SwiftUI

// 称号ガチャの部品 (docs/DESIGN_SYSTEM.md §6.23)。見た目の正本はキャンバス「Pポイントと楽曲ガチャ」。
//
// - 箔 (R の銀・SR の金・SSR のホロ) は **縞** で描く (ぼかしたグラデーション・光は使わない。§1)。
// - 会場 (演出) は単純な形の重ね。客席のペンライト・吊りモニター・幕・光の柱。
// - 演出の時間割はコア (gacha_effect_plan)。ここは「今の状態」を描くだけ。

// MARK: - 色

enum GachaInk {
    static let venue = QS.bg
    static let wall = Color(hexString: "#1F1C28")
    static let floor = Color(hexString: "#24212E")
    static let rig = Color(hexString: "#3A3547")
    static let monitor = Color(hexString: "#0E0C13")
    static let curtain = Color(hexString: "#9E1B2C")
    static let curtainFold = Color(hexString: "#7C1322")
    static let theaterYellow = Color(hexString: "#FFC30B")
    static let sky = Color(hexString: "#8DBBFF")
    static let skyHigh = Color(hexString: "#BFD8FF")
    static let unlit = Color(hexString: "#3A3547")

    static let lampWhite = Color(hexString: "#F6F1E7")
    static let gold = Color(hexString: "#F2D27A")
    static let blue = Color(hexString: "#6FA8FF")
    /// 虹 (ペンライト・柱・文字を 1 本ずつ違う色で)。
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

    static func pillar(_ p: GachaPillarColor) -> [Color] {
        switch p {
        case .white: return [lampWhite]
        case .blue: return [blue]
        case .gold: return [gold]
        case .rainbow, .ultraRainbow: return rainbow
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
    var body: some View {
        Text(gachaRarityLabel(rarity: rarity))
            .font(.imasScaled(13, weight: .heavy, design: .monospaced))
            .foregroundStyle(GachaInk.chipInk(rarity))
            .padding(.horizontal, 7).padding(.vertical, 1)
            .background(ImasGachaFoil(rarity: rarity))
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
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

// MARK: - ポイント

/// ガチャ画面の頭の暗い欄 (持っている pt / 今日 x/100 / 称号)。
struct ImasGachaPointPanel: View {
    let dateLabel: String
    let balance: Int?
    let today: Int?
    let dailyCap: Int
    let titleCount: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("P POINT · \(dateLabel)").font(QS.mono(10.5)).tracking(1.5).foregroundStyle(QS.dim)
            HStack(alignment: .top, spacing: 8) {
                cell(String(localized: L10n.Design.gachaBalance), value: balance.map { "\($0)" }, unit: "pt")
                cell(String(localized: L10n.Design.gachaToday), value: today.map { "\($0)" }, unit: "/\(dailyCap)")
                cell(String(localized: L10n.Design.gachaTitles), value: titleCount.map { "\($0)" }, unit: nil)
            }
        }
        .padding(.horizontal, 18).padding(.top, 14).padding(.bottom, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(QS.panel, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func cell(_ label: String, value: String?, unit: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(QS.text(11)).foregroundStyle(QS.dim)
            HStack(alignment: .lastTextBaseline, spacing: 2) {
                Text(value ?? "—").font(QS.num(34)).foregroundStyle(QS.ink)
                    .contentTransition(.numericText())
                    .lineLimit(1).minimumScaleFactor(0.6)
                if let unit, value != nil {
                    Text(unit).font(QS.text(13, weight: .bold)).foregroundStyle(QS.dim)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 引くボタン

/// 1 回引く・10 回引く (左は枠だけ、右は塗り)。明るい地 (ガチャ画面) とステージ (結果) の両方で使う。
struct ImasGachaDrawButtons: View {
    enum Surface { case page, stage }
    let buttons: [GachaDrawButton]
    var surface: Surface = .page
    /// ステージでは「もう1回」「もう10回」と書く。
    var again: Bool = false
    var disabled: Bool = false
    let onDraw: (GachaDrawButton) -> Void

    private var ink: Color { surface == .page ? DS.ink : QS.ink }
    private var sub: Color { surface == .page ? DS.ink2 : QS.dim }
    private var line: Color { surface == .page ? DS.ink : QS.line }

    var body: some View {
        HStack(spacing: 10) {
            ForEach(Array(buttons.enumerated()), id: \.offset) { i, b in
                Button { onDraw(b) } label: { label(b, filled: i == buttons.count - 1 && surface == .page) }
                    .buttonStyle(.plain)
                    .layoutPriority(i == buttons.count - 1 ? 1.4 : 1)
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
            HStack(spacing: 0) {
                Text(b.priceLabel).font(QS.num(13, weight: .bold))
                if let note = b.note, !again { Text("・\(note)").font(QS.text(11.5)) }
            }
            .foregroundStyle(filled ? QS.dim : sub)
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

// MARK: - 結果の札

/// 結果の札 1 枚に出すもの。
struct ImasGachaTicketModel {
    let rarity: GachaRarity
    let kindTag: String
    let title: String
    let detail: String?
    let color: String?
    let brandColor: String?
    let isNew: Bool
    let dupBadge: String?
    /// アイドルの判子に入れる短い名前 (アイドルのときだけ)。
    let avatarLabel: String?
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

/// 1 回の結果の大きい札。
struct ImasGachaResultTicket<Preview: View>: View {
    let model: ImasGachaTicketModel
    /// 試聴の帯 (無ければ EmptyView)。
    @ViewBuilder var preview: () -> Preview
    var wearLabel: String = String(localized: L10n.Design.gachaWear)
    let onWear: (() -> Void)?

    var body: some View {
        let p = GachaInk.paper(model.rarity)
        VStack(spacing: 0) {
            ImasGachaFoil(rarity: model.rarity).frame(height: 8)
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    ImasGachaRarityChip(rarity: model.rarity)
                    ImasGachaKindTag(text: model.kindTag, color: p.sub)
                    Spacer(minLength: 0)
                    if let dup = model.dupBadge { Text(dup).font(QS.text(11, weight: .bold)).foregroundStyle(p.sub) }
                    if model.isNew { ImasGachaNewBadge() }
                }
                HStack(spacing: 14) {
                    if let label = model.avatarLabel {
                        ImasAvatar(label: label, seed: model.color, brand: model.brandColor, size: 84, reservesPickRing: false)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(model.title).font(QS.text(22, weight: .heavy)).foregroundStyle(p.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        if let d = model.detail {
                            Text(d).font(QS.text(12, weight: .bold)).foregroundStyle(p.sub)
                        }
                    }
                }
            }
            .padding(.horizontal, 18).padding(.vertical, 14)
            preview().padding(.horizontal, 18).padding(.bottom, 14)
            if let onWear {
                QuizTicketNotch(background: QS.bg)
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
        }
        .background(p.bg)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            if let e = GachaInk.edge(model.rarity) {
                RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(e, lineWidth: 2)
            }
        }
    }
}

/// 10 回の結果の 1 行 (半券の形)。
struct ImasGachaResultRow: View {
    let model: ImasGachaTicketModel

    var body: some View {
        let p = GachaInk.paper(model.rarity)
        HStack(spacing: 0) {
            ImasGachaFoil(rarity: model.rarity).frame(width: 6)
            Rectangle().fill(Color(hexString: model.color, default: QS.faint)).frame(width: 4)
            HStack(spacing: 8) {
                ImasGachaRarityChip(rarity: model.rarity).frame(minWidth: 40, alignment: .leading)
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
            }
            .padding(.horizontal, 10)
        }
        .frame(minHeight: 50)
        .background(p.bg)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            if let e = GachaInk.edge(model.rarity) {
                RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(e, lineWidth: 1.5)
            }
        }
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

// MARK: - 会場 (演出)

/// 吊りモニターに映すもの。
enum GachaMonitor: Equatable {
    case blank
    /// アイドルのシルエット (だれかはまだ見せない)。
    case silhouette(Color)
    /// シンデレラ: 針の時計。progress 0→1 で 12 時に重なる。
    case clock(Double)
    /// シンデレラ: 片方だけのガラスの靴。
    case glassShoe
    /// シャイニーカラーズ: 羽が舞い上がる (progress 0→1)。sky で青空に抜ける。
    case feathers(Double, sky: Bool)
}

/// 会場の今の状態。演出を進める画面がこれを書き換える。
struct GachaVenueState: Equatable {
    /// 客席のペンライトの色 (並び順に繰り返す)。空なら消えている。
    var penlights: [Color] = []
    /// 765AS: 端から何本目まで 13 人の色に変わったか (0→1)。
    var penlightWave: Double = 0
    var waveColors: [Color] = []
    /// ステージの明かり (寄るときの色)。nil は暗い。
    var stageLight: [Color]? = nil
    /// 0 = 引き、1〜3 = 寄る回数。
    var zoom: Int = 0
    /// 会場を回るカメラ (-1…1)。
    var pan: Double = 0
    var monitor: GachaMonitor = .blank
    /// ミリオン: 赤い幕が上がった割合 (nil は幕なし)。
    var curtain: Double? = nil
    /// 暗転 (プチュン)。
    var blackout: Bool = false
    /// プチュンの白い横線 (0→1 で細くなって消える)。nil で出さない。
    var puchunLine: Double? = nil
}

/// 会場の絵。暗い客席とステージ、吊りモニター、客席のペンライト。
struct ImasGachaVenue: View {
    let state: GachaVenueState
    /// 光の柱 (床から立つ)。
    var pillars: [ImasGachaPillarState] = []
    var onTapPillar: ((Int) -> Void)? = nil

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let scale = [1.0, 1.18, 1.36, 1.56][min(max(state.zoom, 0), 3)]
            ZStack {
                GachaInk.venue
                ZStack {
                    stage(w: w, h: h)
                    crowd(w: w, h: h)
                }
                .offset(x: CGFloat(state.pan) * w * 0.06)
                .scaleEffect(scale, anchor: UnitPoint(x: 0.5, y: 0.34))
                if !pillars.isEmpty {
                    ImasGachaPillars(pillars: pillars, onTap: onTapPillar)
                        .frame(width: w, height: h * 0.5)
                        .position(x: w / 2, y: h * 0.52)
                }
                if state.blackout { Color.black.opacity(0.94) }
                if let line = state.puchunLine {
                    Rectangle().fill(GachaInk.lampWhite)
                        .frame(width: w * CGFloat(1 - line * 0.6), height: max(1, 4 * CGFloat(1 - line)))
                        .opacity(1 - line)
                        .position(x: w / 2, y: h * 0.4)
                }
            }
            .clipped()
        }
        .accessibilityHidden(true)
    }

    // ステージ: 奥の壁・床・吊りモニター・明かり・幕。
    @ViewBuilder
    private func stage(w: CGFloat, h: CGFloat) -> some View {
        let stageTop = h * 0.14, stageBottom = h * 0.56
        // 奥の壁
        Rectangle().fill(GachaInk.wall)
            .frame(width: w * 1.2, height: stageBottom - stageTop)
            .position(x: w / 2, y: (stageTop + stageBottom) / 2)
        // 床 (手前に広がる台形)
        Path { p in
            p.move(to: CGPoint(x: w * 0.12, y: stageBottom - h * 0.06))
            p.addLine(to: CGPoint(x: w * 0.88, y: stageBottom - h * 0.06))
            p.addLine(to: CGPoint(x: w * 1.05, y: stageBottom + h * 0.02))
            p.addLine(to: CGPoint(x: -w * 0.05, y: stageBottom + h * 0.02))
            p.closeSubpath()
        }
        .fill(GachaInk.floor)
        // 明かり (上から落ちる平たい光の筋。ぼかさない)
        if let light = state.stageLight {
            ForEach(0..<5, id: \.self) { i in
                let x = w * (0.18 + 0.16 * CGFloat(i))
                Path { p in
                    p.move(to: CGPoint(x: x - 6, y: stageTop))
                    p.addLine(to: CGPoint(x: x + 6, y: stageTop))
                    p.addLine(to: CGPoint(x: x + 34, y: stageBottom - h * 0.05))
                    p.addLine(to: CGPoint(x: x - 34, y: stageBottom - h * 0.05))
                    p.closeSubpath()
                }
                .fill(light[i % light.count].opacity(0.22))
                Ellipse().fill(light[i % light.count].opacity(0.35))
                    .frame(width: 70, height: 12)
                    .position(x: x, y: stageBottom - h * 0.05)
            }
        }
        // 灯体を吊る棒
        Rectangle().fill(GachaInk.rig).frame(width: w * 1.2, height: 4).position(x: w / 2, y: stageTop + 2)
        // 吊りモニター (下に棒は無い。上の 2 本の線で吊る)
        let mw = w * 0.42, mh = mw * 0.56, my = stageTop + h * 0.03 + mh / 2
        ForEach([-1.0, 1.0], id: \.self) { s in
            Rectangle().fill(GachaInk.rig).frame(width: 1.5, height: my - mh / 2 - stageTop)
                .position(x: w / 2 + CGFloat(s) * mw * 0.35, y: (stageTop + my - mh / 2) / 2)
        }
        ImasGachaMonitorFace(monitor: state.monitor)
            .frame(width: mw, height: mh)
            .background(GachaInk.monitor)
            .overlay(Rectangle().strokeBorder(GachaInk.rig, lineWidth: 3))
            .position(x: w / 2, y: my)
        // 赤い幕 (ミリオン)。上がった割合だけ上へ。すき間から黄色の明かり。
        if let up = state.curtain {
            let ch = stageBottom - stageTop
            Rectangle().fill(GachaInk.theaterYellow.opacity(0.5 * up))
                .frame(width: w * 1.2, height: ch).position(x: w / 2, y: stageTop + ch / 2)
            HStack(spacing: 0) {
                ForEach(0..<12, id: \.self) { i in (i % 2 == 0 ? GachaInk.curtain : GachaInk.curtainFold) }
            }
            .frame(width: w * 1.2, height: ch * CGFloat(1 - up))
            .position(x: w / 2, y: stageTop + ch * CGFloat(1 - up) / 2)
        }
    }

    // 客席のペンライト (手前ほど大きい 5 列)。
    private func crowd(w: CGFloat, h: CGFloat) -> some View {
        let rows = 5
        return ZStack {
            ForEach(0..<rows, id: \.self) { r in
                let perRow = 13 - r
                let size = CGFloat(10 + r * 3)
                let y = h * (0.62 + 0.075 * CGFloat(r))
                ForEach(0..<perRow, id: \.self) { c in
                    let x = w * (CGFloat(c) + (r % 2 == 0 ? 0.5 : 0.8)) / CGFloat(perRow)
                    let idx = r * 13 + c
                    stick(color: color(at: idx, column: c, of: perRow), size: size)
                        .position(x: x, y: y + CGFloat((c * 7 + r * 3) % 5))
                }
            }
        }
    }

    private func color(at idx: Int, column: Int, of perRow: Int) -> Color {
        if !state.waveColors.isEmpty, Double(column) / Double(max(perRow - 1, 1)) <= state.penlightWave {
            return state.waveColors[column % state.waveColors.count]
        }
        guard !state.penlights.isEmpty else { return GachaInk.unlit }
        return state.penlights[idx % state.penlights.count]
    }

    private func stick(color: Color, size: CGFloat) -> some View {
        VStack(spacing: 1) {
            RoundedRectangle(cornerRadius: size * 0.25, style: .continuous).fill(color)
                .frame(width: size * 0.42, height: size * 1.6)
            RoundedRectangle(cornerRadius: 2).fill(GachaInk.rig).frame(width: size * 0.3, height: size * 0.5)
        }
        .rotationEffect(.degrees(-8))
    }
}

/// 吊りモニターの中身。
struct ImasGachaMonitorFace: View {
    let monitor: GachaMonitor

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            switch monitor {
            case .blank:
                Color.clear
            case .silhouette(let c):
                ZStack {
                    c.opacity(0.35)
                    VStack(spacing: 0) {
                        Circle().fill(Color.black).frame(width: h * 0.34, height: h * 0.34)
                        UnevenRoundedRectangle(topLeadingRadius: h * 0.25, topTrailingRadius: h * 0.25)
                            .fill(Color.black).frame(width: h * 0.62, height: h * 0.36)
                    }
                    .offset(y: h * 0.1)
                }
            case .clock(let p):
                ZStack {
                    Circle().strokeBorder(GachaInk.lampWhite, lineWidth: 2).frame(width: h * 0.8, height: h * 0.8)
                    ForEach(0..<12, id: \.self) { i in
                        Rectangle().fill(GachaInk.lampWhite).frame(width: 1.5, height: h * 0.06)
                            .offset(y: -h * 0.34).rotationEffect(.degrees(Double(i) * 30))
                    }
                    // 長針は 1 周、短針は 11 時 → 12 時へ。12 時で重なる。
                    hand(length: h * 0.32, width: 2, angle: -360 * (1 - p))
                    hand(length: h * 0.22, width: 3.5, angle: -30 * (1 - p))
                }
                .frame(width: w, height: h)
            case .glassShoe:
                Image(systemName: "shoe.fill")
                    .font(.imasScaled(h * 0.42, weight: .regular))
                    .foregroundStyle(Color(hexString: "#BFE6FF"))
                    .frame(width: w, height: h)
            case .feathers(let p, let sky):
                ZStack {
                    if sky {
                        VStack(spacing: 0) { GachaInk.skyHigh; GachaInk.sky }
                    }
                    ForEach(0..<(sky ? 9 : 5), id: \.self) { i in
                        Image(systemName: "leaf.fill")
                            .font(.imasScaled(10 + CGFloat(i % 3) * 4))
                            .foregroundStyle(GachaInk.lampWhite)
                            .rotationEffect(.degrees(Double(i) * 37 + p * 90))
                            .position(x: w * (0.12 + 0.1 * CGFloat(i)),
                                      y: h * (1.1 - CGFloat(p) * (0.8 + 0.08 * CGFloat(i % 4))))
                    }
                }
                .clipped()
            }
        }
    }

    private func hand(length: CGFloat, width: CGFloat, angle: Double) -> some View {
        Rectangle().fill(GachaInk.lampWhite).frame(width: width, height: length)
            .offset(y: -length / 2).rotationEffect(.degrees(angle))
    }
}

// MARK: - 光の柱

/// 柱 1 本の状態。
struct ImasGachaPillarState: Equatable {
    var colors: [Color]
    /// 昇格の前の色 (上から `colors` に変わる)。
    var fromColors: [Color]? = nil
    /// 立ち上がった高さ (0→1)。
    var rise: Double = 0
    /// 昇格の進み (0→1、上から)。
    var promote: Double = 0
    var flipped: Bool = false
}

/// 床から立つ光の柱。本数 = 引いた数。1 本でも 10 本のときと同じ幅。
struct ImasGachaPillars: View {
    let pillars: [ImasGachaPillarState]
    var onTap: ((Int) -> Void)? = nil

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let slot = w / 10.5
            let pw = slot * 0.62
            let total = CGFloat(pillars.count) * slot
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(pillars.indices, id: \.self) { i in
                    let p = pillars[i]
                    Button { onTap?(i) } label: {
                        pillar(p, height: h, width: pw, index: i)
                            .frame(width: slot, height: h, alignment: .bottom)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(onTap == nil || p.flipped)
                    .accessibilityLabel(String(localized: L10n.Design.gachaFlipA11y(number: i + 1)))
                }
            }
            .frame(width: total, height: h)
            .position(x: w / 2, y: h / 2)
        }
    }

    private func pillar(_ p: ImasGachaPillarState, height: CGFloat, width: CGFloat, index: Int) -> some View {
        let ph = height * CGFloat(p.rise)
        // 虹は 1 本ずつ縞の始まりをずらす (UR は 1 本ずつ違う色)。
        func stripes(_ colors: [Color]) -> some View {
            VStack(spacing: 0) {
                ForEach(0..<max(colors.count, 1), id: \.self) { k in colors[(k + index) % colors.count] }
            }
        }
        return ZStack(alignment: .top) {
            if let from = p.fromColors {
                stripes(from)
                stripes(p.colors).frame(height: ph * CGFloat(p.promote)).clipped()
            } else {
                stripes(p.colors)
            }
        }
        .frame(width: width, height: ph)
        .opacity(p.flipped ? 0.25 : 0.88)
        .overlay(alignment: .bottom) {
            Ellipse().fill((p.colors.first ?? GachaInk.lampWhite).opacity(0.5))
                .frame(width: width * 2, height: 8).offset(y: 4)
        }
    }
}

/// 結果の札の上に並ぶ客席のペンライト (当たった色)。
struct ImasGachaStickRow: View {
    let color: Color
    var count: Int = 12

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { _ in
                VStack(spacing: 2) {
                    UnevenRoundedRectangle(topLeadingRadius: 6, bottomLeadingRadius: 3, bottomTrailingRadius: 3,
                                           topTrailingRadius: 6, style: .continuous)
                        .fill(color).frame(height: 26)
                    UnevenRoundedRectangle(bottomLeadingRadius: 3, bottomTrailingRadius: 3).fill(QS.line)
                        .frame(width: 10, height: 6)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 4)
        .accessibilityHidden(true)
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
