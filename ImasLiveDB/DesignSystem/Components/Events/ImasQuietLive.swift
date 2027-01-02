import SwiftUI

// =============================================================================
// ライブの 3 つのタブ (本日開催・今後の予定・開催済み) の部品。
// docs/design/screen-polish §2。寸法は見本 (mock.html) の値をそのまま持つ。
//
// ImasDayTicket      当日の公演 1 つのチケット。終わったら右の半券が切れた形になる。
// ImasQuietChoice    「DAY1をどこで見ましたか」と 3 つの答え。
// ImasQuietVeil      曲名を隠している文と「曲名を見る」。
// ImasQuietInfoCell  題・副題・右の期限 (受付・配信・地図・予想の行)。
// ImasQuietCastGrid  出演の丸い顔を 7 列に並べる。
// ImasYearStrip      年を横に並べた帯。押すとその年へ。
// ImasSeenTile       見た公演のます (バナーか、題を組んだ紙の札)。
// =============================================================================

// MARK: - 当日のチケット

/// 当日の公演 1 つのチケット。右の印字は「開演まで 19 時間」「明日」「開演中」。
/// 終わった公演 (`isUsed`) は右の半券を切り取った形にし、文字を薄くする。
struct ImasDayTicket: View {
    struct Stub: Equatable {
        var prefix: String = ""
        let value: String
        var unit: String = ""

        /// 数字を大きく出す形か (言葉だけなら小さめ)。
        var isCount: Bool { !unit.isEmpty }
    }

    let title: String
    var line: String = ""
    var stub: Stub? = nil
    var isUsed: Bool = false

    @ScaledMetric(relativeTo: .body) private var stubWidth: CGFloat = 96

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).imasQuiet(19, .bold, lineHeight: 26, color: DS.ticketInk)
                    .fixedSize(horizontal: false, vertical: true)
                if !line.isEmpty {
                    Text(line).imasQuiet(13, lineHeight: 19, color: DS.ticketSub)
                        .monospacedDigit()
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.leading, 16)
            .padding(.trailing, 12)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            if let stub, !isUsed {
                ImasPerforation(axis: .vertical, color: DS.ticketDash, lineWidth: 1.5)
                VStack(spacing: 0) {
                    if !stub.prefix.isEmpty {
                        Text(stub.prefix).imasQuiet(12, .medium, color: DS.ticketSub)
                    }
                    Text(stub.value)
                        .imasQuiet(stub.isCount ? 26 : 16, .semibold, lineHeight: stub.isCount ? 30 : 22, color: DS.ticketInk)
                        .monospacedDigit()
                    if !stub.unit.isEmpty {
                        Text(stub.unit).imasQuiet(12, .medium, color: DS.ticketSub)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: stubWidth)
            }
        }
        .frame(minHeight: 73)
        .background(DS.ticket, in: ImasUsedTicketShape(isTorn: isUsed))
        .padding(.trailing, isUsed ? stubWidth : 0)
        .opacity(isUsed ? 0.62 : 1)
        .shadow(color: .black.opacity(isUsed ? 0 : 0.06), radius: 1.5, y: 1)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// 当日のチケットの形。切り取ったあと (`isTorn`) は、右の辺がミシン目の半円の並びになる。
private struct ImasUsedTicketShape: Shape {
    let isTorn: Bool

    func path(in rect: CGRect) -> Path {
        let radius = ImasQuiet.groupRadius
        guard isTorn else { return Path(roundedRect: rect, cornerRadius: radius, style: .continuous) }
        let base = UnevenRoundedRectangle(topLeadingRadius: radius, bottomLeadingRadius: radius, style: .continuous)
            .path(in: rect)
        // 直径 8 の穴を 10 おきに。端数は上下に均等に割り振る。
        let pitch: CGFloat = 10, hole: CGFloat = 4
        let count = max(1, Int(rect.height / pitch))
        let step = rect.height / CGFloat(count)
        var holes = Path()
        for i in 0..<count {
            let y = rect.minY + step * (CGFloat(i) + 0.5)
            holes.addEllipse(in: CGRect(x: rect.maxX - hole, y: y - hole, width: hole * 2, height: hole * 2))
        }
        return base.subtracting(holes)
    }
}

/// 本日開催の公演名。押すとライブへ。
struct ImasQuietHeadline: View {
    let title: String

    var body: some View {
        Text(title)
            .imasQuiet(26, .bold, lineHeight: 32)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .accessibilityAddTraits(.isHeader)
    }
}

/// 本日開催のバナー (左右 16・角 14)。
struct ImasTodayBanner: View {
    let url: URL

    var body: some View {
        ImasEventBanner(url: url, maxPointSize: 400, cornerRadius: ImasQuiet.groupRadius)
            .padding(.horizontal, ImasQuiet.groupInset)
    }
}

// MARK: - 見た記録

/// 問いと、横に並べた答え。選んでいる答えは墨で塗る。
struct ImasQuietChoice: View {
    struct Option: Identifiable, Equatable {
        let id: String
        let title: String
    }

    let question: String
    let options: [Option]
    let selection: String?
    let onSelect: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(question).imasQuiet(15, .semibold, lineHeight: 21)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                ForEach(options) { option in
                    let on = option.id == selection
                    Button { onSelect(option.id) } label: {
                        Text(option.title)
                            .imasQuiet(13, .semibold, color: on ? DS.onSys : DS.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .background(on ? DS.sys : DS.fill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
        .padding(.horizontal, ImasQuiet.cellInset)
        .padding(.top, 14)
        .padding(.bottom, 16)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// 曲名を隠している文と、開くボタン。
struct ImasQuietVeil: View {
    let message: String
    let actionTitle: String
    let onReveal: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(message).imasQuiet(14, lineHeight: 20, color: DS.ink2)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: onReveal) {
                Text(actionTitle)
                    .imasQuiet(14, .semibold)
                    .padding(.horizontal, 18)
                    .frame(minHeight: 40)
                    .background(DS.fill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
        }
        .padding(.horizontal, ImasQuiet.cellInset)
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 面の中の文だけの行 (「公演が終わって登録されると、ここに出ます。」)。
struct ImasQuietNoteCell: View {
    let text: String

    var body: some View {
        Text(text).imasQuiet(14, lineHeight: 21, color: DS.ink2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(ImasQuiet.cellInset)
    }
}

// MARK: - 題と期限の行

/// 題・副題 (複数行)・右の期限。押して先へ進む行は右向きの印を出す。
struct ImasQuietInfoCell: View {
    let title: String
    /// 副題。1 つが 1 行。
    var lines: [String] = []
    var due: String? = nil
    var isUrgent: Bool = false
    var showsChevron: Bool = false

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).imasQuiet(15, .semibold, lineHeight: 21)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    Text(line).imasQuiet(13, lineHeight: 18, color: DS.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            if let due {
                Text(due)
                    .imasQuiet(12, isUrgent ? .semibold : .regular, lineHeight: 17, color: isUrgent ? DS.stamp : DS.ink2)
                    .monospacedDigit()
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: true, vertical: false)
            }
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.imasScaled(12, weight: .semibold))
                    .foregroundStyle(DS.ink3)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, ImasQuiet.cellInset)
        .padding(.vertical, 12)
        .frame(minHeight: 60)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 出演

/// 出演の丸い顔。7 列 (文字を大きくしているときは入るだけ)。
struct ImasQuietCastGrid: View {
    struct Member: Identifiable {
        let id: String
        let name: String
        let label: String
        var seed: String? = nil
        var brand: String? = nil
        var isPick: Bool = false
        var imageURL: URL? = nil
    }

    let members: [Member]
    let onSelect: (String) -> Void

    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 40

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: size, maximum: size + 16), spacing: 6)], spacing: 10) {
            ForEach(members) { member in
                Button { onSelect(member.id) } label: {
                    ImasAvatar(label: member.label, seed: member.seed, brand: member.brand, size: size,
                               isPick: member.isPick, imageURL: member.imageURL, reservesPickRing: false)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(member.name)
            }
        }
        .padding(14)
    }
}

// MARK: - 年の帯

/// 年を横に並べた帯。今いる年を太くし、押すとその年の見出しへ動く。
struct ImasYearStrip: View {
    let years: [String]
    let current: String?
    let onSelect: (String) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(years, id: \.self) { year in
                        let on = year == current
                        Button { onSelect(year) } label: {
                            Text(year)
                                .imasQuiet(15, on ? .bold : .medium, color: on ? DS.ink : DS.ink3)
                                .monospacedDigit()
                                .padding(.horizontal, 8)
                                .frame(minHeight: 40)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.borderless)
                        .id(year)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 12)
            }
            .onChange(of: current, initial: true) { _, year in
                guard let year else { return }
                withAnimation(.imasStandard) { proxy.scrollTo(year, anchor: .center) }
            }
        }
        .padding(.vertical, 4)
        .background(DS.bg)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(String(localized: L10n.Design.yearStripA11y))
    }
}

// MARK: - 見た公演のます

/// 見た公演のます。バナーがあればバナーと題、なければ題を組んだ紙の札 (同じ大きさ)。
struct ImasSeenTile: View {
    let title: String
    /// `4/25〜26　DAY1`。
    let caption: String
    var brand: String? = nil
    var rainbow: Bool = false
    var banner: URL? = nil

    private static let radius: CGFloat = 9

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let banner {
                ImasEventBannerThumb(url: banner, width: nil, cornerRadius: Self.radius)
            } else {
                paper
            }
            VStack(alignment: .leading, spacing: 0) {
                // 札には題が入っているので、下に 2 回書かない。
                if banner != nil {
                    Text(title).imasQuiet(13, .semibold, lineHeight: 18).lineLimit(1)
                }
                Text(caption).imasQuiet(12, lineHeight: 17, color: DS.ink2)
                    .monospacedDigit()
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title)、\(caption)")
    }

    private var paper: some View {
        DS.ticket
            .aspectRatio(1200.0 / 630.0, contentMode: .fit)
            .overlay(alignment: .leading) {
                HStack(spacing: 10) {
                    ImasLeadBar(brand: brand, rainbow: rainbow)
                    Text(title)
                        .imasQuiet(13, .bold, lineHeight: 18, color: DS.ticketInk)
                        .lineLimit(4)
                        .minimumScaleFactor(0.8)
                        .multilineTextAlignment(.leading)
                        .padding(.trailing, 12)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: Self.radius, style: .continuous))
    }
}

/// ますを 2 列に置く `List` の 1 行 (間は横 12・縦 18)。右が空いていれば場所だけ残す。
struct ImasSeenTileRow<Left: View, Right: View>: View {
    @ViewBuilder var left: Left
    @ViewBuilder var right: Right

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            left.frame(maxWidth: .infinity)
            right.frame(maxWidth: .infinity)
        }
        .padding(.horizontal, ImasQuiet.groupInset)
        .padding(.bottom, 18)
    }
}
