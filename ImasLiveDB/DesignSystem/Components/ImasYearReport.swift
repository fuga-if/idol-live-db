import SwiftUI

// =============================================================================
// 今年の P 活動報告 (1 年の記録をめくって見せる物語) の部品。
//
// 地は客席の闇 (電光掲示板と同じ暗い板)。SNS に貼る画像と「ぜんぶ」は明るい紙。
// 動きは `animate` が真になったときに 1 回だけ。動きを減らす設定では最後の形をそのまま出す
// (呼ぶ側が `animate` を真のまま、部品が `accessibilityReduceMotion` を見て動かさない)。
//
// ImasStoryProgress        上の細い進み具合 (ページ数ぶんの棒)
// ImasYearCountUp          数え上がる大きな数
// ImasYearStubRow          ① 参加した公演の半券の行 (同じライブの DAY はまとめた 1 行)
// ImasYearStubRoll         ① 半券の行が下から流れてくる束 (入りきらなければその中だけスクロール)
// ImasYearHeadline         題と、右に大きな数 (回収した曲・初披露・シェアのページ)
// ImasYearSongGroups       ② はじめて回収した曲を公演ごとに (同じ盤の曲はジャケット 1 枚にまとめる)
// ImasYearNameGroups       ③ 初披露を見た曲を公演ごとに (曲名だけ)
// ImasYearComebackRow      ④ 久しぶりに歌われた曲の 1 行 (何年ぶりか・前はいつか)
// ImasYearVenueRow         ⑤ 行った会場の 1 行 (公演の数・見たライブ)
// ImasYearPageScroll       ③〜⑤ の縦に送る入れ物 (読み始めたら知らせる)
// ImasYearBoardRow         暗い板の上の名前と数の 1 行 (使った金額の費目)
// ImasJapanTileMap         ⑤ 都道府県の升の地図 (行った県が順に灯る)
// ImasYearShareTile        ⑦ シェアする画像の 1 枚 (画像そのものは Views/Share/YearReportShareCard)
// ImasYearLedgerSheet      「〈年〉 年のぜんぶ」の明るい紙 (+ ImasYearLedgerHeading / ImasYearLedgerRow)
// =============================================================================

enum ImasYearReportStyle {
    static let title = Font.imasHeading(24, weight: .heavy)
    static let big = Font.imasDisplay(96, weight: .semibold)
    static let mid = Font.imasDisplay(60, weight: .semibold)
}

/// 上の進み具合。今のページは `progress` (0〜1) まで埋まる。
struct ImasStoryProgress: View {
    let count: Int
    let index: Int
    let progress: Double

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<count, id: \.self) { i in
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(DS.boardLine)
                        Capsule().fill(DS.boardInk)
                            .frame(width: geo.size.width * fill(i))
                    }
                }
                .frame(height: 3)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(String(localized: L10n.Design.pageA11y(total: count, page: index + 1)))
    }

    private func fill(_ i: Int) -> CGFloat {
        i < index ? 1 : (i == index ? CGFloat(min(max(progress, 0), 1)) : 0)
    }
}

/// 数え上がる大きな数 (動きを減らす設定では最初から最後の数)。
struct ImasYearCountUp: View {
    let value: Int
    var font: Font = ImasYearReportStyle.mid
    let animate: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Double = 0

    var body: some View {
        Text("\(Int(shown.rounded()))")
            .font(font)
            .monospacedDigit()
            .foregroundStyle(DS.boardInk)
            .contentTransition(.numericText(value: shown))
            .onAppear { run() }
            .onChange(of: animate) { _, _ in run() }
            .accessibilityLabel("\(value)")
    }

    private func run() {
        guard animate, !reduceMotion else {
            shown = Double(value)
            return
        }
        shown = 0
        withAnimation(.easeOut(duration: 0.9)) { shown = Double(value) }
    }
}

/// ① 半券の 1 行 (日付・公演・会場・配信の札)。日付は「4/25」「4/25–26」。
struct ImasYearStubRow: View {
    let dateLabel: String
    let title: String
    let venue: String?
    /// 「配信」「一部配信」。全部現地なら無し。
    let streamLabel: String?

    var body: some View {
        HStack(alignment: .center, spacing: DS.Space.gap) {
            Text(dateLabel)
                .font(.imasDisplay(14))
                .monospacedDigit()
                .foregroundStyle(DS.boardInk)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: 66, alignment: .leading)
            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: DS.Space.gapTight) {
                    Text(title).font(.imasCaption.weight(.bold)).foregroundStyle(DS.boardInk).lineLimit(2)
                    if let streamLabel {
                        Text(streamLabel)
                            .font(.imasMono(9))
                            .foregroundStyle(DS.lamp)
                            .padding(.horizontal, 3)
                            .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(DS.lamp, lineWidth: 1))
                            .fixedSize()
                    }
                }
                if let venue {
                    Text(venue).font(.imasCaption2).foregroundStyle(DS.boardDim).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
        .overlay(alignment: .bottom) { ImasYearBoardDash() }
        .accessibilityElement(children: .combine)
    }
}

/// 半券の行の下の点線。
private struct ImasYearBoardDash: View {
    var body: some View {
        Rectangle().fill(DS.boardLine).frame(height: 1)
            .mask(HStack(spacing: 3) { ForEach(0..<80, id: \.self) { _ in Rectangle().frame(width: 3) } })
    }
}

/// ① 半券の束。下から流れて上がってくる (動きを減らす設定では止まったまま)。
/// 行が入りきらないときはこの中だけスクロールできる (下の行が切れて見えない形にしない)。
struct ImasYearStubRoll<Row: View>: View {
    let count: Int
    let animate: Bool
    /// 指でスクロールしている間だけ真 (読んでいる間はページを進めないため)。iOS 18 から。
    var onScrolling: (Bool) -> Void = { _ in }
    @ViewBuilder let row: (Int) -> Row

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var offset: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            ScrollView(.vertical) {
                LazyVStack(spacing: 0) {
                    ForEach(0..<count, id: \.self) { row($0) }
                }
                .offset(y: offset)
                .padding(.bottom, DS.Space.gap)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicatorsFlash(onAppear: true)
            .modifier(ScrollingReporter(onScrolling: onScrolling))
            .onAppear { run(height: geo.size.height) }
            .onChange(of: animate) { _, _ in run(height: geo.size.height) }
        }
        .clipped()
        .overlay(alignment: .top) { Rectangle().fill(DS.boardLine).frame(height: 1) }
    }

    private func run(height: CGFloat) {
        guard animate, !reduceMotion else {
            offset = 0
            return
        }
        offset = height
        withAnimation(.timingCurve(0.25, 0.1, 0.25, 1, duration: min(3, 1.0 + Double(count) * 0.15))) { offset = 0 }
    }
}

/// スクロール中かを知らせる (iOS 17 では知らせない)。
private struct ScrollingReporter: ViewModifier {
    let onScrolling: (Bool) -> Void

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.onScrollPhaseChange { _, phase in onScrolling(phase != .idle) }
        } else {
            content
        }
    }
}

/// 物語のページの題。数があれば右に大きく出す (「はじめて回収した曲 …… 228 曲」)。
struct ImasYearHeadline: View {
    let title: String
    var value: Int? = nil
    var unit: String = ""
    /// 題の下の 1 行。
    var note: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(title)
                    .font(ImasYearReportStyle.title)
                    .foregroundStyle(DS.boardInk)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: DS.Space.gap)
                if let value {
                    ImasYearCountUp(value: value, font: .imasDisplay(34, weight: .bold), animate: true)
                    Text(unit).font(.imasCaption.weight(.bold)).foregroundStyle(DS.boardDim)
                }
            }
            if let note {
                Text(note).font(.imasCaption.weight(.bold)).foregroundStyle(DS.boardDim)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// ② 回収した曲を公演ごとに並べる。
///
/// 公演の頭 (ブランドの色の棒・日付・ライブ名・曲の数) の下に、同じ盤の曲はジャケット 1 枚と曲名を全部、
/// 1 曲だけの盤は小さなジャケットと曲名を 2 列で。曲名は必ず出す (ジャケットだけでは何の曲か読めない)。
struct ImasYearSongGroups: View {
    struct Song: Identifiable {
        let id: String
        let title: String
        /// 「初披露」「16 年 1 か月ぶり」。
        var note: String? = nil
    }

    struct Album {
        let imageURL: URL?
        let songs: [Song]
    }

    struct Group: Identifiable {
        let id: String
        let dateLabel: String
        let title: String
        /// 「11 曲」。
        let countLabel: String
        let bar: Color
        /// 2 曲以上の盤が先、1 曲ずつの盤が後。
        let albums: [Album]
    }

    let groups: [Group]
    var seed: String? = nil
    /// 指で触った (読み始めたので、もう自動でめくらない)。
    var onTouch: () -> Void = {}

    var body: some View {
        ScrollView(.vertical) {
            LazyVStack(alignment: .leading, spacing: DS.Space.section) {
                ForEach(groups) { group in
                    VStack(alignment: .leading, spacing: DS.Space.gapLoose) {
                        heading(group)
                        ForEach(Array(group.albums.filter { $0.songs.count > 1 }.enumerated()), id: \.offset) { _, album in
                            shared(album)
                        }
                        singles(group.albums.filter { $0.songs.count == 1 })
                    }
                }
            }
            .padding(.vertical, DS.Space.gap)
            .padding(.bottom, DS.Space.section)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicatorsFlash(onAppear: true)
        .simultaneousGesture(DragGesture(minimumDistance: 4).onChanged { _ in onTouch() })
    }

    private func heading(_ group: Group) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DS.Space.gap) {
            Text(group.dateLabel).font(.imasDisplay(14)).monospacedDigit().foregroundStyle(DS.boardInk).fixedSize()
            Text(group.title).font(.imasFootnote.weight(.heavy)).foregroundStyle(DS.boardInk).lineLimit(2)
            Spacer(minLength: DS.Space.gap)
            Text(group.countLabel).font(.imasCaption.weight(.bold)).foregroundStyle(DS.boardDim).fixedSize()
        }
        .padding(.leading, 10)
        .overlay(alignment: .leading) { Rectangle().fill(group.bar).frame(width: 3.5) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    /// 同じ盤の曲: ジャケット 1 枚と、曲名を全部。
    private func shared(_ album: Album) -> some View {
        HStack(alignment: .center, spacing: DS.Space.gapLoose) {
            ImasArtwork(title: album.songs[0].title, seed: seed, size: 54, imageURL: album.imageURL)
                .accessibilityHidden(true)
            FlowLayout(spacing: 14, lineSpacing: 5) {
                ForEach(album.songs) { song in
                    Text(song.title).font(.imasFootnote.weight(.bold)).foregroundStyle(DS.boardInk)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// 1 曲だけの盤を 2 列に。
    private func singles(_ albums: [Album]) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DS.Space.gapLoose, alignment: .topLeading), count: 2),
                  alignment: .leading, spacing: DS.Space.gap) {
            ForEach(Array(albums.enumerated()), id: \.offset) { _, album in
                HStack(alignment: .center, spacing: DS.Space.gap) {
                    ImasArtwork(title: album.songs[0].title, seed: seed, size: 38, imageURL: album.imageURL)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(album.songs[0].title)
                            .font(.imasCaption.weight(.bold))
                            .foregroundStyle(DS.boardInk)
                            .lineLimit(2)
                        if let note = album.songs[0].note {
                            Text(note)
                                .font(.imasMono(9))
                                .foregroundStyle(DS.lamp)
                                .padding(.horizontal, 3)
                                .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(DS.lamp, lineWidth: 1))
                                .fixedSize()
                        }
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// 物語のページの縦に送る入れ物。指で送り始めたら `onTouch` を呼ぶ (読み始めたので、もう自動でめくらない)。
struct ImasYearPageScroll<Content: View>: View {
    var onTouch: () -> Void = {}
    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollView(.vertical) {
            LazyVStack(alignment: .leading, spacing: 0) { content() }
                .padding(.bottom, DS.Space.section)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicatorsFlash(onAppear: true)
        .simultaneousGesture(DragGesture(minimumDistance: 4).onChanged { _ in onTouch() })
    }
}

/// ③ 曲名を公演ごとに並べる (初披露を見た曲)。公演の頭 (日付・ライブ名・曲の数) の下に、
/// 曲名をブランドの色の印つきで流し込む。公演の間は細い線で区切る。
struct ImasYearNameGroups: View {
    struct Song: Identifiable {
        let id: String
        let title: String
        let mark: Color
    }

    struct Group: Identifiable {
        let id: String
        let dateLabel: String
        let title: String
        /// 「11 曲」。
        let countLabel: String
        let songs: [Song]
    }

    let groups: [Group]
    var onTouch: () -> Void = {}

    var body: some View {
        ImasYearPageScroll(onTouch: onTouch) {
            ForEach(groups) { group in
                VStack(alignment: .leading, spacing: DS.Space.gap) {
                    heading(group)
                    FlowLayout(spacing: 10, lineSpacing: 6) {
                        ForEach(group.songs) { song in
                            Text(song.title)
                                .font(.imasSubhead.weight(.bold))
                                .foregroundStyle(DS.boardInk)
                                .padding(.leading, 8)
                                .overlay(alignment: .leading) {
                                    Rectangle().fill(song.mark).frame(width: 3).padding(.vertical, 2)
                                }
                        }
                    }
                }
                .padding(.vertical, DS.Space.gapLoose)
                .overlay(alignment: .bottom) { ImasYearBoardLine() }
            }
        }
    }

    private func heading(_ group: Group) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DS.Space.gap) {
            Text(group.dateLabel).font(.imasDisplay(14)).monospacedDigit().foregroundStyle(DS.boardInk).fixedSize()
            Text(group.title).font(.imasFootnote.weight(.heavy)).foregroundStyle(DS.boardInk).lineLimit(2)
            Spacer(minLength: DS.Space.gap)
            Text(group.countLabel).font(.imasCaption.weight(.bold)).foregroundStyle(DS.boardDim).fixedSize()
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// 暗い板の上の細い線。
private struct ImasYearBoardLine: View {
    var body: some View { Rectangle().fill(DS.boardLine).frame(height: 1) }
}

/// ④ 久しぶりに歌われた曲の 1 行。左に曲名と歌われた公演、右に何年ぶりかと前の年月。
struct ImasYearComebackRow: View {
    let title: String
    let showLabel: String
    /// 「16 年 1 か月ぶり」。
    let sinceLabel: String
    /// 「前は 2010 年 7 月」。
    let previousLabel: String
    let bar: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: DS.Space.gapLoose) {
                Text(title).font(.imasCallout.weight(.bold)).foregroundStyle(DS.boardInk).lineLimit(2)
                Spacer(minLength: 0)
                Text(sinceLabel).font(.imasHeading(19, weight: .heavy)).foregroundStyle(DS.boardInk)
                    .lineLimit(1).minimumScaleFactor(0.6).layoutPriority(1)
            }
            HStack(alignment: .firstTextBaseline, spacing: DS.Space.gapLoose) {
                Text(showLabel).lineLimit(1)
                Spacer(minLength: 0)
                Text(previousLabel).lineLimit(1).layoutPriority(1)
            }
            .font(.imasCaption.weight(.semibold))
            .foregroundStyle(DS.boardDim)
        }
        .padding(.leading, 14)
        .overlay(alignment: .leading) { Rectangle().fill(bar).frame(width: 4) }
        .padding(.vertical, 14)
        .overlay(alignment: .bottom) { ImasYearBoardLine() }
        .accessibilityElement(children: .combine)
    }
}

/// ⑤ 行った会場の 1 行。左に都道府県、会場の名前の下に見たライブ、右に公演の数。
struct ImasYearVenueRow: View {
    /// 「神奈川」。都道府県の分からない会場は空けておく。
    let prefecture: String?
    let name: String
    let showsLabel: String
    /// 「6 公演」。
    let countLabel: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: DS.Space.gap) {
            Text(prefecture ?? "")
                .font(.imasCaption.weight(.bold))
                .foregroundStyle(DS.boardDim)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: 46, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: DS.Space.gap) {
                    Text(name).font(.imasFootnote.weight(.bold)).foregroundStyle(DS.boardInk).lineLimit(2)
                    Spacer(minLength: 0)
                    Text(countLabel).font(.imasFootnote.weight(.heavy)).foregroundStyle(DS.boardInk).fixedSize()
                }
                Text(showsLabel).font(.imasCaption2).foregroundStyle(DS.boardDim).lineLimit(1)
            }
        }
        .padding(.vertical, 6)
        .overlay(alignment: .bottom) { ImasYearBoardLine() }
        .accessibilityElement(children: .combine)
    }
}

/// 暗い板の上の名前と数の 1 行 (使った金額の費目)。
struct ImasYearBoardRow: View {
    let title: String
    let trailing: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: DS.Space.gap) {
            Text(title).font(.imasCaption.weight(.bold)).foregroundStyle(DS.boardInk)
            Spacer(minLength: DS.Space.gap)
            Text(trailing).font(.imasDisplay(16)).monospacedDigit().foregroundStyle(DS.boardInk)
        }
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) { ImasYearBoardDash() }
        .accessibilityElement(children: .combine)
    }
}

/// ⑤ 都道府県の升の地図 (JIS コードの位置に升を置く。行った県を初めて行った順に灯す)。
struct ImasJapanTileMap: View {
    /// 初めて行った順の JIS コード。
    let lit: [Int]
    let accent: Color
    let animate: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var on = false

    /// JIS コード → (列, 行)。13 列 × 13 行の升に日本の形を寄せて置く。
    static let tiles: [Int: (Int, Int)] = [
        1: (12, 0),
        2: (12, 2), 5: (11, 3), 3: (12, 3), 6: (11, 4), 4: (12, 4),
        17: (9, 5), 16: (10, 5), 15: (11, 5), 7: (12, 5),
        32: (4, 6), 31: (5, 6), 28: (6, 6), 26: (7, 6), 18: (8, 6), 21: (9, 6), 20: (10, 6), 10: (11, 6), 9: (12, 6),
        40: (2, 7), 35: (3, 7), 34: (4, 7), 33: (5, 7), 27: (6, 7), 29: (7, 7), 25: (8, 7), 23: (9, 7), 19: (10, 7), 11: (11, 7), 8: (12, 7),
        42: (0, 8), 41: (1, 8), 44: (2, 8), 30: (6, 8), 24: (7, 8), 22: (9, 8), 14: (10, 8), 13: (11, 8), 12: (12, 8),
        43: (1, 9), 45: (2, 9), 38: (4, 9), 37: (5, 9), 36: (6, 9),
        46: (1, 10), 39: (5, 10),
        47: (0, 12),
    ]

    var body: some View {
        GeometryReader { geo in
            let cell = geo.size.width / 13
            ZStack(alignment: .topLeading) {
                ForEach(Array(Self.tiles.keys).sorted(), id: \.self) { code in
                    let (c, r) = Self.tiles[code]!
                    let order = lit.firstIndex(of: code)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(order != nil && on ? accent : DS.boardLine)
                        .animation(reduceMotion || order == nil ? nil : .easeOut(duration: 0.4)
                            .delay(Double(order ?? 0) * 0.15), value: on)
                        .frame(width: cell - 3, height: cell - 3)
                        .offset(x: CGFloat(c) * cell, y: CGFloat(r) * cell)
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .onAppear { on = animate || reduceMotion }
        .onChange(of: animate) { _, now in
            on = false
            if now { DispatchQueue.main.async { on = true } }
        }
        .accessibilityElement()
        .accessibilityLabel(String(localized: L10n.Design.prefectureMapA11y(number: lit.count)))
    }
}

/// ⑦ シェアする画像の 1 枚。実寸の画像 (`canvas` の大きさ) を幅に合わせて縮めて見せ、
/// 右下 (画像の地の暗い所) に選択の印。印を押すと選ぶ / 外す、画像を押すとその 1 枚を大きく開く (1 枚だけ保存・シェア)。
struct ImasYearShareTile<Card: View>: View {
    let title: String
    let isSelected: Bool
    /// 選べる数に達していて、まだ選んでいない (印を薄くする)。
    var isSelectable: Bool = true
    /// 印を画像の角に半分はみ出して置く (大きく見せる 1 枚で、右下の文字を隠さない)。
    var marksCorner = false
    let canvas: CGSize
    let onToggle: () -> Void
    let onOpen: () -> Void
    @ViewBuilder let card: () -> Card

    var body: some View {
        Button(action: onOpen) {
            GeometryReader { geo in
                card()
                    .frame(width: canvas.width, height: canvas.height)
                    .scaleEffect(geo.size.width / canvas.width, anchor: .topLeading)
            }
            .aspectRatio(canvas.width / canvas.height, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: DS.rSM, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: DS.rSM, style: .continuous)
                    .strokeBorder(isSelected ? DS.boardInk : DS.boardLine, lineWidth: isSelected ? 2 : 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(String(localized: L10n.Design.openImageA11y(title: title)))
        .overlay(alignment: .bottomTrailing) {
            Button(action: onToggle) {
                ImasSelectionMark(isSelected: isSelected, color: DS.boardInk, size: 24)
                    .background(DS.board, in: Circle())
                    .padding(DS.Space.gapTight)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .offset(x: marksCorner ? 12 + DS.Space.gapTight : 0, y: marksCorner ? 12 + DS.Space.gapTight : 0)
            .opacity(isSelectable || isSelected ? 1 : 0.35)
            .accessibilityLabel(title)
            .accessibilityValue(isSelected ? String(localized: L10n.Design.selectedA11y) : String(localized: L10n.Design.unselectedA11y))
            .accessibilityAddTraits(isSelected ? .isSelected : [])
        }
    }
}

// MARK: - 「〈年〉 年のぜんぶ」

/// 「ぜんぶ」の紙。上にその年のブランドの色の帯、題と下線、その下に節を縦に流す (暗い板の上の明るい紙)。
struct ImasYearLedgerSheet<Content: View>: View {
    let imprint: String
    var name: String? = nil
    let title: String
    /// 帯の色 (その年に参加したブランド)。
    let bandColors: [Color]
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                if bandColors.isEmpty {
                    DS.ticketInk
                } else {
                    ForEach(Array(bandColors.enumerated()), id: \.offset) { _, c in c }
                }
            }
            .frame(height: DS.Space.gap)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text(imprint).font(.imasMono(11)).tracking(2).foregroundStyle(DS.ticketSub)
                    Spacer(minLength: DS.Space.gap)
                    if let name {
                        Text(name).font(.imasCaption2.weight(.semibold)).foregroundStyle(DS.ticketSub).lineLimit(1)
                    }
                }
                Text(title)
                    .font(.imasHeading(28, weight: .heavy))
                    .foregroundStyle(DS.ticketInk)
                    .padding(.top, DS.Space.gap)
                    .padding(.bottom, DS.Space.gapLoose)
                Rectangle().fill(DS.ticketInk).frame(height: 2)
                content()
            }
            .padding(.horizontal, DS.Space.card)
            .padding(.top, DS.Space.card)
            .padding(.bottom, DS.Space.section)
        }
        .background(DS.ticket)
        .clipShape(RoundedRectangle(cornerRadius: DS.rSM, style: .continuous))
    }
}

/// 「ぜんぶ」の節の頭 (「参加した公演 ……… 19 公演」)。節の間は墨の細線で区切る。
struct ImasYearLedgerHeading: View {
    let title: String
    let value: String
    let unit: String
    var isFirst: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            if !isFirst {
                Rectangle().fill(DS.ticketInk).frame(height: 1.5).padding(.top, DS.Space.section)
            }
            HStack(alignment: .lastTextBaseline) {
                Text(title).font(.imasHeading(19, weight: .heavy)).foregroundStyle(DS.ticketInk)
                Spacer(minLength: DS.Space.gap)
                Text(value).font(.imasDisplay(30, weight: .bold)).monospacedDigit().foregroundStyle(DS.ticketInk)
                Text(unit).font(.imasCaption).foregroundStyle(DS.ticketSub)
            }
            .padding(.top, DS.Space.gapLoose)
            .padding(.bottom, DS.Space.gap)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// 「ぜんぶ」の 1 行。頭 (順位か日付)・色の棒・アイコン・名前と下の添え (会場)・右の数。名前は省かない。
struct ImasYearLedgerRow<Icon: View>: View {
    enum Lead {
        case rank(Int)
        case date(String)
    }

    var lead: Lead? = nil
    /// 行の色の棒 (ブランド・UO の色)。無ければ出さない。
    var bar: Color? = nil
    let title: String
    /// 名前の右に薄く (会場・都道府県)。
    var note: String? = nil
    /// 右の数・金額。
    var trailing: String? = nil
    @ViewBuilder var icon: () -> Icon

    var body: some View {
        HStack(spacing: DS.Space.gap) {
            switch lead {
            case .rank(let r):
                Text("\(r)").font(.imasDisplay(13, weight: .bold)).monospacedDigit().foregroundStyle(DS.ticketSub)
                    .frame(minWidth: ImasRankNumber.width, alignment: .trailing)
            case .date(let d):
                Text(d).font(.imasMono(11)).foregroundStyle(DS.ticketSub)
            case nil:
                EmptyView()
            }
            if let bar {
                Rectangle().fill(bar).frame(width: 3, height: 14)
            }
            icon()
            // 「ぜんぶ」なので名前は省かない (折り返す)。添えは名前の下に。
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.imasSubhead).foregroundStyle(DS.ticketInk)
                    .fixedSize(horizontal: false, vertical: true)
                if let note {
                    Text(note).font(.imasCaption2).foregroundStyle(DS.ticketSub)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: DS.Space.gap)
            if let trailing {
                Text(trailing).font(.imasDisplay(15, weight: .bold)).monospacedDigit().foregroundStyle(DS.ticketInk)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, DS.Space.rowVCompact)
        .overlay(alignment: .bottom) { Rectangle().fill(DS.ticketDash).frame(height: 0.5) }
        .accessibilityElement(children: .combine)
    }
}

extension ImasYearLedgerRow where Icon == EmptyView {
    init(lead: Lead? = nil, bar: Color? = nil, title: String, note: String? = nil, trailing: String? = nil) {
        self.init(lead: lead, bar: bar, title: title, note: note, trailing: trailing) { EmptyView() }
    }
}

/// 物語のページの地 (暗い板)。上に進み具合、下に中身。
struct ImasYearReportBoard<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .padding(.horizontal, DS.Space.screen)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(DS.board)
        // 閉じるなどの記号は tint で塗られる。アプリの墨のままだと、明るい外観の端末で板に沈んで見えない。
        .tint(DS.boardInk)
        .environment(\.colorScheme, .dark)
    }
}

extension Text {
    /// 物語のページの刻印 (「2026 · 参加公演」)。
    func imasYearImprint() -> some View {
        font(.imasMono(11)).tracking(1.5).foregroundStyle(DS.boardDim)
    }

    /// 物語のページの題。
    func imasYearTitle() -> some View {
        font(ImasYearReportStyle.title).foregroundStyle(DS.boardInk).fixedSize(horizontal: false, vertical: true)
    }

    /// 暗い板の上の添え書き。
    func imasYearNote() -> some View {
        font(.imasFootnote).foregroundStyle(DS.boardDim)
    }
}
