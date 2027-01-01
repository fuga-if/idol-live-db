import SwiftUI

// MARK: - MonthCalendarView

/// 月のます。公演はブランドの色の線、締切は文字、ほかの予定だけの日は点で示す
/// (印の中身はコアの `calendar_day_marks`)。左右に送ると月が替わる。
struct MonthCalendarView: View {
    let visibleMonth: Date
    let selectedDate: Date
    /// `yyyy-MM-dd`。
    let today: String
    let marks: [String: CalendarDayMark]
    /// マイ予定の数 (日 → 件数)。
    let personalDays: [String: Int]
    let onPick: (Date) -> Void
    let onAdvance: (Int) -> Void

    private enum Swipe {
        static let minimumDistance: CGFloat = 50
        static let maxVerticalTolerance: CGFloat = 60
    }

    private static let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)

    var body: some View {
        VStack(spacing: DS.sp2) {
            ImasMonthWeekdays(symbols: DisplayLocale.current.weekdaySymbols)
            LazyVGrid(columns: Self.columns, spacing: 0) {
                ForEach(CalendarDay.grid(month: visibleMonth), id: \.self) { date in cell(date) }
            }
        }
        .padding(.horizontal, ImasSchedule.gridInset)
        // ますの高さは決まっているので、文字はこの大きさまで (下の予定は上限なし)。
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .contentShape(Rectangle())
        .simultaneousGesture(
            DragGesture(minimumDistance: Swipe.minimumDistance)
                .onEnded { value in
                    let dx = value.translation.width, dy = value.translation.height
                    guard abs(dy) < Swipe.maxVerticalTolerance, abs(dx) > Swipe.minimumDistance else { return }
                    onAdvance(dx < 0 ? 1 : -1)
                }
        )
    }

    private func cell(_ date: Date) -> some View {
        let key = CalendarDay.key(date)
        let mark = marks[key]
        let count = Int(mark?.count ?? 0) + (personalDays[key] ?? 0)
        let isSelected = CalendarDay.key(selectedDate) == key
        return Button { onPick(date) } label: {
            ImasMonthCell(
                day: CalendarDay.calendar.component(.day, from: date),
                lines: (mark?.lines ?? []).map { line in
                    line.map {
                        ImasMonthCell.Line(seed: $0.brandColor, rainbow: $0.isJoint,
                                           joinsPrevious: $0.joinsPrevious, joinsNext: $0.joinsNext)
                    }
                },
                deadline: mark?.hasDeadline == true ? String(localized: L10n.Calendar.cellDeadline) : nil,
                hasDot: mark?.hasOther == true || (personalDays[key] != nil && mark?.hasDeadline != true),
                isToday: key == today,
                isSelected: isSelected,
                isInMonth: CalendarDay.monthStart(date) == CalendarDay.monthStart(visibleMonth),
                weekday: CalendarDay.weekday(date)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(date.displayFormatted(.dateTime.month(.wide).day().weekday(.wide)))
        .accessibilityValue(spoken(count: count, hasDeadline: mark?.hasDeadline == true))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func spoken(count: Int, hasDeadline: Bool) -> String {
        var parts = [count == 0 ? String(localized: L10n.Calendar.selectedEmptyTitle) : String(localized: L10n.Calendar.count(count: count))]
        if hasDeadline { parts.append(String(localized: L10n.Calendar.cellDeadlineA11y)) }
        return parts.joined(separator: "、")
    }
}
