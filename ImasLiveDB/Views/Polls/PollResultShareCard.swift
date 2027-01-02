import SwiftUI
import UIKit

/// 投票結果の画像に載せる候補 1 つ (名前・差し色・焼き込む画像)。
struct PollResultShareItem {
    var name: String
    /// 差し色の拠り所 (曲・ユニットはブランド色、アイドルはメンバーカラー)。
    let seed: String?
    /// 表彰台に焼く画像。曲はジャケ、アイドル・ユニットは端末に保存した画像。
    var image: UIImage?
    /// 画像の無いアイドルの判子の文字 (略称)。曲・ユニットは nil。
    var monogram: String?
    /// ペアの 2 人 (並べて描く)。ペアでなければ空。
    var partners: [PollResultShareItem] = []
    /// ユニットのメンバー (全員の顔を並べる)。ユニットでないとき・引けないときは空。
    var members: [PollResultShareItem] = []
    /// ライブ・公演の半券の日付 (「11」「07」→ 月・日)。ライブ・公演でなければ nil。
    var stubDate: (month: String, day: String)? = nil
    /// ペアの 1 人のブランド (ブランド別でどちらを先に出すかに使う)。
    var brandId: String? = nil

    /// ペアの 2 人から作る。
    static func pair(_ a: PollResultShareItem, _ b: PollResultShareItem) -> PollResultShareItem {
        var item = PollResultShareItem(name: "\(a.name) × \(b.name)", seed: a.seed)
        item.partners = [a, b]
        return item
    }

    /// ブランド別の画像に載せるときの形。ペアはそのブランドの子を先にする (規則はコア)。
    func led(by brandId: String?) -> PollResultShareItem {
        guard let brandId, partners.count == 2,
              pollPairFlipsForBrand(firstBrandId: partners[0].brandId ?? "", secondBrandId: partners[1].brandId ?? "",
                                    brandId: brandId) else { return self }
        return .pair(partners[1], partners[0])
    }
}

/// お題のシェア。全体とブランド別の結果画像を並べ、✓ を付けた画像と本文をまとめて OS の共有シートに渡す。
/// 並べる画像・✓ の初期・ボタンの文言はコアの `pollShareSet` / `pollShareButtonLabel` / `pollShareNote`。
struct PollShareSheet: View {
    let poll: Poll
    let entries: [PollEntry]
    /// 候補のブランド (結果画面で引いた候補から)。分からない候補は渡さない。
    let entryBrands: [PollEntryBrand]
    let brands: [Brand]
    /// コメントだけの画像に載せるコメントを引く。nil か 0 件ならその画像を出さない。
    var loadComments: (() async -> PollShareComments?)? = nil
    /// 「Xに投稿済み」の付け外し (運営だけ)。変えられなければ false。nil ならチェックを出さない。
    var setXPosted: ((Bool) async -> Bool)? = nil

    @State private var set: PollShareSet?
    @State private var subject: PollShareSubject?
    @State private var items: [String: PollResultShareItem] = [:]
    /// 並べて見せる画像 (シェアする画像と同じ絵の、半分の大きさ)。
    @State private var previews: [String: UIImage] = [:]
    @State private var selected: Set<String> = []
    @State private var showRenderError = false
    @State private var isMarkingXPosted = false
    @State private var showXPostedError = false

    /// 焼いた画像の書体。読めないと画像を作れない。
    @State private var type: DailyPollTypesetter?

    var body: some View {
        ShareCardSheet(title: String(localized: L10n.Polls.share), screenName: "poll_share") {
            VStack(alignment: .leading, spacing: DS.sp4) {
                if let set {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DS.sp4, alignment: .top), count: 2),
                              spacing: DS.sp4) {
                        ForEach(set.images, id: \.key) { image in
                            PollShareTile(label: image.label, preview: previews[image.key],
                                          isSelected: selected.contains(image.key)) {
                                toggle(image.key)
                            }
                        }
                    }
                    if let note = pollShareNote(selectedCount: UInt32(selected.count)) {
                        Text(note)
                            .font(.imasScaled(13))
                            .foregroundStyle(DS.ink2)
                    }
                } else {
                    ProgressView().frame(maxWidth: .infinity, minHeight: 240)
                }
                ImasButton(
                    title: set == nil ? String(localized: L10n.Polls.resultSharePreparing) : pollShareButtonLabel(selectedCount: UInt32(selected.count)),
                    systemImage: set == nil ? nil : "square.and.arrow.up",
                    role: .primary, size: .large
                ) { share() }
                .disabled(set == nil)
                if setXPosted != nil {
                    PollShareXPostedToggle(postedAt: poll.xPostedAt) { toggleXPosted() }
                        .disabled(isMarkingXPosted)
                }
            }
        }
        .task { await load() }
        .alert(String(localized: L10n.Polls.resultShareXMarkFailed), isPresented: $showXPostedError) {
            Button("OK") {}
        } message: {
            Text(String(localized: L10n.Polls.errorNetwork))
        }
        .alert(String(localized: L10n.Polls.resultShareFailedTitle), isPresented: $showRenderError) {
            Button("OK") {}
        } message: {
            Text(String(localized: L10n.Polls.resultShareFailedMessage))
        }
    }

    private func toggle(_ key: String) {
        if selected.contains(key) { selected.remove(key) } else { selected.insert(key) }
    }

    private func toggleXPosted() {
        guard let setXPosted, !isMarkingXPosted else { return }
        let posted = poll.xPostedAt == nil
        isMarkingXPosted = true
        Task {
            if await !setXPosted(posted) { showXPostedError = true }
            isMarkingXPosted = false
        }
    }

    private func share() {
        guard let set else { return }
        let picked = set.images.filter { selected.contains($0.key) }
        let images = picked.compactMap { poster($0, in: set)?.render() }
        guard images.count == picked.count else {
            showRenderError = true
            return
        }
        AppAnalytics.tap("poll_share.share")
        // 本文はお題名・主役・1〜3 位の名前・立てた人の説明文・タグ (URL は付けない。画像に結果が刷ってある)。
        let text = sharePollResultText(title: poll.title, description: poll.description, scopeNote: poll.scopeNote(brands),
                                       subjectName: subject?.item.name, ranks: topRanks(set), isActive: poll.isActive)
        SystemShare.present(items: images.map { ShareCardImageSource($0) } + [text],
                            onSharedToX: setXPosted == nil ? nil : { markSharedToX() })
    }

    /// X への共有が終わったら「Xに投稿済み」を付ける。もう付いていれば何もしない (最初の日時のまま)。
    private func markSharedToX() {
        if poll.xPostedAt == nil { toggleXPosted() }
    }

    /// 本文に書く 1〜3 位 (全体の画像の行から)。
    private func topRanks(_ set: PollShareSet) -> [PollShareRank] {
        guard let card = set.images.first?.card else { return [] }
        return (card.podium + card.rest).filter { $0.rank <= 3 }
            .map { PollShareRank(rank: $0.rank, name: items[$0.entityId]?.name ?? "") }
    }

    private func poster(_ image: PollShareImage, in set: PollShareSet) -> PollSharePoster? {
        type.map {
            PollSharePoster(image: image, items: items, subject: subject,
                            winner: set.images.first?.card.podium.first?.entityId, type: $0)
        }
    }

    /// 見本を焼く。1 枚ごとに譲って、操作を止めない。
    private func drawPreviews(_ images: [PollShareImage], in set: PollShareSet) async {
        for image in images {
            previews[image.key] = poster(image, in: set)?.render(scale: 0.5)
            await Task.yield()
        }
    }

    private func load() async {
        let now = Date()
        let card = PollResultCardInput(
            title: poll.title,
            target: poll.targetType.cardTarget,
            isActive: poll.isActive,
            endsAtEpochMs: Int64((poll.endsAt.timeIntervalSince1970 * 1000).rounded()),
            nowEpochMs: Int64((now.timeIntervalSince1970 * 1000).rounded()),
            // 締切後は締切日を、締切前は今日を刷るので、その時点の時刻帯のずれを渡す。
            tzOffsetSeconds: Int32(TimeZone.current.secondsFromGMT(for: poll.isActive ? now : poll.endsAt)),
            totalVotes: poll.totalVotes.map { UInt32(clamping: $0) },
            entries: entries.map { PollCardEntryInput(entityId: $0.entityId, voteCount: UInt32(clamping: $0.voteCount)) }
        )
        type = PollSharePoster.bundledType()
        let comments = await loadComments?()
        let input = PollShareSetInput(
            card: card,
            entryBrands: entryBrands,
            brandOrder: brands.sorted { $0.sortOrder < $1.sortOrder }.map(\.id),
            brandNames: brands.map { BrandShortName(brandId: $0.id, shortName: $0.shortName) },
            // ブランド限定のお題は全体の画像の題の下にブランドの注釈を刷る。
            scopeBrandIds: poll.scopedBrandIds,
            comments: comments
        )
        let built = pollShareSet(input: input)
        subject = await PollShareSubject.load(poll)
        // 初めから ✓ の付く画像の分を先に引いて見せ、各ブランドの画像は後から足す。
        let first = built.images.filter(\.selectedByDefault)
        let later = built.images.filter { !$0.selectedByDefault }
        let firstIds = Self.entityIds(first)
        items = await PollShareItems.resolve(ids: firstIds, imageIds: Set(firstIds), target: poll.targetType)
        selected = Set(first.map(\.key))
        await drawPreviews(first, in: built)
        set = built
        let laterIds = Self.entityIds(later).filter { items[$0] == nil }
        if !laterIds.isEmpty {
            let more = await PollShareItems.resolve(ids: laterIds, imageIds: Set(laterIds), target: poll.targetType)
            items.merge(more) { current, _ in current }
        }
        await drawPreviews(later, in: built)
        #if DEBUG
        PollPreviewHarness.dumpShareImages(built.images.compactMap { poster($0, in: built)?.render() })
        #endif
    }

    /// その画像に名前と絵の要る候補 (重なりは除く)。
    private static func entityIds(_ images: [PollShareImage]) -> [String] {
        var seen: Set<String> = []
        return images.flatMap { image -> [String] in
            let rows = image.card.podium + image.card.rest + (image.digest ?? []).flatMap(\.rows)
            return rows.map(\.entityId)
                + (image.brandTops ?? []).flatMap { $0 }.flatMap(\.entityIds)
                + (image.comments ?? []).compactMap(\.entityId)
        }.filter { seen.insert($0).inserted }
    }
}

/// シェアのシートの「Xに投稿済みにする」(運営だけ)。付けると日時が添い、もう一度押すと外れる。
private struct PollShareXPostedToggle: View {
    let postedAt: Date?
    let onToggle: () -> Void

    private var isOn: Bool { postedAt != nil }
    private var label: String {
        String(localized: isOn ? L10n.Polls.resultShareXMarked : L10n.Polls.resultShareXMark)
    }
    private var time: String? { postedAt.map { pollXPostedTime(postedAtMs: Poll.epochMs($0)) } }

    var body: some View {
        Button(action: onToggle) {
            HStack(alignment: .top, spacing: DS.sp2) {
                ImasSelectionMark(isSelected: isOn, color: DS.ink, size: 20)
                VStack(alignment: .leading, spacing: DS.sp1) {
                    Text(label)
                        .font(.imasScaled(13, weight: .semibold))
                        .foregroundStyle(isOn ? DS.ink : DS.ink2)
                        // 丸 (20) と 1 行目の中心を揃える。日時が付いても動かない。
                        .frame(minHeight: 20)
                    if let time {
                        Text(time)
                            .font(.imasScaled(12))
                            .monospacedDigit()
                            .foregroundStyle(DS.ink2)
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: 44, alignment: .top)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isOn)
        .accessibilityLabel(label)
        .accessibilityValue(time ?? String(localized: L10n.Polls.unselected))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// お題の主役。画像の題の上に置く名札 (絵・「主役 · SONG」・名前)。
struct PollShareSubject {
    /// 種類の印字 (「主役 · SONG」)。
    let imprint: String
    let item: PollResultShareItem

    static func load(_ poll: Poll) async -> PollShareSubject? {
        guard let subject = poll.subject, let c = await PollCandidateResolver.resolveSubject(subject) else { return nil }
        var item = await PollShareItems.item(c, wantsImage: true)
        item.name = c.title
        return PollShareSubject(
            imprint: String(localized: L10n.Polls.detailSubject(kind: subject.kind.candidateTarget.meta.imprint)), item: item)
    }

    /// `PosterShareScaffold` の題の上に渡す。
    var plate: AnyView { AnyView(PollShareSubjectPlate(subject: self)) }
}

/// 題の上の主役の名札。絵の無い曲・ユニットは、絵の代わりに色の棒を置く。
private struct PollShareSubjectPlate: View {
    let subject: PollShareSubject

    private static let side: CGFloat = 54
    /// 名前は 1 行に収まる大きさまで下げ、それでも入らなければ小さい字の 2 行。
    private static let nameSizes: [CGFloat] = [25, 23, 21, 19]

    private var hasVisual: Bool {
        let item = subject.item
        return item.image != nil || item.monogram != nil || item.stubDate != nil || !item.partners.isEmpty || !item.members.isEmpty
    }

    var body: some View {
        HStack(spacing: hasVisual ? 14 : 12) {
            if hasVisual {
                if subject.item.members.isEmpty {
                    PollShareVisual(item: subject.item, side: Self.side)
                } else {
                    PollShareMembers(members: subject.item.members, width: 120)
                }
            } else {
                Rectangle().fill(ShareCardPalette(seed: subject.item.seed).accent).frame(width: 4, height: Self.side - 4)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(subject.imprint)
                    .font(.system(size: 10.5, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)
                ViewThatFits(in: .horizontal) {
                    ForEach(Self.nameSizes, id: \.self) { size in
                        name(size: size).lineLimit(1).fixedSize()
                    }
                    name(size: 16).lineLimit(2).minimumScaleFactor(0.75)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: Self.side)
    }

    private func name(size: CGFloat) -> some View {
        Text(subject.item.name)
            .font(.system(size: size, weight: .black))
            .foregroundStyle(.white)
    }
}

/// シェアのシートの画像 1 枚。押すと ✓ が付け外しされる。
private struct PollShareTile: View {
    let label: String
    /// 画像ができるまでは nil (各ブランドの画像は後から焼き上がる)。
    let preview: UIImage?
    let isSelected: Bool
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            VStack(alignment: .leading, spacing: DS.sp2) {
                Group {
                    if let preview {
                        Image(uiImage: preview).resizable().scaledToFit()
                    } else {
                        DS.surface.aspectRatio(0.8, contentMode: .fit).overlay { ProgressView() }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: DS.rSM, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: DS.rSM, style: .continuous)
                        .strokeBorder(isSelected ? DS.ink : DS.line, lineWidth: isSelected ? 2 : 1)
                }
                // ✓ は画像に重ねず (画像の刷りを隠さない)、下の札の頭に置く。
                HStack(spacing: DS.sp2) {
                    ImasSelectionMark(isSelected: isSelected, color: DS.ink, size: 20)
                    Text(label)
                        .font(.imasScaled(13, weight: .semibold))
                        .foregroundStyle(isSelected ? DS.ink : DS.ink2)
                        .lineLimit(1)
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(preview == nil)
        .accessibilityLabel(String(localized: L10n.Polls.resultShareImageA11y(label: label)))
        .accessibilityValue(isSelected ? String(localized: L10n.Polls.selected) : String(localized: L10n.Polls.unselected))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// 投票の画像 (結果・私の投票) に載せる候補の名前・色・画像を引く。
enum PollShareItems {
    /// 候補の名前と色を master から引き、`imageIds` の分だけ画像を読む。
    /// ImageRenderer は読み込みを待たないので、画像は UIImage にしてから渡す。
    static func resolve(ids: [String], imageIds: Set<String>, target: PollTargetType) async -> [String: PollResultShareItem] {
        var out: [String: PollResultShareItem] = [:]
        let candidates = await PollCandidateResolver.resolve(ids: ids, target: target)
        // ジャケは 1 枚ずつ待つと遅いので、先にまとめて読んでおく (読んだ分は画像の置き場に残る)。
        let artworks = candidates.filter { imageIds.contains($0.key) }.compactMap { _, c -> String? in
            switch c.face {
            case let .song(song), let .performance(song, _): return song.artworkUrl
            default: return nil
            }
        }
        await withTaskGroup(of: Void.self) { group in
            for url in Set(artworks) { group.addTask { _ = await ShareCardArtwork.load(from: url) } }
        }
        for (id, c) in candidates { out[id] = await item(c, wantsImage: imageIds.contains(id)) }
        return out
    }

    /// 候補 1 つの名前・色・絵。
    static func item(_ c: PollCandidate, wantsImage: Bool) async -> PollResultShareItem {
        switch c.face {
        case let .song(song), let .performance(song, _):
            return PollResultShareItem(name: c.title, seed: BrandColors.hex(for: song.brandId),
                                       image: wantsImage ? await ShareCardArtwork.load(from: song.artworkUrl) : nil)
        case let .idol(idol):
            return await idolItem(idol, wantsImage: wantsImage)
        case let .unit(unit, members):
            // ユニットは全員の顔を並べる。メンバーが引けないときだけユニットの画像。
            var item = PollResultShareItem(name: c.title, seed: BrandColors.hex(for: unit.brandId),
                                           image: wantsImage && members.isEmpty ? await localImage(unit.id, kind: .unit) : nil)
            for member in members {
                item.members.append(PollResultShareItem(name: member.label, seed: member.color,
                                                        image: wantsImage ? await memberImage(member.imageURL, of: members.count) : nil,
                                                        monogram: member.label))
            }
            return item
        case let .pair(a, b):
            // ペアは 2 人を並べる。
            return .pair(await idolItem(a, wantsImage: wantsImage), await idolItem(b, wantsImage: wantsImage))
        case let .event(_, date):
            var item = PollResultShareItem(name: c.title, seed: c.seed, image: nil)
            item.stubDate = date.flatMap(stub)
            return item
        case let .show(show):
            var item = PollResultShareItem(name: c.title, seed: c.seed, image: nil)
            item.stubDate = stub(show.date)
            return item
        }
    }

    private static func idolItem(_ idol: Idol, wantsImage: Bool) async -> PollResultShareItem {
        PollResultShareItem(name: idol.name, seed: idol.color,
                            image: wantsImage ? await localImage(idol.id, kind: .idol) : nil,
                            monogram: idol.shortName, brandId: idol.brandId)
    }

    /// `yyyy-MM-dd` の月と日 (半券の日付)。
    private static func stub(_ ymd: String) -> (month: String, day: String)? {
        let parts = ymd.split(separator: "-")
        guard parts.count == 3 else { return nil }
        return (String(parts[1]), String(parts[2]))
    }

    /// ユニットの 1 人の写真。人数が多いほど小さく描くので、読む大きさも抑える (人数ぶんの写真を同時に持つ)。
    @MainActor
    private static func memberImage(_ url: URL?, of count: Int) -> UIImage? {
        url.flatMap { ProducerCardFiles.printImage(at: $0, maxPixels: count <= 6 ? 360 : 200) }
    }

    /// 端末に保存したアイドル・ユニットの代表画像 (無ければ nil → 判子か名前の札)。
    @MainActor
    private static func localImage(_ id: String, kind: GalleryKind) -> UIImage? {
        CustomImageService.shared.imageURL(for: id, kind: kind).flatMap { ProducerCardFiles.printImage(at: $0, maxPixels: 600) }
    }
}

/// ユニット全員の顔を 1 行に並べる。入らない分だけ重ねる (左の人ほど手前)。
struct PollShareMembers: View {
    let members: [PollResultShareItem]
    let width: CGFloat

    var body: some View {
        let row = unitFaceRow(count: UInt32(members.count), width: Double(width), height: Double(width))
        let side = CGFloat(row.side), edge = CGFloat(row.edge)
        ZStack(alignment: .leading) {
            ForEach(members.indices, id: \.self) { index in
                PollShareVisual(item: members[index], side: side)
                    .background(
                        RoundedRectangle(cornerRadius: members[index].image == nil ? side : side * 0.08, style: .continuous)
                            .fill(ShareInk.nearBlack)
                            .padding(-edge)
                    )
                    .offset(x: CGFloat(row.step) * CGFloat(index))
                    .zIndex(Double(members.count - index))
            }
        }
        .frame(width: CGFloat(row.width), height: side, alignment: .leading)
        .frame(width: width)
    }
}

/// 投票の画像の候補 1 つの絵。画像は大きさの決まった枠を先に作り、上寄せで重ねて切る
/// (縦長の写真で顔が切れにくい)。画像の無いアイドルは判子、曲・ユニットは名前の札。
struct PollShareVisual: View {
    let item: PollResultShareItem?
    let side: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: side * 0.08, style: .continuous)
        if let members = item?.members, !members.isEmpty {
            // ユニット: 全員の顔を 1 行に。
            PollShareMembers(members: members, width: side).frame(height: side)
        } else if let partners = item?.partners, partners.count == 2 {
            // ペア: 2 人を同じ大きさで並べる (重ねない)。幅が `side`、高さはその半分ほど。
            let gap = max(3, side * 0.02)
            HStack(spacing: gap) {
                PollShareVisual(item: partners[0], side: (side - gap) / 2)
                PollShareVisual(item: partners[1], side: (side - gap) / 2)
            }
        } else if let date = item?.stubDate {
            // ライブ・公演: 半券の日付 (月・日を細長い太字で)。
            let palette = ShareCardPalette(seed: item?.seed)
            shape
                .fill(palette.accentDeep)
                .frame(width: side, height: side)
                .overlay(
                    VStack(spacing: side * 0.02) {
                        Text(date.month)
                            .font(.system(size: side * 0.16, weight: .bold).monospacedDigit())
                            .foregroundStyle(palette.accent)
                        Text(date.day)
                            .font(.system(size: side * 0.42, weight: .black).width(.compressed).monospacedDigit())
                            .foregroundStyle(.white)
                    }
                )
        } else if let image = item?.image {
            Color.clear
                .frame(width: side, height: side)
                .overlay(alignment: .top) {
                    Image(uiImage: image).resizable().scaledToFill()
                }
                .clipShape(shape)
        } else if let monogram = item?.monogram {
            // 画像の無いアイドルは判子 (メンバーカラーの丸に略称)。
            let palette = ShareCardPalette(seed: item?.seed)
            Circle()
                .fill(palette.accentDeep)
                .overlay(Circle().stroke(palette.accent, lineWidth: side * 0.03))
                .overlay(
                    Text(monogram)
                        .font(.system(size: side * (monogram.count >= 3 ? 0.24 : 0.32), weight: .black))
                        .foregroundStyle(palette.accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .padding(side * 0.12)
                )
                .frame(width: side, height: side)
        } else {
            shape
                .fill(ShareCardPalette(seed: item?.seed).accentDeep)
                .frame(width: side, height: side)
                .overlay(
                    Text(item?.name ?? "")
                        .font(.system(size: side * 0.12, weight: .bold))
                        .foregroundStyle(.white.opacity(0.8))
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                        .padding(side * 0.1)
                )
        }
    }
}
