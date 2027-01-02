import SwiftUI
import UIKit

/// セトリタブの歌唱表 (公演の画面の部品)。行 = 曲、列 = 出演者、歌った所にその曲での色 (ユニット曲はユニットでの色) の丸。
///
/// 名前を押すとその人の列を残して他を薄くし、歌った曲の行だけを濃く見せる (もう一度押すと戻る)。
/// 曲の列は左に貼り付けたまま、出演者の列だけ横に流れる。
/// 中身 (列の並び・丸の色・曲数) は画像と同じく imas-core (`setlist_share_image.rs`) の答え。
struct ImasQuietSingingMatrix: View {
    let record: SetlistShareImageRecord
    /// 曲の行を押したとき (1 曲ずつ振り返る画面を開く)。
    var onOpenRow: (String) -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var selected: Int?

    private static let songColumn: CGFloat = 150
    private static let memberColumn: CGFloat = 30
    private static let rowHeight: CGFloat = 30
    /// 名前と色の線の間。
    private static let nameGap: CGFloat = 6
    private static let colorBarHeight: CGFloat = 3
    /// 見出しの高さの下限 (6 字の名前がちょうど入る)。
    private static let minimumHeaderHeight: CGFloat = 96

    /// 見出しの高さ。いちばん長い名前が全部入る所まで伸ばす。
    /// 韓国語の名前は 7 字を超えるものが多く、日本語にも 14 字の名前がある。固定の高さだと頭の字が切れる。
    static func headerHeight(names: [String]) -> CGFloat {
        let longest = names.map { VerticalName.height(of: $0) }.max() ?? 0
        return max(minimumHeaderHeight, longest + nameGap + colorBarHeight)
    }

    private var headerHeight: CGFloat { Self.headerHeight(names: record.members.map(\.name)) }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            songColumnView
            ScrollView(.horizontal, showsIndicators: false) {
                VStack(spacing: 0) {
                    memberHeader
                    ForEach(record.rows, id: \.itemId) { row in
                        cells(row)
                    }
                    totalRow
                }
            }
        }
        .background(alignment: .top) { stripes }
        .padding(.vertical, DS.sp3)
        .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.rMD, style: .continuous))
        .padding(.horizontal, DS.Space.screen)
    }

    /// 1 行おきの縞。曲の列と出演者の列にまたがって 1 本に引く (別々に塗ると横スクロールの端で切れて見える)。
    private var stripes: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: headerHeight + 6)
            ForEach(record.rows.indices, id: \.self) { index in
                (index.isMultiple(of: 2) ? DS.ink.opacity(0.03) : Color.clear).frame(height: Self.rowHeight)
            }
        }
        .allowsHitTesting(false)
    }

    // MARK: - 曲の列 (貼り付け)

    private var songColumnView: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(record.matrixSongHeading)
                .imasQuiet(12, color: DS.ink3)
                .frame(height: headerHeight, alignment: .bottomLeading)
                .padding(.bottom, 6)
                .padding(.leading, DS.sp4)
            ForEach(record.rows, id: \.itemId) { row in
                Button {
                    AppAnalytics.tap("show_page.singing_matrix.row")
                    onOpenRow(row.itemId)
                } label: {
                    HStack(spacing: 10) {
                        Text(row.numberLabel)
                            .font(.system(size: 12, weight: .semibold).monospacedDigit())
                            .foregroundStyle(DS.ink3)
                            .frame(width: 20, alignment: .trailing)
                        Text(row.title)
                            .font(.system(size: 13))
                            .foregroundStyle(isHit(row) ? DS.ink : DS.ink3.opacity(0.6))
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                    .frame(width: Self.songColumn, height: Self.rowHeight, alignment: .leading)
                    .padding(.leading, DS.sp4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(row.numberLabel) \(row.title)")
                .accessibilityValue(singersLabel(row))
            }
            Text(record.matrixTotalLabel)
                .imasQuiet(12, color: DS.ink3)
                .frame(width: Self.songColumn, height: Self.rowHeight, alignment: .leading)
                .padding(.leading, DS.sp4)
        }
    }

    // MARK: - 出演者の列

    private var memberHeader: some View {
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(Array(record.members.enumerated()), id: \.element.idolId) { index, member in
                let on = selected == index
                Button {
                    AppAnalytics.tap("show_page.singing_matrix.member")
                    withAnimation(.imasStandard) { selected = on ? nil : index }
                } label: {
                    VStack(spacing: Self.nameGap) {
                        VerticalName(text: member.name)
                            .font(.system(size: VerticalName.fontSize, weight: on ? .bold : .regular))
                            .foregroundStyle(nameColor(index: index, member: member))
                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(Color(hexString: member.color?.base, default: DS.ink3))
                            .frame(width: 14, height: Self.colorBarHeight)
                            .opacity(selected == nil || on ? 1 : 0.3)
                    }
                    .frame(width: Self.memberColumn, height: headerHeight, alignment: .bottom)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(member.name)
                .accessibilityValue(String(localized: L10n.Design.songsCountA11y(count: Int(member.songCount))))
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.bottom, 6)
        .padding(.trailing, DS.sp4)
    }

    private func cells(_ row: SetlistShareRow) -> some View {
        let hit = isHit(row)
        return HStack(spacing: 0) {
            ForEach(Array(row.memberMarks.enumerated()), id: \.offset) { index, mark in
                ZStack {
                    if let mark {
                        Circle()
                            .fill(Color(hexString: mark.isEmpty ? nil : mark, default: DS.ink3))
                            .overlay(Circle().strokeBorder(DS.ink.opacity(scheme == .light ? 0.25 : 0), lineWidth: 0.75))
                            .frame(width: 10, height: 10)
                            .opacity(selected == nil || selected == index ? 1 : (hit ? 0.45 : 0.15))
                    }
                }
                .frame(width: Self.memberColumn, height: Self.rowHeight)
            }
        }
        .padding(.trailing, DS.sp4)
        .accessibilityHidden(true)
    }

    private var totalRow: some View {
        HStack(spacing: 0) {
            ForEach(Array(record.members.enumerated()), id: \.element.idolId) { index, member in
                Text("\(member.songCount)")
                    .font(.system(size: 12, weight: .bold).monospacedDigit())
                    .foregroundStyle(selected == nil || selected == index ? DS.ink2 : DS.ink3.opacity(0.6))
                    .frame(width: Self.memberColumn, height: Self.rowHeight)
            }
        }
        .padding(.trailing, DS.sp4)
        .accessibilityHidden(true)
    }

    // MARK: - 補助

    private func isHit(_ row: SetlistShareRow) -> Bool {
        guard let selected, row.memberMarks.indices.contains(selected) else { return true }
        return row.memberMarks[selected] != nil
    }

    private func nameColor(index: Int, member: SetlistShareMember) -> Color {
        if let selected, selected != index { return DS.ink3.opacity(0.6) }
        return selected == index ? DS.ink : DS.ink2
    }

    /// 行の読み上げ (歌った人の名前)。
    private func singersLabel(_ row: SetlistShareRow) -> String {
        row.memberMarks.enumerated()
            .compactMap { index, mark in
                mark == nil || !record.members.indices.contains(index) ? nil : record.members[index].name
            }
            .joined(separator: "、")
    }
}

/// 狭い列の見出しに縦に入れる名前 (画面の歌唱表と、共有する画像の歌唱表で使う)。
///
/// 日本語・韓国語・中国語は 1 字ずつ縦に積む (長音などは縦向きに回す)。英字の名前は積むと読めず、
/// 字数も多いので、1 行のまま下から上へ読む向きに倒す。文字の大きさは呼ぶ側の `.font` で決める。
struct VerticalName: View {
    /// 積むときの 1 字ぶんの高さ。見出しの高さもこれで数える。
    static let stackedCharacterHeight: CGFloat = 13
    /// 画面の歌唱表の字の大きさ。倒した名前の長さは、選んだときの太字で測る。
    static let fontSize: CGFloat = 12

    let text: String
    var characterHeight: CGFloat = stackedCharacterHeight

    var body: some View {
        if Self.isSideways(text) {
            SidewaysLayout {
                Text(text).lineLimit(1).rotationEffect(.degrees(-90))
            }
        } else {
            VStack(spacing: 0) {
                ForEach(Array(text.enumerated()), id: \.offset) { _, char in
                    Text(String(char))
                        .rotationEffect("ー〜～-—–‐(（)）「」[]【】…".contains(char) ? .degrees(90) : .zero)
                        .frame(height: characterHeight)
                }
            }
            .fixedSize()
        }
    }

    /// 英字で始まり、かな・漢字・ハングルを含まない名前は倒す。
    static func isSideways(_ name: String) -> Bool {
        guard let first = name.unicodeScalars.first, first.properties.isAlphabetic else { return false }
        // 0x2000 からの記号 (’ や Ⅱ) は英字の名前にも入る。
        return name.unicodeScalars.allSatisfy { $0.value < 0x1100 || (0x2000..<0x2E80).contains($0.value) }
    }

    /// 画面の歌唱表で、名前が全部入る高さ。
    static func height(of name: String) -> CGFloat {
        guard isSideways(name) else { return CGFloat(name.count) * stackedCharacterHeight }
        let font = UIFont.systemFont(ofSize: fontSize, weight: .bold)
        return (name as NSString).size(withAttributes: [.font: font]).width.rounded(.up)
    }
}

/// 90° 倒した 1 つの部品を、倒したあとの縦横で並べる (`rotationEffect` は並べるときの大きさを変えない)。
private struct SidewaysLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let size = subviews.first?.sizeThatFits(.unspecified) else { return .zero }
        return CGSize(width: size.height, height: size.width)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: .unspecified)
    }
}
