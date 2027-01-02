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
    /// ブランド別に数えるブランド。ペアは 2 人の分 (どこに数えるかはコアが決める)。
    var countedBrandIds: [String] {
        if case let .pair(a, b) = face { return [a.brandId, b.brandId] }
        return brandId.map { [$0] } ?? []
    }
    let face: Face
    var destination: DetailDestination?

    /// ブランド別に見せるときの候補。ペアはそのブランドの子を先にする (規則はコア)。
    func led(by brandId: String?) -> PollCandidate {
        guard let brandId, case let .pair(a, b) = face,
              pollPairFlipsForBrand(firstBrandId: a.brandId, secondBrandId: b.brandId, brandId: brandId) else { return self }
        return .pair(id: id, b, a, subtitle: subtitle)
    }

    static func pair(id: String, _ a: Idol, _ b: Idol, subtitle: String?) -> PollCandidate {
        PollCandidate(id: id, title: "\(a.name) × \(b.name)", subtitle: subtitle,
                      brandId: a.brandId == b.brandId ? a.brandId : nil,
                      face: .pair(a, b), destination: .idol(a))
    }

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
                out[key] = .pair(id: key, a, b, subtitle: shared?.displayName)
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

    // MARK: 順位を伏せたお題の絵

    /// 順位を伏せたお題の行に重ねる、選べる候補 3 つ。票の入った候補は見ない (順位の手がかりになるため)。
    /// どの 3 つかはコア (`pollFaceIds`) がお題の id と候補の id だけで決めるので、開き直しても替わらない。
    @MainActor
    static func choiceFaces(for poll: Poll) async -> [PollCandidate] {
        let target = poll.targetType
        guard let faceTarget = target.choiceFaceTarget else { return [] }
        let keys = await choicePool(for: poll)
        let ids = pollFaceIds(pollId: poll.id, target: target.cardTarget, keys: keys)
        let found = await resolve(ids: ids, target: faceTarget)
        return ids.compactMap { found[$0] }
    }

    /// 選べる候補の id。指定候補ならその候補、ほかはマスタ (ブランド限定ならそのブランドだけ)。
    @MainActor
    private static func choicePool(for poll: Poll) async -> [String] {
        if poll.scope == .manual { return poll.scopeEntityIds ?? [] }
        let c = AppContainer.shared
        let brandIds = poll.scope == .brand ? Set(poll.scopeBrandIds ?? []) : nil
        // 一覧の行の数だけ引くことになるので、同じ範囲は 1 回だけ読む。
        let kind = poll.targetType == .performance ? PollTargetType.song : poll.targetType == .pair ? .idol : poll.targetType
        let cacheKey = "\(kind.rawValue):\(brandIds.map { $0.sorted().joined(separator: ",") } ?? "all")"
        if let cached = choicePools[cacheKey] { return cached }
        var ids: [String] = []
        switch kind {
        case .idol:
            ids = ((try? await c.idolReading.idols(brandIds: brandIds ?? [])) ?? []).map(\.id)
        case .unit:
            ids = ((try? await c.unitReading.allUnits()) ?? [])
                .filter { brandIds?.contains($0.brandId) ?? true }
                .map(\.id)
        case .song:
            // カバーとリミックスは外す (Android と同じ口。両方で同じ 3 つになる)。
            let all = ((try? await c.brandReading.brands()) ?? []).map(\.id)
            for brandId in all where brandIds?.contains(brandId) ?? true {
                ids += (try? await c.songReading.songIds(brandId: brandId, includeCovers: false, excludeRemixes: true)) ?? []
            }
        case .pair, .performance, .event, .show:
            return []
        }
        // 読み込む前 (0 件) は覚えない。
        if !ids.isEmpty { choicePools[cacheKey] = ids }
        return ids
    }

    @MainActor private static var choicePools: [String: [String]] = [:]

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

private extension PollTargetType {
    /// 順位を伏せたお題の絵に使う種類。ペアは人、披露は曲で見せる。ライブ・公演は顔が無いので出さない (記号のまま)。
    var choiceFaceTarget: PollTargetType? {
        switch self {
        case .idol, .pair: return .idol
        case .unit: return .unit
        case .song, .performance: return .song
        case .event, .show: return nil
        }
    }
}

// MARK: - 顔

/// 順位を伏せたお題の行の絵: 選べる候補を 3 つ重ねる。
struct PollChoiceFaces: View {
    let candidates: [PollCandidate]

    private var isSquare: Bool {
        if case .song? = candidates.first?.face { return true }
        return false
    }

    var body: some View {
        ImasFaceStack(count: candidates.count, shape: isSquare ? .square : .round) { index, size in
            PollCandidateFace(candidate: candidates[index], size: size)
        }
    }
}

/// 結果の表彰台の顔。ユニットは全員の顔を枠の中に並べ、ほかは `PollCandidateFace`。
struct PollPodiumFace: View {
    let candidate: PollCandidate
    let size: CGFloat

    var body: some View {
        if case let .unit(unit, members) = candidate.face, !members.isEmpty {
            ImasUnitMembers(unitName: unit.displayName, members: members,
                            arrangement: .box(width: DS.Size.Face.podiumGroup, height: size))
        } else {
            PollCandidateFace(candidate: candidate, size: size)
        }
    }
}

extension PollCandidate {
    /// 結果の行の先頭の顔。曲・披露はジャケなので nil (行が自分で出す)。
    /// 全員の顔を名前の下に並べるユニットは、端末にユニットの画像があるときだけ先頭にも出す。
    @MainActor var rowLeading: AnyView? {
        switch face {
        case .song, .performance: return nil
        case let .unit(unit, members) where !members.isEmpty && CustomImageService.shared.imageURL(for: unit.id, kind: .unit) == nil:
            return nil
        default: return AnyView(PollCandidateFace(candidate: self, size: DS.Size.Face.row))
        }
    }

    /// 結果の行の名前の下に並べる、ユニット全員の顔。ユニットでなければ nil。
    @MainActor var rowFaces: AnyView? {
        guard case let .unit(unit, members) = face, !members.isEmpty else { return nil }
        return AnyView(ImasUnitMembers(unitName: unit.displayName, members: members, arrangement: .line))
    }
}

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
