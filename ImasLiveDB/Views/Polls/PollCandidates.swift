import SwiftUI

/// お題の候補 1 つを画面に出すための材料 (名前・副題・顔・開く先)。
///
/// 候補の id (entity_id) はサーバでは不透明なキー。ペア (`a|b`)・披露 (`show_id|song_id`) の読み方はコア
/// (`pollPairMembers` / `pollPerformanceParts`) が唯一の正で、ここはマスタから名前と顔を引くだけ。
struct PollCandidate: Identifiable {
    enum Face {
        case song(Song)
        case idol(Idol)
        case unit(Unit, members: [ImasUnitFace.Member])
        case pair(Idol, Idol)
        case event(Event, date: String?)
        case show(Show)
        case performance(Song, Show)
    }

    let id: String
    let title: String
    var subtitle: String?
    /// 候補のブランド (ブランド別の切り口と色)。
    var brandId: String?
    let face: Face
    var destination: DetailDestination?

    /// 色の手がかり (アイドルはメンバーカラー、ほかはブランド色)。
    var seed: String? {
        switch face {
        case let .idol(idol): return idol.color
        case let .pair(a, _): return a.color
        default: return BrandColors.hex(for: brandId)
        }
    }
}

enum PollCandidateResolver {
    /// 候補の id をまとめて引く。引けなかった id は入らない (画面は id のまま出さず「(削除済み)」にする)。
    @MainActor
    static func resolve(ids: [String], target: PollTargetType) async -> [String: PollCandidate] {
        let c = AppContainer.shared
        let unique = Array(Set(ids))
        guard !unique.isEmpty else { return [:] }
        var out: [String: PollCandidate] = [:]
        switch target {
        case .song:
            for song in (try? await c.songReading.songs(ids: unique)) ?? [] {
                out[song.id] = songCandidate(song)
            }
        case .idol:
            for idol in (try? await c.idolReading.idols(ids: unique)) ?? [] {
                out[idol.id] = PollCandidate(id: idol.id, title: idol.name, brandId: idol.brandId,
                                             face: .idol(idol), destination: .idol(idol))
            }
        case .unit:
            let wanted = Set(unique)
            let units = ((try? await c.unitReading.allUnits()) ?? []).filter { wanted.contains($0.id) }
            for unit in units {
                out[unit.id] = PollCandidate(id: unit.id, title: unit.displayName, brandId: unit.brandId,
                                             face: .unit(unit, members: await unitMembers(unit.id)),
                                             destination: .unit(unit))
            }
        case .pair:
            let membersByKey = Dictionary(uniqueKeysWithValues: unique.map { ($0, pollPairMembers(key: $0)) })
            let idolIds = Array(Set(membersByKey.values.flatMap { $0 }))
            let idols = Dictionary(((try? await c.idolReading.idols(ids: idolIds)) ?? []).map { ($0.id, $0) },
                                   uniquingKeysWith: { a, _ in a })
            var unitsByIdol: [String: [Unit]] = [:]
            for id in idolIds { unitsByIdol[id] = (try? await c.idolReading.idolUnits(idolId: id)) ?? [] }
            for (key, members) in membersByKey {
                guard members.count == 2, let a = idols[members[0]], let b = idols[members[1]] else { continue }
                // 2 人が同じユニットにいればユニット名を副題に (いくつもあれば先頭)。
                let bUnits = Set((unitsByIdol[b.id] ?? []).map(\.id))
                let shared = (unitsByIdol[a.id] ?? []).first { bUnits.contains($0.id) }
                out[key] = PollCandidate(id: key, title: "\(a.name) × \(b.name)", subtitle: shared?.displayName,
                                         brandId: a.brandId == b.brandId ? a.brandId : nil,
                                         face: .pair(a, b), destination: .idol(a))
            }
        case .event:
            for row in (try? await c.eventReading.eventsByIds(unique)) ?? [] {
                out[row.event.id] = PollCandidate(id: row.event.id, title: eventDisplayName(row.event.name),
                                                  subtitle: row.dateRange, brandId: row.event.brandId,
                                                  face: .event(row.event, date: row.firstDate),
                                                  destination: .event(row.event))
            }
        case .show:
            for id in unique {
                guard let show = try? await c.showReading.show(id: id) else { continue }
                let event = try? await c.eventReading.event(id: show.eventId)
                out[id] = PollCandidate(id: id, title: show.name,
                                        subtitle: event.map { eventDisplayName($0.name) },
                                        brandId: event?.brandId, face: .show(show), destination: .show(show))
            }
        case .performance:
            var setlists: [String: [SetlistRow]] = [:]
            for key in unique {
                guard let parts = pollPerformanceParts(key: key),
                      let song = try? await c.songReading.song(id: parts.songId),
                      let show = try? await c.showReading.show(id: parts.showId) else { continue }
                if setlists[show.id] == nil { setlists[show.id] = (try? await c.showReading.setlist(showId: show.id)) ?? [] }
                let event = try? await c.eventReading.event(id: show.eventId)
                let position = setlists[show.id]?.first { $0.songId == song.id }?.position
                out[key] = PollCandidate(id: key, title: song.title,
                                         subtitle: performanceSubtitle(show: show, event: event, position: position),
                                         brandId: song.brandId, face: .performance(song, show),
                                         destination: .song(song))
            }
        }
        return out
    }

    /// 主役の名前と顔 (主役の種類を候補の種類に読み替えて引く)。
    @MainActor
    static func resolveSubject(_ subject: PollSubject) async -> PollCandidate? {
        guard let c = await resolve(ids: [subject.id], target: subject.kind.candidateTarget)[subject.id] else { return nil }
        // 公演は「DAY2」だけでは何の公演か分からないので、主役としてはライブ名を前に付ける。
        if case .show = c.face, let event = c.subtitle {
            return PollCandidate(id: c.id, title: "\(event) \(c.title)", subtitle: nil, brandId: c.brandId,
                                 face: c.face, destination: c.destination)
        }
        return c
    }

    static func songCandidate(_ song: Song) -> PollCandidate {
        PollCandidate(id: song.id, title: song.title, subtitle: song.creditLine, brandId: song.brandId,
                      face: .song(song), destination: .song(song))
    }

    /// 披露の副題「2026.03.01 初星音楽祭 DAY2 · M18」。
    static func performanceSubtitle(show: Show, event: Event?, position: Int?) -> String {
        let head = [show.date.replacingOccurrences(of: "-", with: "."),
                    event.map { eventDisplayName($0.name) }, show.name]
            .compactMap { $0 }.joined(separator: " ")
        return position.map { "\(head) · M\($0)" } ?? head
    }

    @MainActor
    static func unitMembers(_ unitId: String) async -> [ImasUnitFace.Member] {
        let idols = (try? await AppContainer.shared.unitReading.unitMembers(unitId: unitId)) ?? []
        return idols.map {
            ImasUnitFace.Member(label: $0.shortName, color: $0.color,
                                imageURL: CustomImageService.shared.imageURL(for: $0.id))
        }
    }
}

extension PollSubjectKind {
    /// 主役の種類を、同じ実体の候補の種類に読み替える (名前と顔を同じ道で引くため)。
    var candidateTarget: PollTargetType {
        switch self {
        case .idol: return .idol
        case .unit: return .unit
        case .song: return .song
        case .event: return .event
        case .show: return .show
        }
    }
}

// MARK: - 顔

/// 候補の顔 (行・表彰台・名札)。アイドルはいつも写真か判子、ペアは 2 人を重ね、ユニットは集合か縞、
/// 曲・披露はジャケ、ライブ・公演は半券の日付の代わりに記号のタイル。
struct PollCandidateFace: View {
    let candidate: PollCandidate
    var size: CGFloat = 40

    @State private var imageService = CustomImageService.shared

    var body: some View {
        switch candidate.face {
        case let .song(song), let .performance(song, _):
            ImasArtwork(title: song.title, seed: nil, brand: BrandColors.hex(for: song.brandId), size: size,
                        imageURL: song.artworkUrl.flatMap(URL.init(string:)))
        case let .idol(idol):
            ImasAvatar(label: idol.shortName, seed: idol.color, size: size,
                       imageURL: imageService.imageURL(for: idol.id), reservesPickRing: false)
        case let .unit(unit, members):
            ImasUnitFace(unit: unit, members: members, size: size)
        case let .pair(a, b):
            ImasPairAvatar(first: person(a), second: person(b), size: size)
        case .event, .show:
            ImasIconTile(systemImage: "ticket", size: size >= 52 ? .s56 : .s44, tone: .themed,
                         seed: nil, brand: BrandColors.hex(for: candidate.brandId))
        }
    }

    private func person(_ idol: Idol) -> ImasPairAvatar.Person {
        ImasPairAvatar.Person(label: idol.shortName, color: idol.color, imageURL: imageService.imageURL(for: idol.id))
    }
}
