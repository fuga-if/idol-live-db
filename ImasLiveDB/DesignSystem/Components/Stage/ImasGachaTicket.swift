import SwiftUI

// 称号ガチャの画面と入口の部品 (docs/DESIGN_SYSTEM.md §6.23)。見た目の正本はキャンバス「称号ガチャの入口と画面」。
//
// - 横に並ぶ券 (ALL と各ブランド)。上がブランドの色の面に絵 12 枚、切り取り線の下がコンプリートまでの残り。
// - 出る称号・好きなSSRを選ぶ の格子のセル。
// - 入口 (Pデスクの上・開いたときの帯)。

// MARK: - 絵

/// 正方形の枠いっぱいに称号の絵を置く。
struct ImasGachaPicture: View {
    let art: ImasGachaArt

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                GeometryReader { geo in ImasGachaArtView(art: art, size: geo.size.width) }
            }
            .environment(\.colorScheme, .light)
    }
}

// MARK: - 券

/// 横に並ぶ券 1 枚。
struct ImasGachaTicketCard: View {
    let ticket: GachaTicket
    let art: [ImasGachaArt]
    let onContents: () -> Void

    private var fill: Color { Color(hexString: ticket.color, default: DS.board) }
    private var isComplete: Bool { ticket.remaining == 0 && ticket.total > 0 }

    var body: some View {
        VStack(spacing: 0) {
            top
            notch
            VStack(alignment: .leading, spacing: 0) {
                if isComplete { completeRow } else { remainingRows }
                bar.padding(.top, 8).padding(.bottom, 12)
                counts
            }
            .padding(.horizontal, 20).padding(.top, 4)
            contentsRow
        }
        .background(DS.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(String(localized: L10n.Gacha.ticketA11y(name: ticket.name)))
    }

    private var top: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(ticket.name).font(.imasHeading(34, weight: .black)).lineLimit(1).minimumScaleFactor(0.6)
                .accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: 4), spacing: 7) {
                ForEach(art.indices, id: \.self) { ImasGachaPicture(art: art[$0]) }
            }
            .accessibilityHidden(true)
        }
        .foregroundStyle(ColorMath.onColor(fill))
        .padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(fill)
    }

    /// 切り取り線と、両端の半円の欠け。
    private var notch: some View {
        ImasPerforation(lineWidth: 2)
            .frame(height: 16)
            .padding(.horizontal, 16)
            .overlay {
                HStack {
                    Circle().fill(DS.bg).frame(width: 16, height: 16).offset(x: -8)
                    Spacer()
                    Circle().fill(DS.bg).frame(width: 16, height: 16).offset(x: 8)
                }
            }
            .accessibilityHidden(true)
    }

    private var remainingRows: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .lastTextBaseline) {
                Text(String(localized: L10n.Gacha.ticketToComplete)).font(QS.text(13, weight: .bold))
                Spacer(minLength: 8)
                HStack(alignment: .lastTextBaseline, spacing: 3) {
                    Text(ticket.owned.formatted()).font(QS.num(17))
                    Text("/ \(ticket.total.formatted())").font(QS.num(14)).foregroundStyle(DS.ink2)
                }
            }
            HStack(alignment: .lastTextBaseline, spacing: 6) {
                Text(String(localized: L10n.Gacha.ticketLeft)).font(QS.text(15, weight: .bold))
                Text(ticket.remaining.formatted()).font(QS.num(40)).contentTransition(.numericText())
            }
        }
        .foregroundStyle(DS.ink)
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    private var completeRow: some View {
        HStack(alignment: .lastTextBaseline, spacing: 6) {
            Text(String(localized: L10n.Gacha.ticketComplete)).font(.imasHeading(22, weight: .black)).foregroundStyle(DS.stamp)
            Spacer(minLength: 6)
            Text(String(localized: ticket.urRemaining == 0 ? L10n.Gacha.ticketAllUr : L10n.Gacha.ticketToAllUr))
                .font(QS.text(13, weight: .bold))
            if ticket.urRemaining > 0 { Text(ticket.urRemaining.formatted()).font(QS.num(28)) }
        }
        .foregroundStyle(DS.ink)
        .lineLimit(1).minimumScaleFactor(0.7)
        .frame(minHeight: 58)
        .accessibilityElement(children: .combine)
    }

    /// 集まり具合の棒。コンプリートした後は、全部 UR までの金の棒。
    private var bar: some View {
        let total = max(Double(ticket.total), 1)
        let value = isComplete ? Double(ticket.total - ticket.urRemaining) : Double(ticket.owned)
        return GeometryReader { geo in
            Capsule().fill(DS.sep)
            if value > 0 {
                Capsule().fill(isComplete ? GachaInk.foil(.sr)[2] : DS.ink)
                    .frame(width: max(8, geo.size.width * value / total))
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }

    private var counts: some View {
        HStack(alignment: .top) {
            ForEach(Array(ticket.kinds.enumerated()), id: \.offset) { i, k in
                if i > 0 { Spacer(minLength: 6) }
                VStack(alignment: .leading, spacing: 0) {
                    Text(k.label).font(QS.text(12)).foregroundStyle(DS.ink2)
                    HStack(alignment: .lastTextBaseline, spacing: 0) {
                        Text("\(k.owned)").font(QS.num(17)).foregroundStyle(DS.ink)
                        Text("/\(k.total.formatted())").font(QS.num(12)).foregroundStyle(DS.ink2)
                    }
                }
                .lineLimit(1)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var contentsRow: some View {
        Button(action: onContents) {
            HStack {
                Text(String(localized: L10n.Gacha.ticketContents)).font(QS.text(15, weight: .bold)).foregroundStyle(DS.ink)
                Spacer()
                ImasRowChevron()
            }
            .frame(minHeight: 46)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .top) { Rectangle().fill(DS.sep).frame(height: 1) }
        .padding(.horizontal, 20).padding(.top, 10)
    }
}

// MARK: - ブランドの切り替え

/// 券の上の切り替え。券を横に送ると、下線と並びが付いてくる。
struct ImasGachaTabs: View {
    let names: [String]
    @Binding var selection: Int?

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 20) {
                    ForEach(names.indices, id: \.self) { i in
                        let on = i == (selection ?? 0)
                        Button {
                            withAnimation(.imasStandard) { selection = i }
                        } label: {
                            Text(names[i]).font(.imasHeading(14, weight: .bold))
                                .foregroundStyle(on ? DS.ink : DS.ink2)
                                .lineLimit(1)
                                .frame(minHeight: 44)
                                .overlay(alignment: .bottom) { Rectangle().fill(on ? DS.ink : .clear).frame(height: 3) }
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(on ? .isSelected : [])
                        .id(i)
                    }
                }
                .padding(.horizontal, 20)
            }
            .onChange(of: selection) { _, i in
                withAnimation(.imasStandard) { proxy.scrollTo(i ?? 0, anchor: .center) }
            }
        }
        .overlay(alignment: .bottom) { Rectangle().fill(DS.sep).frame(height: 1) }
        .background(DS.bg)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// 種類の切り替え (名前と、持っている数/全部の数)。
struct ImasGachaKindTabs: View {
    struct Option: Identifiable {
        let kind: GachaItemKind
        let label: String
        /// 「84/459」。候補を選ぶ画面では、選べる数。
        let count: String
        var id: String { label }
    }

    let options: [Option]
    @Binding var selection: GachaItemKind

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options) { o in
                let on = o.kind == selection
                Button {
                    withAnimation(.imasStandard) { selection = o.kind }
                } label: {
                    VStack(spacing: 0) {
                        Text(o.label).font(.imasHeading(14, weight: .bold))
                        Text(o.count).font(QS.num(14))
                    }
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .foregroundStyle(on ? DS.ink : DS.ink2)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .overlay(alignment: .bottom) { Rectangle().fill(on ? DS.ink : .clear).frame(height: 3) }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.horizontal, 12)
        .overlay(alignment: .bottom) { Rectangle().fill(DS.sep).frame(height: 1) }
        .background(DS.bg)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

// MARK: - 格子のセル

/// 出る称号・好きなSSRを選ぶ の 1 つ。持っていないものは破線の枠に名前。
struct ImasGachaEntryCell: View {
    let kind: GachaItemKind
    let title: String
    let rarity: GachaRarity?
    let art: ImasGachaArt
    var isSelected = false

    private var isRound: Bool { kind == .idol }
    private var shape: AnyShape {
        isRound ? AnyShape(Circle()) : AnyShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    var body: some View {
        VStack(spacing: isRound ? 9 : 5) {
            picture
                .overlay(alignment: isRound ? .bottom : .bottomLeading) {
                    if let rarity {
                        ImasGachaRarityChip(rarity: rarity, size: isRound ? 10 : 11)
                            .padding(isRound ? 0 : 5).offset(y: isRound ? 5 : 0)
                    }
                }
                .overlay {
                    if isSelected { shape.stroke(DS.stamp, lineWidth: 3).padding(-3) }
                }
            Text(title).font(QS.text(12, weight: rarity != nil || isSelected ? .bold : .regular))
                .foregroundStyle(rarity != nil || isSelected ? DS.ink : DS.ink2)
                .lineLimit(isRound ? 1 : 2, reservesSpace: true)
                .minimumScaleFactor(isRound ? 0.7 : 1)
                .multilineTextAlignment(isRound ? .center : .leading)
                .frame(maxWidth: .infinity, alignment: isRound ? .center : .leading)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(rarity.map { String(localized: L10n.Gacha.contentsOwnedA11y(title: title, rarity: gachaRarityLabel(rarity: $0))) }
            ?? String(localized: L10n.Gacha.contentsMissingA11y(title: title)))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private var picture: some View {
        if rarity != nil || isSelected {
            ImasGachaPicture(art: art)
        } else {
            Color.clear.aspectRatio(1, contentMode: .fit)
                .overlay {
                    Text(title).font(QS.text(isRound ? 11 : 13, weight: .bold)).foregroundStyle(DS.ink3)
                        .multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.7).padding(8)
                }
                .overlay { shape.stroke(DS.perforation, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])) }
        }
    }
}

/// もう一度出た UR (好きなSSRを選ぶ の頭)。
struct ImasGachaAgainPlate: View {
    let art: ImasGachaArt
    let text: String

    var body: some View {
        HStack(spacing: 12) {
            ImasGachaArtView(art: art, size: 52).environment(\.colorScheme, .light)
            VStack(alignment: .leading, spacing: 3) {
                ImasGachaRarityChip(rarity: .ur, size: 12)
                Text(text).font(QS.text(14, weight: .bold)).foregroundStyle(DS.boardInk).lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .background(DS.board, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 昇格

/// 1 枚ずつの場面で、もう一度出て上がったときに札の上へ出す「昇格」と、前と後のレア度。
struct ImasGachaRankUp: View {
    let from: GachaRarity
    let to: GachaRarity

    var body: some View {
        VStack(spacing: 10) {
            Text(String(localized: L10n.Gacha.showRankUp)).font(.imasHeading(34, weight: .black)).foregroundStyle(QS.ink)
            HStack(spacing: 10) {
                ImasGachaRarityChip(rarity: from, size: 17).opacity(0.6)
                Image(systemName: "arrow.right").font(.imasScaled(17, weight: .bold)).foregroundStyle(GachaInk.gold)
                ImasGachaRarityChip(rarity: to, size: 22)
            }
        }
        .dynamicTypeSize(.large)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(String(localized: L10n.Gacha.showRankUp)) \(gachaRarityLabel(rarity: from)) → \(gachaRarityLabel(rarity: to))")
    }
}

// MARK: - 入口

/// Pデスクの上に置く入口。絵の列・名前・今日の無料・持っている pt。
struct ImasGachaEntryCard: View {
    let art: [ImasGachaArt]
    /// 今日の無料が残っているか。使った後は名前と pt だけ。
    let isFree: Bool
    let balance: Int?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    ForEach(art.indices, id: \.self) { ImasGachaArtView(art: art[$0], size: 52) }
                }
                .environment(\.colorScheme, .light)
                .padding(.leading, 16).padding(.top, 14)
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 66, alignment: .leading)
                .clipped()
                .accessibilityHidden(true)
                HStack {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(String(localized: L10n.Gacha.title)).font(.imasHeading(18, weight: .black)).foregroundStyle(DS.boardInk)
                        if isFree {
                            Text(String(localized: L10n.Gacha.entryFree)).font(QS.text(15, weight: .bold)).foregroundStyle(GachaInk.gold)
                        }
                    }
                    .lineLimit(1).minimumScaleFactor(0.7)
                    Spacer(minLength: 8)
                    if let balance {
                        HStack(alignment: .lastTextBaseline, spacing: 1) {
                            Text("\(balance)").font(QS.num(22)).foregroundStyle(DS.boardInk)
                            Text("pt").font(QS.text(12, weight: .bold)).foregroundStyle(DS.boardDim)
                        }
                    }
                    Image(systemName: "chevron.right").font(.imasScaled(13, weight: .semibold)).foregroundStyle(DS.boardDim)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 13)
            }
            .background(DS.board)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.imasPress)
        .accessibilityElement(children: .combine)
    }
}

/// アプリを開いたとき、タブバーの上に出す帯。
struct ImasGachaBand: View {
    let art: [ImasGachaArt]
    let onDraw: () -> Void
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 5) {
                ForEach(art.indices, id: \.self) { ImasGachaArtView(art: art[$0], size: 38) }
            }
            .environment(\.colorScheme, .light)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(String(localized: L10n.Gacha.title)).font(QS.text(14, weight: .bold)).foregroundStyle(DS.boardInk)
                Text(String(localized: L10n.Gacha.entryFree)).font(QS.text(13, weight: .bold)).foregroundStyle(GachaInk.gold)
            }
            .lineLimit(1).minimumScaleFactor(0.7)
            .accessibilityElement(children: .combine)
            Spacer(minLength: 4)
            Button(action: onDraw) {
                Text(String(localized: L10n.Gacha.entryDraw)).font(QS.text(15, weight: .bold)).foregroundStyle(DS.board)
                    .padding(.horizontal, 18).frame(minHeight: 44)
                    .background(DS.boardInk, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.imasPress)
            Button(action: onClose) {
                Image(systemName: "xmark").font(.imasScaled(13, weight: .bold)).foregroundStyle(DS.boardDim)
                    .frame(width: 40, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: L10n.Common.actionClose))
        }
        .padding(.leading, 12)
        .frame(minHeight: 62)
        .background(DS.board, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .frame(maxWidth: 520)
        .padding(.horizontal, 12).padding(.bottom, 10)
    }
}
