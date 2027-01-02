import SwiftUI

// =============================================================================
// スケジュールの月表示の部品。docs/design/screen-polish §3。寸法は見本 (mock.html) の値をそのまま持つ。
//
// ImasMonthHead        「12月 2026」と ‹ ›。右に 月/週 の切り替えを置く。
// ImasMonthWeekdays    曜日の行。
// ImasMonthCell        月のます。日番号と、公演の線・「締切」・点。
// ImasAgendaRow        予定の 1 行を置く台。左に日付 (その日の最初の行だけ)、右に面。
// ImasAgendaLiveCell   公演。ブランドの色の線・題・会場と時刻・小さいバナー。
// ImasAgendaInfoCell   受付・リリース・記念日・マイ予定。題・副題・右の期限。
// ImasAgendaPeopleCell 誕生日。重ねた顔と名前。
// ImasDayBar           週の表の終日の帯。
// =============================================================================

enum ImasSchedule {
    /// 月のますの高さ (日番号 30 + 印)。
    static let cellHeight: CGFloat = 49
    /// 月のますの左右。
    static let gridInset: CGFloat = 12
    /// 予定の左の日付の幅。
    static let dateWidth: CGFloat = 40
    /// 公演の行の小さいバナーの幅。
    static let bannerWidth: CGFloat = 68
}

// MARK: - 月の頭

struct ImasMonthHead<Trailing: View>: View {
    let month: String
    let year: String
    /// 読み上げ (「2026年 12月」)。
    let spoken: String
    let previousLabel: String
    let nextLabel: String
    let onPrevious: () -> Void
    let onNext: () -> Void
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(month).imasQuiet(26, .bold, lineHeight: 32)
                Text(year).imasQuiet(15, .medium, color: DS.ink3)
            }
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            arrow("chevron.left", previousLabel, onPrevious)
            arrow("chevron.right", nextLabel, onNext)
            trailing.padding(.leading, 6)
        }
        .padding(.leading, ImasQuiet.headInset)
        .padding(.trailing, ImasQuiet.groupInset)
        .frame(minHeight: 44)
    }

    private func arrow(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.imasScaled(16, weight: .semibold))
                .foregroundStyle(DS.ink2)
                .frame(width: 38, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(label)
    }
}

struct ImasMonthWeekdays: View {
    let symbols: [String]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(symbols.enumerated()), id: \.offset) { index, symbol in
                Text(symbol)
                    .imasQuiet(11, color: index == 0 ? DS.sunday : index == 6 ? DS.saturday : DS.ink3)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .frame(maxWidth: .infinity)
                    .frame(height: 15)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - 月のます

struct ImasMonthCell: View {
    /// 公演の線 1 本。
    struct Line: Equatable {
        var seed: String?
        var rainbow: Bool = false
        /// 前の日・次の日へつなげる。
        var joinsPrevious: Bool = false
        var joinsNext: Bool = false
    }

    let day: Int
    /// 上から 2 本まで。空けておく段は nil。
    var lines: [Line?] = []
    /// 締切のある日の文字 (「締切」)。無ければ nil。
    var deadline: String? = nil
    var hasDot: Bool = false
    var isToday: Bool = false
    var isSelected: Bool = false
    /// 表示中の月の日か。
    var isInMonth: Bool = true
    /// 0 = 日曜。
    var weekday: Int = 1

    @Environment(\.colorScheme) private var scheme

    private var numberColor: Color {
        if isToday { return DS.onSys }
        switch weekday {
        case 0: return DS.sunday
        case 6: return DS.saturday
        default: return DS.ink
        }
    }

    var body: some View {
        VStack(spacing: 2) {
            ZStack {
                ImasDateMark(isToday: isToday, isSelected: isSelected, size: 30)
                Text("\(day)")
                    .imasQuiet(16, isToday ? .bold : .medium, color: numberColor)
                    .monospacedDigit()
                    // ますの大きさは決まっているので、大きい文字の設定でも丸の中に収める。
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .frame(width: 26, height: 22)
            }
            .frame(height: 30)
            if !lines.isEmpty {
                VStack(spacing: 1) {
                    ForEach(Array(lines.enumerated()), id: \.offset) { _, line in mark(line) }
                }
            }
            if let deadline {
                Text(deadline).imasQuiet(10, .bold, color: DS.stamp)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .frame(height: 12)
            } else if hasDot, lines.isEmpty {
                Circle().fill(DS.ink3).frame(width: 4, height: 4)
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 3)
        .frame(maxWidth: .infinity)
        .frame(height: ImasSchedule.cellHeight)
        .opacity(isInMonth ? 1 : 0.5)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private func mark(_ line: Line?) -> some View {
        let height: CGFloat = lines.count > 1 ? 3 : 4
        if let line {
            UnevenRoundedRectangle(
                topLeadingRadius: line.joinsPrevious ? 0 : height / 2,
                bottomLeadingRadius: line.joinsPrevious ? 0 : height / 2,
                bottomTrailingRadius: line.joinsNext ? 0 : height / 2,
                topTrailingRadius: line.joinsNext ? 0 : height / 2
            )
            .fill(line.rainbow
                  ? AnyShapeStyle(ImasStripes.horizontal(QS.penlights))
                  : AnyShapeStyle(ImasTheme.derive(seed: line.seed, scheme: scheme).bar))
            .frame(height: height)
            .padding(.leading, line.joinsPrevious ? 0 : 8)
            .padding(.trailing, line.joinsNext ? 0 : 8)
        } else {
            Color.clear.frame(height: height)
        }
    }
}

// MARK: - 予定

/// 予定の左の日付 (「26 土」)。
struct ImasAgendaDate: View {
    let day: Int
    /// 「今日」か曜日。
    let sub: String
    /// 0 = 日曜。
    let weekday: Int

    var body: some View {
        VStack(spacing: 0) {
            Text("\(day)").imasQuiet(20, .semibold, lineHeight: 24).monospacedDigit()
            Text(sub).imasQuiet(11, lineHeight: 14,
                                color: weekday == 0 ? DS.sunday : weekday == 6 ? DS.saturday : DS.ink2)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
}

/// 予定の 1 行を置く台。日付はその日の最初の行にだけ渡す。続く行は 1 つの面に見せる。
struct ImasAgendaRow<Content: View>: View {
    var date: ImasAgendaDate? = nil
    let isFirst: Bool
    let isLast: Bool
    @ViewBuilder let content: Content

    @ScaledMetric(relativeTo: .body) private var dateWidth = ImasSchedule.dateWidth

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            Group {
                if let date { date.padding(.top, 10) } else { Color.clear.frame(height: 0) }
            }
            .frame(width: dateWidth)
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .imasQuietDivider(!isFirst, leading: 14)
                .background(
                    DS.surface,
                    in: UnevenRoundedRectangle(
                        topLeadingRadius: isFirst ? ImasQuiet.groupRadius : 0,
                        bottomLeadingRadius: isLast ? ImasQuiet.groupRadius : 0,
                        bottomTrailingRadius: isLast ? ImasQuiet.groupRadius : 0,
                        topTrailingRadius: isFirst ? ImasQuiet.groupRadius : 0,
                        style: .continuous
                    )
                )
        }
        .padding(.leading, 10)
        .padding(.trailing, ImasQuiet.groupInset)
        .padding(.top, isFirst ? 10 : 0)
        .padding(.bottom, isLast ? 10 : 0)
    }
}

/// 公演。昼と夜は 1 行にまとめ、`lines` に時刻を並べる。
struct ImasAgendaLiveCell: View {
    let title: String
    var lines: [String] = []
    var seed: String? = nil
    var rainbow: Bool = false
    var banner: URL? = nil

    @Environment(\.dynamicTypeSize) private var typeSize
    /// 長い題で予定が見えなくならないよう 2 行まで。大きい文字の設定では 3 行まで。
    private var titleLines: Int { typeSize.isAccessibilitySize ? 3 : 2 }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            ImasLeadBar(seed: seed, rainbow: rainbow)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).imasQuiet(15, .semibold, lineHeight: 21).lineLimit(titleLines)
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    Text(line).imasQuiet(12, lineHeight: 17, color: DS.ink2).monospacedDigit()
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            if let banner {
                ImasEventBannerThumb(url: banner, width: ImasSchedule.bannerWidth).padding(.top, 2)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// 題・副題・右の期限。大きい文字の設定では、期限を下に回す。
struct ImasAgendaInfoCell: View {
    let title: String
    var detail: String = ""
    var due: String? = nil
    var isUrgent: Bool = false

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 10))
        layout {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).imasQuiet(14, .semibold, lineHeight: 20).lineLimit(typeSize.isAccessibilitySize ? 3 : 2)
                if !detail.isEmpty {
                    Text(detail).imasQuiet(12, lineHeight: 17, color: DS.ink2).lineLimit(typeSize.isAccessibilitySize ? 3 : 2)
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            if let due {
                Text(due)
                    .imasQuiet(12, isUrgent ? .semibold : .regular, lineHeight: 17, color: isUrgent ? DS.stamp : DS.ink2)
                    .monospacedDigit()
                    .lineLimit(1)
                    .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: false)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(minHeight: 56)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// その日の誕生日をまとめた 1 行。顔は 4 人まで。
struct ImasAgendaPeopleCell: View {
    let people: [ImasPerformer]
    let detail: String

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            ImasAvatarStack(people: people, maxVisible: 4, size: 28).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(people.map(\.name).joined(separator: "、")).imasQuiet(14, .semibold, lineHeight: 20)
                Text(detail).imasQuiet(12, lineHeight: 17, color: DS.ink2)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(minHeight: 56)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// 予定の途中の、月の見出し (「2027年 1月」)。
struct ImasAgendaMonth: View {
    let title: String

    var body: some View {
        Text(title).imasQuiet(13, .semibold)
            .padding(.horizontal, ImasQuiet.headInset)
            .padding(.top, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - 週の表

/// 週の表の終日の帯 (色の地に 1 行の文字)。
struct ImasDayBar: View {
    let text: String
    let fill: Color
    let ink: Color
    var height: CGFloat = 11

    var body: some View {
        Text(text)
            .imasText(.micro, color: ink)
            .lineLimit(1)
            .truncationMode(.tail)
            .padding(.horizontal, DS.sp1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: height)
            .background(fill, in: RoundedRectangle(cornerRadius: 2, style: .continuous))
    }
}
