import Foundation

// 端末の DB から直に読んだ行の名前を、表示言語の表記にする。
// コア (スナップショット) から来る行は置き換え済みなので、通す必要は無い (通しても変わらない)。
//
// ⚠️ 置き換えた行を DB やサーバーへ書き戻さない。直す画面は `masterRow` で DB の表記を読む。

extension Array where Element == Song {
    func withDisplayNames() -> [Song] {
        guard !isEmpty else { return self }
        let titles = displayNames(kind: .song, names: map(\.title))
        let units = displayNames(kind: .unit, names: map { $0.unitName ?? "" })
        let singers = displaySingerLabels(labels: map { $0.singerLabel ?? "" })
        let notes = displayNames(kind: .profile, names: map { $0.note ?? "" })
        return enumerated().map { index, row in
            var song = row
            song.title = titles[index]
            if song.unitName != nil { song.unitName = units[index] }
            if song.singerLabel != nil { song.singerLabel = singers[index] }
            if song.note != nil { song.note = notes[index] }
            return song
        }
    }
}

extension Array where Element == Idol {
    func withDisplayNames() -> [Idol] {
        guard !isEmpty else { return self }
        return zip(self, idolNameParts(names: map(\.name))).map { row, parts in
            guard let parts else { return row }
            var idol = row
            idol.name = parts.name
            idol.familyName = parts.familyName
            idol.givenName = parts.givenName
            idol.nickname = nil
            return idol
        }
    }
}

extension Array where Element == Brand {
    func withDisplayNames() -> [Brand] {
        guard !isEmpty else { return self }
        let names = displayNames(kind: .brand, names: map(\.name))
        let shortNames = displayNames(kind: .brand, names: map(\.shortName))
        return enumerated().map { index, row in
            var brand = row
            brand.name = names[index]
            brand.shortName = shortNames[index]
            return brand
        }
    }
}

extension Array where Element == Staff {
    func withDisplayNames() -> [Staff] {
        zip(self, displayNames(kind: .profile, names: map(\.name))).map { row, name in
            var staff = row
            staff.name = name
            return staff
        }
    }
}

extension Array where Element == Anniversary {
    func withDisplayNames() -> [Anniversary] {
        zip(self, displayNames(kind: .profile, names: map(\.label))).map { row, label in
            var anniversary = row
            anniversary.label = label
            return anniversary
        }
    }
}

extension Array where Element == ShowTicket {
    func withDisplayNames() -> [ShowTicket] {
        zip(self, displayNames(kind: .ticket, names: map(\.name))).map { row, name in
            var ticket = row
            ticket.name = name
            return ticket
        }
    }
}

extension Event {
    func withDisplayName() -> Event {
        var event = self
        event.name = displayName(.event, name)
        return event
    }
}

extension Show {
    func withDisplayName() -> Show {
        var show = self
        show.name = displayName(.show, name)
        show.venue = venue.map { displayName(.venue, $0) }
        return show
    }
}

/// 1 件だけ置き換える。
func displayName(_ kind: NameKind, _ name: String) -> String {
    displayNames(kind: kind, names: [name]).first ?? name
}

// MARK: - DB の表記

// 名前を直す画面は、表示している行 (韓国語のことがある) ではなく DB の行から始める。
// 送るのも保存するのも DB の表記になる。DB に無い行 (同期の前など) は渡された行のまま。

extension Idol {
    var masterRow: Idol { (try? AppDatabase.shared.fetchIdols(ids: [id]))?.first ?? self }
}

extension Song {
    var masterRow: Song { (try? AppDatabase.shared.fetchSongs(ids: [id]))?.first ?? self }
}

extension Event {
    var masterRow: Event { (try? AppDatabase.shared.fetchEvent(id: id)) ?? self }
}

extension TicketSale {
    var masterName: String { (try? AppDatabase.shared.fetchTicketSale(id: id))?.name ?? name }
}

extension Show {
    var masterRow: Show { (try? AppDatabase.shared.fetchShow(id: id)) ?? self }
}
