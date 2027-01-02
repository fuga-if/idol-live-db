import SwiftUI

// =============================================================================
// みんなの投票の部品 (docs/DESIGN_SYSTEM.md §6.18〜§6.21)
//
// ImasVoteTray     投票券の帯。画面の下に固定し、券 3 枚 (使った分は点線の空き枠)・残り N 票・「候補を足す」。
// ImasPickTray     選んだ数の帯。まとめて選ぶ画面の下に固定する (「3公演 · 候補 94曲」)。
// ImasUnitFace     ユニットの顔。端末の画像が最優先、無ければ 48pt 以上は「集合」(メンバーの判子を円に寄せる)、
//                  未満は「縞」(メンバー色の縦縞の円)。どちらにするか・並べ方・縞の色はコア
//                  (`unitEmblemStyle` / `unitGatherLayout` / `unitStripeColors`)。
// ImasUnitMembers  ユニット全員の顔 (お題の結果)。表彰台は枠の中に、ランキングの行は折り返して並べ、1 人も省かない。
//                  並べ方と大きさはコア (`unitFaceGrid` / `unitFaceLineSize`)。
// ImasPairAvatar   ペア (アイドル 2 人) の顔。2 人のアイコン (写真か判子) を斜めに重ねる。
// ImasFaceStack    顔を 3 つ重ねたもの。締切まで順位を伏せるお題の行で、選べる候補を見せる。
// ImasSubjectPlate 主役の名札。お題の頭に置き、押すと主役の詳細へ。
// ImasHeaderMenu   区画の見出しの右に置く絞り込みのメニュー (記号 + 今の値)。
// =============================================================================

// MARK: - 投票券の帯

/// 投票券の帯。開催中のお題の詳細の下に固定する (`safeAreaInset(edge: .bottom)`)。
///
/// - 用途: 自分の残りの票と「候補を足す」をいつも見せる (ランキングをスクロールしても消えない)。
/// - 使わない: 締切後 (帯を出さない) / 未ログイン (`ImasSignInPrompt`)。
/// - 構成: [券 × total (使った分は点線の空き枠)] [残り N 票] …… [＋ 候補を足す]。上に切り取り線、面は `DS.surface`。
/// - 状態: `onAdd` が nil なら「候補を足す」を出さない (指定候補のお題・残り 0)。`message` は失敗の一言 (朱)。
struct ImasVoteTray: View {
    let total: Int
    let used: Int
    /// 「残り 2 票」/「投票済み」(コアの `pollVoteTray`)。
    let remainingLabel: String
    var addTitle: String = String(localized: L10n.Design.pollAddCandidate)
    var isBusy: Bool = false
    var message: String? = nil
    var onAdd: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.gapTight) {
            HStack(spacing: DS.Space.gap) {
                HStack(spacing: DS.Space.gapTight) {
                    ForEach(0..<max(total, 0), id: \.self) { index in
                        ticket(used: index < used)
                    }
                }
                .accessibilityHidden(true)
                Text(remainingLabel)
                    .imasText(.rowLabel)
                    .lineLimit(1)
                Spacer(minLength: DS.Space.gap)
                if let onAdd {
                    ImasButton(title: addTitle, systemImage: "plus", role: .secondary, size: .small,
                               isLoading: isBusy, action: onAdd)
                        .disabled(isBusy)
                }
            }
            if let message {
                Text(message).imasText(.note, color: DS.danger)
            }
        }
        .padding(.horizontal, DS.Space.screen)
        .padding(.vertical, DS.Space.gap)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DS.surface)
        .overlay(alignment: .top) { ImasPerforation(color: DS.perforation) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(remainingLabel)
    }

    /// 券 1 枚。残っている券は墨の線の紙、使った券は点線の空き枠。
    private func ticket(used: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: DS.rTag, style: .continuous)
        return Group {
            if used {
                shape.strokeBorder(DS.ink3, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            } else {
                shape.fill(DS.ticket)
                    .overlay(shape.strokeBorder(DS.ink, lineWidth: 1.5))
                    .overlay(
                        Image(systemName: "hand.thumbsup.fill")
                            .font(.imasScaled(10, weight: .bold))
                            .foregroundStyle(DS.ticketInk)
                    )
            }
        }
        .frame(width: 22, height: 30)
    }
}

/// 選んだ数の帯。まとめて選ぶ画面の下に固定する。見た目は投票券の帯と同じで、券が無い。
struct ImasPickTray: View {
    let text: String
    /// 選べなかったときの一言 (朱)。
    var message: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.gapTight) {
            Text(text).imasText(.rowLabel).monospacedDigit()
            if let message {
                Text(message).imasText(.note, color: DS.danger)
            }
        }
        .padding(.horizontal, DS.Space.screen)
        .padding(.vertical, DS.Space.gap)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DS.surface)
        .overlay(alignment: .top) { ImasPerforation(color: DS.perforation) }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - ユニットの顔

/// ユニットの顔。端末にユニットの画像があればそれ (`ImasUnitAvatar`)、無ければメンバーから組む。
///
/// - 用途: みんなの投票の候補・主役・一覧の行の顔。
/// - 使わない: ユニットの一覧・名札 (`ImasUnitRow` / `ImasUnitCell` は今の `ImasUnitAvatar` のまま)。
/// - 構成: 48pt 以上は「集合」(メンバーの判子を円に寄せる。7 人以上は先頭 5 人 +「+N」)、未満は「縞」(メンバー色の縦縞)。
/// - 状態: メンバーが読めないとき・色が 1 つも無いときは `ImasUnitAvatar` (ブランド色 + 記号)。
struct ImasUnitFace: View {
    struct Member: Hashable {
        let label: String
        let color: String?
        var imageURL: URL? = nil
    }

    let unit: Unit
    let members: [Member]
    var size: CGFloat = 40

    @Environment(\.colorScheme) private var scheme
    @State private var imageService = CustomImageService.shared

    var body: some View {
        if imageService.imageURL(for: unit.id, kind: .unit) != nil || members.isEmpty {
            ImasUnitAvatar(unit: unit, size: size)
        } else {
            switch unitEmblemStyle(sizePt: Double(size)) {
            case .gather: gather
            case .stripe: stripe
            }
        }
    }

    private var gather: some View {
        let layout = unitGatherLayout(memberCount: UInt32(members.count))
        return ZStack(alignment: .topLeading) {
            Circle().fill(DS.surface2)
            ForEach(Array(layout.slots.enumerated()), id: \.offset) { index, slot in
                if index < members.count {
                    let m = members[index]
                    let d = CGFloat(slot.d) * size
                    ImasAvatar(label: m.label, seed: m.color, size: d, imageURL: m.imageURL, reservesPickRing: false)
                        .frame(width: d, height: d)
                        .position(x: CGFloat(slot.x) * size, y: CGFloat(slot.y) * size)
                }
            }
            if layout.overflow > 0 {
                Text("+\(layout.overflow)")
                    .font(.imasMono(size * 0.16, weight: .bold))
                    .foregroundStyle(DS.ink2)
                    .position(x: size * 0.78, y: size * 0.8)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(DS.line, lineWidth: 1))
        .accessibilityElement()
        .accessibilityLabel(unit.displayName)
    }

    @ViewBuilder private var stripe: some View {
        let colors = unitStripeColors(memberColors: members.map(\.color))
        if colors.isEmpty {
            ImasUnitAvatar(unit: unit, size: size)
        } else {
            HStack(spacing: 0) {
                ForEach(Array(colors.enumerated()), id: \.offset) { _, hex in
                    Rectangle().fill(ImasTheme.derive(seed: hex, scheme: scheme).accent)
                }
            }
            .frame(width: size, height: size)
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(DS.line, lineWidth: 1))
            .accessibilityElement()
            .accessibilityLabel(unit.displayName)
        }
    }
}

// MARK: - ユニット全員の顔

/// ユニット全員の顔。お題の結果で、誰のいるユニットかをひと目で見せる。
///
/// - 用途: お題の結果の表彰台 (`box`) と、ランキング・区分の行の名前の下 (`line`)。
/// - 使わない: 一覧の行・名札など 1 つの丸で足りる所 (`ImasUnitFace`)。
/// - 構成: `ImasAvatar` を人数ぶん。重ねず、「+N」で省かない。人数が多いほど小さくする。
struct ImasUnitMembers: View {
    enum Arrangement {
        /// 枠の中にいちばん大きく並べる (段ごとに中央寄せ)。
        case box(width: CGFloat, height: CGFloat)
        /// 幅いっぱいに並べて折り返す。
        case line
    }

    let unitName: String
    let members: [ImasUnitFace.Member]
    let arrangement: Arrangement

    var body: some View {
        Group {
            switch arrangement {
            case let .box(width, height): box(width: width, height: height)
            case .line:
                FlowLayout(spacing: 3) {
                    ForEach(members.indices, id: \.self) { face($0, size: CGFloat(unitFaceLineSize(count: UInt32(members.count)))) }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(unitName)
    }

    private func box(width: CGFloat, height: CGFloat) -> some View {
        let grid = unitFaceGrid(count: UInt32(members.count), width: Double(width), height: Double(height))
        let columns = Int(grid.columns)
        return VStack(spacing: CGFloat(grid.gap)) {
            ForEach(0..<Int(grid.rows), id: \.self) { row in
                HStack(spacing: CGFloat(grid.gap)) {
                    ForEach(row * columns..<min((row + 1) * columns, members.count), id: \.self) { face($0, size: CGFloat(grid.side)) }
                }
            }
        }
        .frame(width: width, height: height)
    }

    private func face(_ index: Int, size: CGFloat) -> some View {
        let m = members[index]
        return ImasAvatar(label: m.label, seed: m.color, size: size, imageURL: m.imageURL, reservesPickRing: false)
    }
}

// MARK: - ペアの顔

/// ペア (アイドル 2 人) の顔。1 人目を左上、2 人目を右下に重ねる (後ろの人に紙の色の縁)。
///
/// - 用途: ペアのお題の候補の行・表彰台・主役の無い一覧の行の 1 位。
/// - 構成: `ImasAvatar` 2 つ。アイコンはいつも出す (写真か判子)。
struct ImasPairAvatar: View {
    struct Person: Hashable {
        let label: String
        let color: String?
        var imageURL: URL? = nil
    }

    let first: Person
    let second: Person
    /// 外形の一辺。1 人ぶんは 7 割。
    var size: CGFloat = 40

    var body: some View {
        let d = size * 0.7
        ZStack(alignment: .topLeading) {
            ImasAvatar(label: first.label, seed: first.color, size: d, imageURL: first.imageURL, reservesPickRing: false)
            ImasAvatar(label: second.label, seed: second.color, size: d, imageURL: second.imageURL, reservesPickRing: false)
                .background(Circle().fill(DS.surface).padding(-1.5))
                .offset(x: size - d, y: size - d)
        }
        .frame(width: size, height: size, alignment: .topLeading)
        .accessibilityElement()
        .accessibilityLabel(String(localized: L10n.Design.pairA11y(first: first.label, second: second.label)))
    }
}

// MARK: - 重ねた顔

/// 顔を 3 つまで重ねる。1 つだけの顔 (1 位・主役) と見分けがつくので、順位を伏せたお題の行で
/// 「この中から選ぶ」を見せるのに使う。
///
/// - 用途: 締切まで順位を伏せるお題の一覧の行 (投票する前)。
/// - 構成: 円い顔は上に 1 つ・下に 2 つ、四角い絵 (ジャケ) は左上から右下へずらす。手前ほど若い番号で、
///   重なる境に紙の色の縁を付ける。1 つか 2 つしか無いときは、そのぶん大きくする。
/// - 使わない: 2 人の組そのもの (`ImasPairAvatar`)・ユニット (`ImasUnitFace`)。
struct ImasFaceStack<Face: View>: View {
    enum Shape { case round, square }

    let count: Int
    var shape: Shape = .round
    /// 何番目の顔を、一辺いくつで描くか。
    @ViewBuilder let face: (_ index: Int, _ size: CGFloat) -> Face

    private struct Slot {
        let x: CGFloat
        let y: CGFloat
        let d: CGFloat
    }

    var body: some View {
        let slots = Self.slots(count: count, shape: shape)
        ZStack(alignment: .topLeading) {
            ForEach(Array(slots.enumerated()).reversed(), id: \.offset) { index, slot in
                face(index, slot.d)
                    .frame(width: slot.d, height: slot.d)
                    // いちばん奥の顔には縁が要らない (下に何も無い)。
                    .background { if index < slots.count - 1 { rim(slot.d) } }
                    .offset(x: slot.x, y: slot.y)
            }
        }
        .frame(width: DS.Size.Face.stack, height: DS.Size.Face.stack, alignment: .topLeading)
        .accessibilityHidden(true)
    }

    @ViewBuilder private func rim(_ d: CGFloat) -> some View {
        switch shape {
        case .round: Circle().fill(DS.surface).padding(-2)
        case .square: RoundedRectangle(cornerRadius: DS.rArtwork(d) + 2, style: .continuous).fill(DS.surface).padding(-2)
        }
    }

    private static func slots(count: Int, shape: Shape) -> [Slot] {
        switch (shape, min(count, 3)) {
        case (_, ..<1): return []
        case (.round, 1): return [Slot(x: 4, y: 4, d: 40)]
        case (.round, 2): return [Slot(x: 2, y: 2, d: 30), Slot(x: 16, y: 16, d: 30)]
        case (.round, _): return [Slot(x: 11.5, y: 0.5, d: 25), Slot(x: 0, y: 22, d: 25), Slot(x: 23, y: 22, d: 25)]
        case (.square, 1): return [Slot(x: 0, y: 0, d: 48)]
        case (.square, 2): return [Slot(x: 0, y: 0, d: 36), Slot(x: 12, y: 12, d: 36)]
        case (.square, _): return [Slot(x: 0, y: 0, d: 30), Slot(x: 9, y: 9, d: 30), Slot(x: 18, y: 18, d: 30)]
        }
    }
}

// MARK: - 主役の名札

/// お題の主役の名札。詳細の頭 (題の上) に置き、押すと主役の詳細を開く。
///
/// - 構成: [顔 40] [印字 (「主役 · IDOL」) / 名前] [›]。面は `DS.surface`、角は `DS.rCard`。
/// - 使わない: 一覧の行 (行は題の上の印字 `pollRowImprint` で主役を言う)。
struct ImasSubjectPlate<Face: View>: View {
    let imprint: String
    let name: String
    var action: (() -> Void)? = nil
    @ViewBuilder var face: Face

    var body: some View {
        let content = HStack(spacing: DS.Space.rowGap) {
            face
            VStack(alignment: .leading, spacing: 2) {
                Text(imprint).imasText(.imprint, color: DS.ink3).lineLimit(1)
                Text(name).imasText(.rowTitle).lineLimit(2)
            }
            Spacer(minLength: DS.Space.gap)
            if action != nil { ImasRowChevron() }
        }
        .padding(.horizontal, DS.Space.rowH)
        .padding(.vertical, DS.Space.gap)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.rCard, style: .continuous))
        .imasSurfaceEdge(cornerRadius: DS.rCard)
        if let action {
            Button(action: action) { content.contentShape(Rectangle()) }
                .buttonStyle(.imasPress)
                .accessibilityHint(String(localized: L10n.Design.pollOpenSubjectA11y))
        } else {
            content
        }
    }
}

// MARK: - 見出しの右のメニュー

/// 区画の見出しの右に置く絞り込みのメニュー (「すべて ⌄」)。押すとその場に選択肢が出る。
///
/// - 用途: 一覧の区画の中身を端末で絞る (お題の種類)。値の多い切り替えを画面の頭のチップの列にしない。
/// - 構成: 記号 + 今の値 + 上下の矢印。文字は墨、地なし。
struct ImasHeaderMenu<Option: Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    let label: (Option) -> String
    var systemImage: String = "line.3.horizontal.decrease"

    var body: some View {
        Menu {
            Picker("", selection: $selection) {
                ForEach(options, id: \.self) { Text(label($0)).tag($0) }
            }
        } label: {
            ImasHeaderMenuLabel(title: label(selection), systemImage: systemImage)
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// 見出しの右のメニューで、絞る軸が 2 つ以上あるもの (お題の種類 + カテゴリ)。
/// 見た目は `ImasHeaderMenu` と同じ。中身は見出し付きの `Section` と選択の `Toggle` を並べる
/// (Toggle はメニューの中で選んだ印が付く)。`title` は今の値をまとめた言葉。
struct ImasHeaderFilterMenu<Content: View>: View {
    let title: String
    var systemImage: String = "line.3.horizontal.decrease"
    @ViewBuilder let content: () -> Content

    var body: some View {
        Menu(content: content) {
            ImasHeaderMenuLabel(title: title, systemImage: systemImage)
        }
        .sensoryFeedback(.selection, trigger: title)
    }
}

/// 見出しの右のメニューの顔: 記号 + 今の値 + 上下の矢印。文字は墨、地なし。
private struct ImasHeaderMenuLabel: View {
    let title: String
    let systemImage: String

    var body: some View {
        HStack(spacing: DS.Space.gapTight) {
            Image(systemName: systemImage).font(.imasScaled(12, weight: .semibold))
            Text(title).font(.imasScaled(14, weight: .semibold))
            Image(systemName: "chevron.up.chevron.down").font(.imasScaled(10, weight: .semibold))
        }
        .foregroundStyle(DS.ink)
    }
}
