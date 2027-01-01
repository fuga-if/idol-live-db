import SwiftUI

// 公演の画面から開く「1 曲ずつ振り返る画面」の部品。docs/DESIGN_SYSTEM.md「公演の画面 (静かな一覧)」。
//
// セトリの 1 曲が全画面に広がり、横にめくって 1 曲ずつ見る。囲みも塗りも置かず、文字と記号だけで組む。
// 寸法は確定した見本 (2026-12-18) の値をそのまま持つ。画面の側はここの部品を並べるだけにする。

/// 1 曲ずつ振り返る画面の寸法。
enum ImasQuietSong {
    /// 1 曲の左右。
    static let inset: CGFloat = 24
    /// ジャケットの 1 辺 (画面が狭いときは左右の余白を残して縮める)。
    static let artwork: CGFloat = 300
    /// 上のバーの高さと左右。
    static let barHeight: CGFloat = 48
    static let barInset: CGFloat = 16

    /// 画面の幅に収まるジャケットの 1 辺。
    static func artworkSide(pageWidth: CGFloat) -> CGFloat {
        max(0, min(artwork, pageWidth - inset * 2))
    }
}

/// 上のバー: 左に「‹ セトリ」、中央に「1曲目 / 12曲」。
struct ImasQuietSongBar: View {
    let back: String
    let counter: String
    let onBack: () -> Void

    @Environment(\.imasTheme) private var theme

    var body: some View {
        ZStack {
            Text(counter)
                .imasQuiet(15, .semibold)
                .monospacedDigit()
                .accessibilityAddTraits(.isHeader)
            HStack {
                Button(action: onBack) {
                    HStack(spacing: 2) {
                        Image(systemName: "chevron.left")
                            .font(.imasScaled(17, weight: .medium))
                        Text(back).font(.imasScaled(16))
                    }
                    .foregroundStyle(theme.accent)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, ImasQuietSong.barInset)
        .frame(height: ImasQuietSong.barHeight)
    }
}

/// 折った本数の記号 (ペンライトの線画。色は付けない)。折っていれば灯りを塗り、光の線を添える。
struct ImasPenlightIcon: View {
    var isLit: Bool = false
    var size: CGFloat = 20

    var body: some View {
        Canvas { context, canvas in
            let unit = canvas.width / 24
            var body = context
            body.translateBy(x: canvas.width / 2, y: canvas.height / 2)
            body.rotate(by: .degrees(40))
            body.translateBy(x: -canvas.width / 2, y: -canvas.height / 2)
            let light = Path(roundedRect: CGRect(x: 9 * unit, y: 0.8 * unit, width: 6 * unit, height: 13.2 * unit),
                             cornerRadius: 3 * unit)
            var grip = Path()
            grip.move(to: CGPoint(x: 10.2 * unit, y: 14 * unit))
            grip.addLine(to: CGPoint(x: 10.2 * unit, y: 20.6 * unit))
            grip.addArc(center: CGPoint(x: 12 * unit, y: 20.6 * unit), radius: 1.8 * unit,
                        startAngle: .degrees(180), endAngle: .degrees(0), clockwise: true)
            grip.addLine(to: CGPoint(x: 13.8 * unit, y: 14 * unit))
            let stroke = StrokeStyle(lineWidth: 1.7 * unit, lineCap: .round, lineJoin: .round)
            let ink = GraphicsContext.Shading.foreground
            if isLit { body.fill(light, with: ink) }
            body.stroke(light, with: ink, style: stroke)
            body.stroke(grip, with: ink, style: stroke)
            if isLit {
                var rays = Path()
                for (from, by) in [((4.3, 9.2), (-2.0, -0.4)), ((6.2, 5.6), (-1.4, -1.5)), ((9.6, 3.6), (-0.3, -2.0))] {
                    rays.move(to: CGPoint(x: from.0 * unit, y: from.1 * unit))
                    rays.addLine(to: CGPoint(x: (from.0 + by.0) * unit, y: (from.1 + by.1) * unit))
                }
                context.stroke(rays, with: ink, style: stroke)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// 1 曲ぶんの中身 (ジャケットから下)。めくる器と前後の曲への移動は画面の側が置く。
struct ImasQuietSongPage: View {
    /// 歌った人 1 人 (名前の前にアイコンを置く)。
    struct Singer: Identifiable {
        let id: String
        let name: String
        let avatar: AnyView
    }

    /// 「披露」「回収」の 1 行。
    struct Fact: Identifiable {
        enum Emphasis { case normal, strong, muted }
        let label: String
        let value: String
        var emphasis: Emphasis = .normal
        /// `前回から1か月ぶり`。
        var since: String? = nil
        var id: String { label }
    }

    /// 折った本数のボタン。
    struct Glowstick {
        let count: Int
        let accessibilityLabel: String
        /// 押すと 1 本足す。
        let onAdd: () -> Void
        let lessTitle: String
        let onLess: () -> Void
        let clearTitle: String
        let onClear: () -> Void
        let editTitle: String
        let onEdit: () -> Void
    }

    /// 前の曲・次の曲。
    struct Neighbor {
        /// `前の曲` / `次の曲`。
        let caption: String
        let title: String
        let action: () -> Void
    }

    let artwork: AnyView
    /// 区切りの名前 (`本編` / `アンコール`)。
    let section: String
    let title: String
    /// 曲名の右の添え書き (`Piano ver.`)。
    var titleNote: String? = nil
    /// 担当が歌った曲の 1 行。担当が歌っていなければ nil。
    var pickLine: String? = nil
    /// ユニット名とオリメンの札 (`ゆめぱしー・オリメン`)。
    var unitLine: String? = nil
    var singers: [Singer] = []
    /// 1 人ずつ並べないときの歌唱者の 1 行 (`全員（13人）`)。
    var singersLine: String? = nil
    var facts: [Fact] = []

    /// `試聴`。音源が無ければ nil。
    var previewTitle: String? = nil
    var isPreviewing: Bool = false
    var onPreview: () -> Void = {}
    var likeCount: Int = 0
    var isLiked: Bool = false
    var likeBusy: Bool = false
    var onLike: () -> Void = {}
    var glowstick: Glowstick? = nil

    let songPageTitle: String
    let onSongPage: () -> Void
    var previous: Neighbor? = nil
    var next: Neighbor? = nil

    @Environment(\.imasTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            artwork
                .frame(maxWidth: .infinity)
                .padding(.top, 6)
            Text(section)
                .imasQuiet(13, .semibold)
                .padding(.top, 22)
            titleText
                .padding(.top, 4)
            if let pickLine {
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(DS.pick)
                        .frame(width: 3, height: 12)
                        .accessibilityHidden(true)
                    Text(pickLine).imasQuiet(12, color: DS.ink2)
                }
                .padding(.top, 6)
            }
            if let unitLine {
                Text(unitLine)
                    .imasQuiet(13, color: DS.ink2)
                    .padding(.top, 8)
            }
            who
            if !facts.isEmpty { factRows }
            actions
            Button(action: onSongPage) {
                HStack(spacing: 4) {
                    Text(songPageTitle).imasQuiet(14, color: theme.accent)
                    Image(systemName: "chevron.right")
                        .font(.imasScaled(11, weight: .semibold))
                        .foregroundStyle(theme.accent)
                }
                .frame(minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
            Spacer(minLength: 12)
            neighbors
        }
        .padding(.horizontal, ImasQuietSong.inset)
        .padding(.top, 4)
    }

    private var titleText: some View {
        let name = Text(title).font(.imasScaled(24, weight: .bold)).foregroundStyle(DS.ink)
        let full: Text = if let titleNote, !titleNote.isEmpty {
            name + Text("  \(titleNote)").font(.imasScaled(14)).foregroundStyle(DS.ink3)
        } else {
            name
        }
        return full
            .lineSpacing(4)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder
    private var who: some View {
        if !singers.isEmpty {
            FlowLayout(spacing: 14, lineSpacing: 6) {
                ForEach(singers) { singer in
                    HStack(spacing: 6) {
                        singer.avatar
                        Text(singer.name).imasQuiet(14, color: DS.ink2).lineLimit(1)
                    }
                }
            }
            .padding(.top, 10)
        } else if let singersLine, !singersLine.isEmpty {
            Text(singersLine)
                .imasQuiet(14, color: DS.ink2)
                .padding(.top, 10)
        }
    }

    private var factRows: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(facts) { fact in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(fact.label)
                        .imasQuiet(14, lineHeight: 20, color: DS.ink3)
                        .frame(width: 77, alignment: .leading)
                    Text(fact.value)
                        .imasQuiet(14, fact.emphasis == .strong ? .semibold : .regular, lineHeight: 20,
                                   color: factColor(fact.emphasis))
                        .monospacedDigit()
                    if let since = fact.since {
                        Text(since)
                            .imasQuiet(14, lineHeight: 20, color: DS.ink3)
                            .monospacedDigit()
                            .lineLimit(1)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 14)
        .overlay(alignment: .top) { DS.line.frame(height: ImasQuiet.hairline) }
        .padding(.top, 18)
    }

    private func factColor(_ emphasis: Fact.Emphasis) -> Color {
        switch emphasis {
        case .normal: DS.ink
        case .strong: theme.accent
        case .muted: DS.ink3
        }
    }

    /// 試聴・Good・折った本数。枠も塗りも置かず、記号と文字だけを並べる。
    private var actions: some View {
        HStack(spacing: 26) {
            if let previewTitle {
                Button(action: onPreview) {
                    label(Image(systemName: isPreviewing ? "stop.circle" : "play.rectangle"), text: previewTitle,
                          color: isPreviewing ? DS.ink : DS.ink2)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isPreviewing ? String(localized: L10n.Design.previewStopTitleA11y(title: previewTitle)) : previewTitle)
            }
            Button(action: onLike) {
                label(Image(systemName: isLiked ? "hand.thumbsup.fill" : "hand.thumbsup"), text: "\(likeCount)",
                      color: isLiked ? DS.pick : DS.ink2)
            }
            .buttonStyle(.plain)
            .disabled(likeBusy)
            .sensoryFeedback(.impact(weight: .light), trigger: isLiked)
            .accessibilityLabel(isLiked ? String(localized: L10n.Design.goodOffA11y) : String(localized: L10n.Design.goodOnA11y))
            .accessibilityValue("\(likeCount)")
            Spacer(minLength: 0)
            if let glowstick {
                Button(action: glowstick.onAdd) {
                    HStack(spacing: 7) {
                        ImasPenlightIcon(isLit: glowstick.count > 0)
                        Text("\(glowstick.count)").font(.imasScaled(14, weight: .medium)).monospacedDigit()
                    }
                    .foregroundStyle(glowstick.count > 0 ? DS.ink : DS.ink2)
                    .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .sensoryFeedback(.impact(weight: .light), trigger: glowstick.count)
                .contextMenu {
                    if glowstick.count > 0 {
                        Button(glowstick.lessTitle, systemImage: "minus", action: glowstick.onLess)
                        Button(glowstick.clearTitle, systemImage: "arrow.counterclockwise", action: glowstick.onClear)
                    }
                    Button(glowstick.editTitle, systemImage: "slider.horizontal.3", action: glowstick.onEdit)
                }
                .accessibilityLabel(glowstick.accessibilityLabel)
                .accessibilityValue(String(localized: L10n.Design.penlightCountA11y(count: glowstick.count)))
                .accessibilityHint(String(localized: L10n.Design.penlightAddHintA11y))
            }
        }
        .padding(.top, 8)
    }

    private func label(_ image: Image, text: String, color: Color) -> some View {
        HStack(spacing: 7) {
            image.font(.imasScaled(18))
            Text(text).font(.imasScaled(14, weight: .medium)).monospacedDigit()
        }
        .foregroundStyle(color)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    /// 前の曲・次の曲。曲名が見えるので、次に何が来るか分かる。
    private var neighbors: some View {
        HStack(alignment: .top, spacing: 16) {
            neighbor(previous, alignment: .leading)
            neighbor(next, alignment: .trailing)
        }
        .padding(.top, 14)
        .padding(.bottom, 16)
        .overlay(alignment: .top) { DS.line.frame(height: ImasQuiet.hairline) }
    }

    @ViewBuilder
    private func neighbor(_ item: Neighbor?, alignment: HorizontalAlignment) -> some View {
        let frameAlignment: Alignment = alignment == .leading ? .leading : .trailing
        if let item {
            Button(action: item.action) {
                VStack(alignment: alignment, spacing: 3) {
                    Text(alignment == .leading ? "‹  \(item.caption)" : "\(item.caption)  ›")
                        .imasQuiet(12, color: DS.ink3)
                    Text(item.title)
                        .imasQuiet(14, .semibold, color: DS.ink2)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: frameAlignment)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(item.caption) \(item.title)")
        } else {
            Color.clear.frame(maxWidth: .infinity).frame(height: 1)
        }
    }
}

extension View {
    /// 行から 1 曲ずつ振り返る画面へ広がる動きの出どころ (iOS 18 から。それより前は普通に開く)。
    @ViewBuilder
    func imasZoomSource(id: some Hashable, in namespace: Namespace.ID) -> some View {
        if #available(iOS 18.0, *) {
            matchedTransitionSource(id: id, in: namespace)
        } else {
            self
        }
    }

    /// 出どころの行から広がって開き、閉じるとその行へ縮む (iOS 18 から)。
    @ViewBuilder
    func imasZoomTransition(sourceID: some Hashable, in namespace: Namespace.ID) -> some View {
        if #available(iOS 18.0, *) {
            navigationTransition(.zoom(sourceID: sourceID, in: namespace))
        } else {
            self
        }
    }
}
