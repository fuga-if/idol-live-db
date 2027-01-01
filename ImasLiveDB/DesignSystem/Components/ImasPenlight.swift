import SwiftUI

// =============================================================================
// ペンライトの指示 (ペンラ芸) の見た目
//
// 光らせない。棒は角のある平らな色の面で、光・ぼかし・グラデーションは使わない
// (グラデーション禁止の規則。担当色のような「人によって違う色」は縞で表す)。
// 白い色が地に溶けないよう、棒には細い墨の縁を必ず引く。
// =============================================================================

/// ペンライトの棒 1 本。
struct ImasPenlightStick: View {
    enum Fill: Hashable {
        /// アイドルの色 (マスタの HEX)。読めなければ縁だけ。
        case hex(String)
        /// 決まった色 (`0xRRGGBB`)。
        case rgb(UInt32)
        /// 各自の担当色 (人によって違う) を縞で。
        case oshi
        /// 色の指示なし (メモだけ)。縁だけ描く。
        case none
    }

    let fill: Fill
    var height: CGFloat = 16

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 1.5, style: .continuous) }

    var body: some View {
        ZStack {
            switch fill {
            case .hex(let hex): shape.fill(Color(hexString: hex, default: .clear))
            case .rgb(let rgb): shape.fill(Self.color(rgb: rgb))
            case .oshi: shape.fill(ImasStripes.vertical(QS.penlights))
            case .none: Color.clear
            }
            shape.strokeBorder(DS.ink.opacity(fill == .none ? 0.45 : 0.3), lineWidth: 1)
        }
        .frame(width: max(5, height * 0.34), height: height)
        .accessibilityHidden(true)
    }

    private static func color(rgb: UInt32) -> Color {
        Color(red: Double((rgb >> 16) & 0xFF) / 255, green: Double((rgb >> 8) & 0xFF) / 255,
              blue: Double(rgb & 0xFF) / 255)
    }
}

/// ペンライトの色を選ぶ札 1 枚 (棒 + 名前)。選んでいる札は墨の枠で囲む。
struct ImasPenlightSwatch: View {
    let fill: ImasPenlightStick.Fill
    let name: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: DS.rControl(DS.Size.chip), style: .continuous)
        Button(action: action) {
            VStack(spacing: DS.sp1) {
                ImasPenlightStick(fill: fill, height: 28)
                Text(name)
                    .font(.imasCaption2)
                    .foregroundStyle(isSelected ? DS.ink : DS.ink2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: 56)
            .contentShape(shape)
            .overlay(shape.strokeBorder(isSelected ? DS.ink : Color.clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// 歌詞の行の下に並ぶペンライトの指示 1 つ: 棒 + メモ。
struct ImasPenlightCueLabel: View {
    let fill: ImasPenlightStick.Fill
    let note: String?
    /// 歌詞プレイヤーで大きく出すとき。
    var size: Size = .compact
    var isActive: Bool = true

    enum Size { case compact, player }

    var body: some View {
        HStack(alignment: .center, spacing: size == .player ? DS.sp2 : 5) {
            ImasPenlightStick(fill: fill, height: stickHeight)
            if let note, !note.isEmpty {
                Text(note)
                    .font(size == .player ? .imasHeading(isActive ? 18 : 14, weight: .bold) : .imasFootnote.weight(.semibold))
                    .foregroundStyle(DS.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
            }
        }
        .opacity(size == .player && !isActive ? 0.55 : 1)
    }

    private var stickHeight: CGFloat {
        switch size {
        case .compact: return 16
        case .player: return isActive ? 30 : 20
        }
    }
}

/// 歌詞プレイヤーで行の直下に流すペンライトの指示 (`ImasPlayerCallLine` の隣り)。
/// いま出す指示だけ大きく、ほかは小さく薄く。
struct ImasPlayerPenlightLine: View {
    let marker: String
    let fill: ImasPenlightStick.Fill
    let note: String?
    /// 読み上げる文 (「ペンライト: 青・サビ頭で一斉に」)。
    let description: String
    let isActive: Bool
    var look: ImasPlayerLook = .karaoke

    var body: some View {
        HStack(alignment: .center, spacing: DS.sp2) {
            Text(marker)
                .font(.imasCaption)
                .foregroundStyle(DS.ink3)
                .frame(width: 16, alignment: .trailing)
            ImasPenlightCueLabel(fill: fill, note: note, size: .player, isActive: isActive)
            Spacer(minLength: 0)
        }
        .padding(.leading, look == .player ? 0 : DS.sp3)
        .animation(.spring(response: 0.3, dampingFraction: 0.85), value: isActive)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(description)
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }
}

// MARK: - 折ったサイリウムの本数 (docs/DESIGN_SYSTEM.md §10.5)

/// 折ったサイリウムの本数を色ごとに並べる (棒 + 呼び名 + 本数。「▮UO 2  ▮UW 1」)。
///
/// - 用途: セトリの行の下段・公演の頭・統計で、自分が折った本数を見せる。
/// - 使わない場面: ペンラ芸の指示 (→ `ImasPenlightCueLabel`)・色の組 (→ `ImasPenlightColorBar`)。
/// - 構成: 色ごとに `ImasPenlightStick` + 「UO 2」を横一列に。並び・呼び名はコア。
///   回り込み (`FlowLayout`) にしない: セトリの紙 (1 つの List 行に全曲) の中で使うと、
///   スクロールで UICollectionView の再配置が止まらず落ちた (2026-11-30)。
/// - 状態: 1 色以上 (0 本の色は来ない)。読み上げはコアの文 1 つにまとめる。
struct ImasGlowstickTally: View {
    let counts: [GlowstickCount]
    let accessibilityLabel: String
    var size: Size = .compact

    enum Size { case compact, large }

    var body: some View {
        HStack(alignment: .center, spacing: size == .large ? DS.Space.gapLoose : DS.sp3) {
            ForEach(counts, id: \.kind.key) { c in
                HStack(alignment: .center, spacing: size == .large ? DS.sp3 : DS.sp2) {
                    ImasPenlightStick(fill: .rgb(c.kind.rgb), height: size == .large ? 20 : 13)
                    Text(c.kind.shortLabel)
                        .font(size == .large ? .imasSubhead.weight(.semibold) : .imasCaption.weight(.semibold))
                        .foregroundStyle(DS.ink2)
                    Text("\(c.count)")
                        .font(size == .large ? .imasDisplay(17) : .imasDisplay(12))
                        .foregroundStyle(DS.ink)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }
}

/// セトリの行の末尾で、サイリウムを 1 本足すボタン (数えている間だけ Good と入れ替わる)。
///
/// - 用途: 参加した公演のセトリで、押すたびに 1 本足す。長押しで色ごとに直すシートを開く。
/// - 構成: 足す色の棒 + 本数 (0 なら「+」)。押すと手応え。
/// - 状態: 0 本 (縁だけの棒と +) / 1 本以上 (塗った棒と本数)。
/// - 長押しは OS の `.contextMenu` にしない: セトリは 1 つの List 行に全曲を載せた紙なので、
///   行ごとの `.contextMenu` は紙全体に掛かり、どの曲を押しても先頭の曲のメニューになる。
struct ImasGlowstickCounter: View {
    let rgb: UInt32
    let shortLabel: String
    let count: Int
    let action: () -> Void
    var onLongPress: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 2) {
            ImasPenlightStick(fill: count > 0 ? .rgb(rgb) : .none, height: 20)
            Text(count > 0 ? "\(count)" : "+")
                .font(.imasDisplay(11))
                .foregroundStyle(count > 0 ? DS.ink : DS.ink3)
        }
        .frame(minWidth: DS.Size.touch, minHeight: DS.Size.touch)
        .contentShape(Rectangle())
        .onTapGesture(perform: action)
        .onLongPressGesture { onLongPress?() }
        .sensoryFeedback(.increase, trigger: count)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(String(localized: L10n.Design.penlightAddA11y(color: shortLabel)))
        .accessibilityValue(String(localized: L10n.Design.penlightCountA11y(count: count)))
        .accessibilityAction(.default, action)
        .accessibilityAction(named: String(localized: L10n.Design.penlightEditA11y)) { onLongPress?() }
    }
}
