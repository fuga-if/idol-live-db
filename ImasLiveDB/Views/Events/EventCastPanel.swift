import SwiftUI

// MARK: - 出演パネル (披露ユニット + DAY別グリッド)

struct EventCastPanel: View {
    let attendance: EventAttendance
    let unitIndex: UnitIndex?
    var seed: String?
    var brandSeed: String?
    /// 日の切り替えで選んでいる公演。渡すと主演・ゲスト・出演者をその日のぶんだけにする (欠席は残す)。
    var focusShowId: String? = nil
    let navigate: (DetailDestination) -> Void
    @Environment(\.colorScheme) private var scheme

    /// 出演者集合 (ブランド全体 - 欠席者)
    private var presentIds: Set<String> {
        Set(attendance.presentIdols.map(\.id))
    }

    /// 出演者を覆う、歌唱されたユニット (選び方はコア)。
    private var coveredUnits: [Unit] {
        guard let units = unitIndex?.units else { return [] }
        let byId = Dictionary(units.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return attendance.coveringUnitIds.compactMap { byId[$0] }
    }

    /// 日ごとの塊。選んでいる日があれば、その日と、日を持たない塊 (欠席) だけ。
    private var groups: [EventAttendance.Group] {
        guard let focusShowId, attendance.shows.count > 1 else { return attendance.groups }
        return attendance.groups.filter { $0.showId == nil || $0.showId == focusShowId }
    }

    /// 主演・ゲストを日ごとに出すときの公演 (選んでいる日があればその日だけ)。
    private var roleShows: [(offset: Int, element: Show)] {
        let all = Array(attendance.shows.enumerated()).map { (offset: $0.offset, element: $0.element) }
        guard let focusShowId else { return all }
        return all.filter { $0.element.id == focusShowId }
    }

    /// 主演アイドル (出演者集合に含まれるもののみ)。
    private var leadIdols: [Idol] {
        attendance.leadIdols.filter { presentIds.contains($0.id) }
    }

    /// ゲストアイドル (出演者集合に含まれるもののみ)。
    private var guestIdols: [Idol] {
        attendance.guestIdols.filter { presentIds.contains($0.id) }
    }

    /// 指定 show の役割アイドルを brandIdols 順で返す (allowed に含まれるものだけ)。
    private func roleIdols(_ byShow: [String: Set<String>], show: Show, allowed: [Idol]) -> [Idol] {
        let allow = Set(allowed.map(\.id))
        let ids = (byShow[show.id] ?? []).filter { allow.contains($0) }
        return attendance.brandIdols.filter { ids.contains($0.id) }
    }

    /// "2026-09-19" → "9/19(土)"。パース不能なら nil。
    private func shortDate(_ ymd: String) -> String? {
        let parts = ymd.split(separator: "-")
        guard parts.count == 3, let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]) else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        if let date = cal.date(from: DateComponents(year: y, month: m, day: d)) {
            let wd = DisplayLocale.current.weekdaySymbols[cal.component(.weekday, from: date) - 1]
            return "\(m)/\(d)(\(wd))"
        }
        return "\(m)/\(d)"
    }

    private let avatarColumns = [GridItem(.adaptive(minimum: 56, maximum: 76), spacing: DS.Space.card)]

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.screen) {
            // 0) 主演 (出演パネルの最上部で最優先に目立たせる)
            if !leadIdols.isEmpty {
                roleSection(
                    byShow: attendance.leadByShow,
                    allIdols: leadIdols,
                    titleBase: String(localized: L10n.Events.castLead),
                    chipText: String(localized: L10n.Events.castLead),
                    chipKind: .lead,
                    ringAccent: true
                )
            }

            // 0') ゲスト (主演の直下、 控えめに区別)
            if !guestIdols.isEmpty {
                roleSection(
                    byShow: attendance.guestByShow,
                    allIdols: guestIdols,
                    titleBase: String(localized: L10n.Events.castGuest),
                    chipText: String(localized: L10n.Events.castGuest),
                    chipKind: .guest,
                    ringAccent: false
                )
            }

            if attendance.isFullAttendance {
                ImasCard {
                    HStack(spacing: DS.Space.gapTight) {
                        Image(systemName: "sparkles").foregroundStyle(DS.warning)
                        Text(String(localized: L10n.Events.castFull)).imasText(.cardTitle)
                        Spacer(minLength: DS.Space.gap)
                        Text(String(localized: L10n.Events.castRatio(present: attendance.brandIdols.count, all: attendance.brandIdols.count))).imasText(.note)
                    }
                }
            }

            // 1) 披露ユニット (披露曲を unit 完全一致で歌った unit のみ)
            if !coveredUnits.isEmpty {
                VStack(alignment: .leading, spacing: DS.Space.gap) {
                    ImasSectionHeader(String(localized: L10n.Events.castUnits), count: String(localized: L10n.Events.castRatioTotal(present: attendance.presentIdols.count, all: attendance.brandIdols.count)), style: .small)
                    VStack(spacing: DS.Space.gap) {
                        ForEach(coveredUnits) { unit in
                            unitBlock(unit: unit)
                        }
                    }
                }
            }

            // 2) 日付ごとの出演者 (複数日は DAY ごと、単日は「出演」) と欠席
            ForEach(groups) { group in
                groupView(group: group)
            }
        }
    }

    /// アバターを囲む accent リング (主演のみ表示)。
    @ViewBuilder
    private func roleAvatarRing(show: Bool) -> some View {
        if show {
            Circle().strokeBorder(
                ImasTheme.derive(seed: seed, brand: brandSeed, scheme: scheme).accent,
                lineWidth: 2
            )
        }
    }

    /// 役割セクション (主演 / ゲスト)。複数日公演では「どの DAY の主演か」が一目で分かるよう、
    /// DAY ごとに見出し付きのブロックへ分けて表示する。単一日では従来通りのフラット表示。
    /// 主演は accent リングで強く、 ゲストはリング無し + outline の札で控えめに区別する。
    @ViewBuilder
    private func roleSection(
        byShow: [String: Set<String>],
        allIdols: [Idol],
        titleBase: String,
        chipText: String,
        chipKind: ImasBadge.Kind,
        ringAccent: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.gap) {
            ImasSectionHeader(titleBase, count: allIdols.count > 1 ? String(localized: L10n.Events.castCount(count: allIdols.count)) : nil, style: .small)
            if attendance.shows.count > 1 {
                VStack(alignment: .leading, spacing: DS.Space.card) {
                    ForEach(roleShows, id: \.element.id) { idx, show in
                        let dayIdols = roleIdols(byShow, show: show, allowed: allIdols)
                        if !dayIdols.isEmpty {
                            VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                                dayHeader(index: idx, show: show)
                                ImasCard {
                                    roleGrid(idols: dayIdols, chipText: chipText,
                                             chipKind: chipKind, ringAccent: ringAccent)
                                }
                            }
                        }
                    }
                }
            } else {
                ImasCard {
                    roleGrid(idols: allIdols, chipText: chipText,
                             chipKind: chipKind, ringAccent: ringAccent)
                }
            }
        }
    }

    /// DAY 見出し: 「DAY1」札 + 日付(M/D(曜)) + 公演名。
    @ViewBuilder
    private func dayHeader(index: Int, show: Show) -> some View {
        HStack(spacing: DS.Space.gapTight) {
            ImasBadge(text: "DAY\(index + 1)", kind: .lead)
            if let d = shortDate(show.date) {
                Text(d).imasText(.meta)
            }
            if !show.name.isEmpty, show.name != "DAY\(index + 1)" {
                Text(show.name).imasText(.meta).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
    }

    /// 役割アイドルのアバターグリッド (1 ブロック分)。
    @ViewBuilder
    private func roleGrid(idols: [Idol], chipText: String,
                          chipKind: ImasBadge.Kind, ringAccent: Bool) -> some View {
        LazyVGrid(columns: avatarColumns, spacing: DS.Space.card) {
            ForEach(idols) { idol in
                Button {
                    navigate(.idol(idol))
                } label: {
                    VStack(spacing: DS.Space.gapTight) {
                        // isPick は使わず roleAvatarRing で独自の accent リングを重ねるため、
                        // 担当リング分の外形余白は予約しない (可視アバターぴったりの size に戻す)。
                        IdolAvatarView(idol: idol, size: 56, reservesPickRing: false)
                            .overlay { roleAvatarRing(show: ringAccent) }
                        ImasBadge(text: chipText, kind: chipKind, seed: seed, brand: brandSeed)
                        Text(idol.shortName).imasText(.meta, color: DS.ink).lineLimit(1)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private func unitBlock(unit: Unit) -> some View {
        let memberIds = unitIndex?.memberIds[unit.id] ?? []
        let allMembers = attendance.brandIdols.filter { memberIds.contains($0.id) }
        let presentCount = allMembers.filter { presentIds.contains($0.id) }.count

        ImasCard {
            VStack(alignment: .leading, spacing: DS.Space.gap) {
                HStack(spacing: DS.Space.gapTight) {
                    ImasBadge(text: unit.name, kind: .unit, seed: seed, brand: brandSeed)
                    Text("\(presentCount)/\(allMembers.count)").imasText(.meta)
                    Spacer()
                }
                avatarGrid(idols: allMembers, isAbsent: { !presentIds.contains($0.id) })
            }
        }
    }

    /// 塊 1 つ。日付ごとの塊は主演・ゲストと同じ DAY の見出し (札 + 日付 + 公演名) に人数を添える。
    @ViewBuilder
    private func groupView(group: EventAttendance.Group) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.gap) {
            if let showId = group.showId,
               let index = attendance.shows.firstIndex(where: { $0.id == showId }) {
                HStack(alignment: .firstTextBaseline, spacing: DS.Space.gapTight) {
                    dayHeader(index: index, show: attendance.shows[index])
                    Text(String(localized: L10n.Events.castCount(count: group.idols.count))).imasText(.meta)
                }
            } else {
                ImasSectionHeader(group.label, count: String(localized: L10n.Events.castCount(count: group.idols.count)), style: .small)
            }
            ImasCard {
                let present = presentIds
                avatarGrid(idols: group.idols, isAbsent: { !present.contains($0.id) })
            }
        }
    }

    @ViewBuilder
    private func avatarGrid(idols: [Idol], isAbsent: @escaping (Idol) -> Bool) -> some View {
        LazyVGrid(columns: avatarColumns, spacing: DS.Space.card) {
            ForEach(idols) { idol in
                let absent = isAbsent(idol)
                Button {
                    navigate(.idol(idol))
                } label: {
                    VStack(spacing: DS.Space.gapTight) {
                        IdolAvatarView(idol: idol, size: 48)
                            .grayscale(absent ? 0.5 : 0)
                            .opacity(absent ? 0.45 : 1)
                        Text(idol.shortName).imasText(.meta, color: absent ? DS.ink3 : DS.ink).lineLimit(1)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }
}
