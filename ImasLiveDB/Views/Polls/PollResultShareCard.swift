import SwiftUI
import UIKit

/// 投票結果の画像に載せる候補 1 つ (名前・差し色・焼き込む画像)。
struct PollResultShareItem {
    let name: String
    /// 差し色の拠り所 (曲・ユニットはブランド色、アイドルはメンバーカラー)。
    let seed: String?
    /// 表彰台に焼く画像。曲はジャケ、アイドル・ユニットは端末に保存した画像。
    var image: UIImage?
    /// 画像の無いアイドルの判子の文字 (略称)。曲・ユニットは nil。
    var monogram: String?
    /// ペアの 2 人 (重ねて描く)。ペアでなければ空。
    var partners: [PollResultShareItem] = []
    /// ライブ・公演の半券の日付 (「11」「07」→ 月・日)。ライブ・公演でなければ nil。
    var stubDate: (month: String, day: String)? = nil
}

/// お題のシェア。全体とブランド別の結果画像を並べ、✓ を付けた画像と本文をまとめて OS の共有シートに渡す。
/// 並べる画像・✓ の初期・ボタンの文言はコアの `pollShareSet` / `pollShareButtonLabel` / `pollShareNote`。
struct PollShareSheet: View {
    let poll: Poll
    let entries: [PollEntry]
    /// 候補のブランド (結果画面で引いた候補から)。分からない候補は渡さない。
    let entryBrands: [PollEntryBrand]
    let brands: [Brand]
    /// 全体の画像に載せられるコメント (♥ の多い上位 1 件) を引く。nil ならコメントの行を出さない。
    var loadComment: (() async -> PollShareCommentPick?)? = nil
    /// 「Xに投稿済み」の付け外し (運営だけ)。変えられなければ false。nil ならチェックを出さない。
    var setXPosted: ((Bool) async -> Bool)? = nil

    @State private var set: PollShareSet?
    @State private var cardInput: PollShareSetInput?
    @State private var commentPick: PollShareCommentPick?
    @State private var includesComment = false
    @State private var items: [String: PollResultShareItem] = [:]
    @State private var selected: Set<String> = []
    @State private var showRenderError = false
    @State private var isMarkingXPosted = false
    @State private var showXPostedError = false

    private var cardSize: ShareCard.Size { ShareCard.portrait }

    var body: some View {
        ShareCardSheet(title: String(localized: L10n.Polls.share), screenName: "poll_share") {
            VStack(alignment: .leading, spacing: DS.sp4) {
                if let set {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DS.sp4), count: 2),
                              spacing: DS.sp4) {
                        ForEach(set.images, id: \.key) { image in
                            PollShareTile(label: image.label, isSelected: selected.contains(image.key),
                                          canvas: CGSize(width: cardSize.width, height: cardSize.height)) {
                                toggle(image.key)
                            } card: {
                                PollShareImageCard(image: image, items: items, size: cardSize)
                            }
                        }
                    }
                    if let commentPick {
                        PollShareCommentToggle(pick: commentPick, isOn: includesComment) {
                            includesComment.toggle()
                            rebuild()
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
        let images = picked.compactMap { ShareCardRenderer.render(PollShareImageCard(image: $0, items: items, size: cardSize)) }
        guard images.count == picked.count else {
            showRenderError = true
            return
        }
        AppAnalytics.tap("poll_share.share")
        // 本文はお題名・立てた人の説明文・タグ (URL は付けない。画像に結果が刷ってある)。
        let text = sharePollResultText(title: poll.title, description: poll.description, scopeNote: poll.scopeNote(brands))
        SystemShare.present(items: images.map { ShareCardImageSource($0) } + [text],
                            onSharedToX: setXPosted == nil ? nil : { markSharedToX() })
    }

    /// X への共有が終わったら「Xに投稿済み」を付ける。もう付いていれば何もしない (最初の日時のまま)。
    private func markSharedToX() {
        if poll.xPostedAt == nil { toggleXPosted() }
    }

    /// コメントの付け外しで全体の画像を組み直す (候補の名前・画像は読み直さない)。
    private func rebuild() {
        guard var input = cardInput else { return }
        input.comment = includesComment ? commentPick?.comment : nil
        set = pollShareSet(input: input)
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
        let pick = await loadComment?()
        var input = PollShareSetInput(
            card: card,
            entryBrands: entryBrands,
            brandOrder: brands.sorted { $0.sortOrder < $1.sortOrder }.map(\.id),
            brandNames: brands.map { BrandShortName(brandId: $0.id, shortName: $0.shortName) },
            // ブランド限定のお題は全体の画像の題の下にブランドの注釈を刷る。
            scopeBrandIds: poll.scopedBrandIds,
            comment: nil
        )
        // 名前を引く候補は、コメントを載せないとき (行の多い方) で集める。
        let built = pollShareSet(input: input)
        var ids: [String] = []
        var imageIds: Set<String> = []
        for image in built.images {
            let rows = image.card.podium + image.card.rest + (image.digest ?? []).flatMap(\.rows)
            for row in rows where !ids.contains(row.entityId) { ids.append(row.entityId) }
            imageIds.formUnion(image.card.podium.map(\.entityId))
            // ブランド別 1 位は全員の絵を並べる (名前と絵は、そのブランドの画像の表彰台と同じ候補)。
            for id in (image.brandTops ?? []).flatMap({ $0 }).flatMap(\.entityIds) {
                if !ids.contains(id) { ids.append(id) }
                imageIds.insert(id)
            }
        }
        if let id = pick?.comment.entityId, !ids.contains(id) { ids.append(id) }
        items = await PollShareItems.resolve(ids: ids, imageIds: imageIds, target: poll.targetType)
        selected = Set(built.images.filter(\.selectedByDefault).map(\.key))
        commentPick = pick
        includesComment = pick?.selectedByDefault ?? false
        input.comment = includesComment ? pick?.comment : nil
        cardInput = input
        set = includesComment ? pollShareSet(input: input) : built
        #if DEBUG
        if let set { PollPreviewHarness.dumpShareImages(set.images.map { PollShareImageCard(image: $0, items: items, size: cardSize) }) }
        #endif
    }
}

/// シェアのシートの「上位のコメントを載せる」。押すと全体の画像にコメントが付け外しされる。
private struct PollShareCommentToggle: View {
    let pick: PollShareCommentPick
    let isOn: Bool
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            HStack(alignment: .top, spacing: DS.sp2) {
                ImasSelectionMark(isSelected: isOn, color: DS.ink, size: 20)
                VStack(alignment: .leading, spacing: DS.sp1) {
                    HStack(spacing: DS.sp2) {
                        Text(pick.label)
                            .font(.imasScaled(13, weight: .semibold))
                            .foregroundStyle(isOn ? DS.ink : DS.ink2)
                        if !pick.caption.isEmpty {
                            Text(pick.caption)
                                .font(.imasScaled(12))
                                .foregroundStyle(DS.ink2)
                        }
                    }
                    Text(pick.comment.body)
                        .font(.imasScaled(13))
                        .foregroundStyle(DS.ink2)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(pick.label)
        .accessibilityValue(isOn ? String(localized: L10n.Polls.selected) : String(localized: L10n.Polls.unselected))
        .accessibilityAddTraits(isOn ? .isSelected : [])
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

/// シェアの画像 1 枚の絵。ブランド別 1 位・ブランド別のまとめはそれぞれの組み、ほかは表彰台のポスター。
struct PollShareImageCard: View {
    let image: PollShareImage
    let items: [String: PollResultShareItem]
    var size: ShareCard.Size = ShareCard.portrait

    var body: some View {
        if let tops = image.brandTops {
            PollBrandTopsShareCard(card: image.card, rows: tops, items: items, size: size)
        } else if let digest = image.digest {
            PollBrandDigestShareCard(card: image.card, brands: digest, items: items, size: size)
        } else {
            PollResultShareCard(card: image.card, items: items, size: size)
        }
    }
}

/// 画像: ブランド別 1 位。ブランドの札・1 位の絵・名前・票を 1 つの枠にして、コアの決めた段で並べる。
/// 絵は表彰台と同じ (`PollShareVisual`)。同票の 1 位は 2 つの絵を斜めに重ね、名前を 2 行で出す。
struct PollBrandTopsShareCard: View {
    let card: PollResultCard
    /// 外側が段、内側が左からの並び。
    let rows: [[PollBrandTop]]
    let items: [String: PollResultShareItem]
    var size: ShareCard.Size = ShareCard.portrait

    private static let slotSpacing: CGFloat = 12
    private static let rowSpacing: CGFloat = 18

    /// 1 段に並ぶ数 (いちばん多い段) で字の大きさを決める。
    private struct Metrics {
        let labelSize: CGFloat
        let nameSize: CGFloat
        let votesSize: CGFloat

        init(columns: Int) {
            switch columns {
            case ...2: (labelSize, nameSize, votesSize) = (15, 20, 36)
            case 3: (labelSize, nameSize, votesSize) = (13, 16, 30)
            case 4: (labelSize, nameSize, votesSize) = (12, 14, 26)
            default: (labelSize, nameSize, votesSize) = (10, 12, 22)
            }
        }

        var labelHeight: CGFloat { (labelSize * 1.3).rounded(.up) }
        var votesHeight: CGFloat { (votesSize * 1.15).rounded(.up) }
        func namesHeight(lines: Int) -> CGFloat { (nameSize * 1.25 * CGFloat(lines)).rounded(.up) }
        /// 絵を除いた枠の高さ (札・名前・票と、その間)。
        func textHeight(lines: Int) -> CGFloat { labelHeight + 8 + 8 + namesHeight(lines: lines) + 2 + votesHeight }
    }

    private var columns: Int { max(rows.map(\.count).max() ?? 1, 1) }

    var body: some View {
        PosterShareScaffold(
            palette: ShareCardPalette(seed: nil),
            width: size.width, height: size.height,
            kicker: card.kicker,
            trailingKicker: card.imprint,
            title: card.title,
            titleSize: 38,
            subtitle: card.subtitle
        ) {
            // 題が 1 行か 2 行かで残りの高さが変わるので、測ってから絵の大きさを決める。
            GeometryReader { geo in
                grid(in: geo.size)
                    .frame(width: geo.size.width, height: geo.size.height)
            }
            .padding(.top, 20)
            .layoutPriority(1)
        }
    }

    private func grid(in area: CGSize) -> some View {
        let metrics = Metrics(columns: columns)
        let slotWidth = (area.width - Self.slotSpacing * CGFloat(columns - 1)) / CGFloat(columns)
        let lines = rows.map { nameLines($0, width: slotWidth, metrics: metrics) }
        let textHeight = lines.reduce(0) { $0 + metrics.textHeight(lines: $1) }
        let free = area.height - Self.rowSpacing * CGFloat(rows.count - 1) - textHeight
        let side = max(40, min(200, slotWidth - 4, free / CGFloat(max(rows.count, 1))))
        return VStack(spacing: Self.rowSpacing) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                HStack(alignment: .top, spacing: Self.slotSpacing) {
                    ForEach(row, id: \.brandId) { top in
                        slot(top, width: slotWidth, side: side, lines: lines[index], metrics: metrics)
                    }
                }
            }
        }
    }

    /// その段の名前に要る行数。同票か、少し縮めても 1 行に収まらない名前があれば 2 行。
    private func nameLines(_ row: [PollBrandTop], width: CGFloat, metrics: Metrics) -> Int {
        let font = UIFont.systemFont(ofSize: metrics.nameSize * 0.9, weight: .bold)
        let needsTwo = row.contains { top in
            top.entityIds.count > 1 || (name(top.entityIds.first) as NSString).size(withAttributes: [.font: font]).width > width
        }
        return needsTwo ? 2 : 1
    }

    private func name(_ id: String?) -> String { id.flatMap { items[$0]?.name } ?? "" }

    /// 名前の行。同票の 2 つは 1 行ずつ、3 つ以上は 1 つ目と残りの数。
    private func nameTexts(_ top: PollBrandTop) -> [String] {
        guard top.entityIds.count > 1 else { return [name(top.entityIds.first)] }
        return [name(top.entityIds[0]), top.moreLabel ?? name(top.entityIds[1])]
    }

    private func visual(_ top: PollBrandTop) -> PollResultShareItem? {
        let found = top.entityIds.map { items[$0] ?? PollResultShareItem(name: "", seed: nil) }
        guard found.count == 2 else { return found.first }
        var pair = PollResultShareItem(name: "", seed: nil)
        pair.partners = found
        return pair
    }

    private func slot(_ top: PollBrandTop, width: CGFloat, side: CGFloat, lines: Int, metrics: Metrics) -> some View {
        let names = nameTexts(top)
        return VStack(spacing: 0) {
            HStack(spacing: 5) {
                Rectangle()
                    .fill(ShareCardPalette(seed: BrandColors.hex(for: top.brandId)).accent)
                    .frame(width: 4, height: metrics.labelSize + 1)
                Text(top.label)
                    .font(.system(size: metrics.labelSize, weight: .heavy))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(height: metrics.labelHeight)
            PollShareVisual(item: visual(top), side: side)
                .padding(.vertical, 8)
            VStack(spacing: 0) {
                ForEach(Array(names.enumerated()), id: \.offset) { _, text in
                    Text(text)
                        .font(.system(size: metrics.nameSize, weight: .bold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .lineLimit(names.count > 1 ? 1 : lines)
                        .minimumScaleFactor(0.75)
                }
            }
            .frame(width: width, height: metrics.namesHeight(lines: lines), alignment: .top)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text("\(top.voteCount)")
                    .font(.system(size: metrics.votesSize, weight: .heavy).width(.compressed).monospacedDigit())
                    .foregroundStyle(.white)
                Text(String(localized: L10n.Polls.unitVotes))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.6))
            }
            .padding(.top, 2)
            .frame(height: metrics.votesHeight + 2)
        }
        .frame(width: width)
    }
}

/// 画像: ブランド別のまとめ。ブランドごとに上位 3 つを 2 列に詰める (ブランドの印はブランド色の棒)。
struct PollBrandDigestShareCard: View {
    let card: PollResultCard
    let brands: [PollDigestBrand]
    let items: [String: PollResultShareItem]
    var size: ShareCard.Size = ShareCard.portrait

    /// ブランドが 6 つまでなら 3 段に収まるので字を大きくする (7 つ以上は 4〜5 段に詰める)。
    private var roomy: Bool { brands.count <= 6 }

    var body: some View {
        PosterShareScaffold(
            palette: ShareCardPalette(seed: nil),
            width: size.width, height: size.height,
            kicker: card.kicker,
            trailingKicker: card.imprint,
            title: card.title,
            titleSize: 38,
            subtitle: card.subtitle
        ) {
            let columns = Array(repeating: GridItem(.flexible(), spacing: 22, alignment: .top), count: 2)
            LazyVGrid(columns: columns, alignment: .leading, spacing: roomy ? 26 : 14) {
                ForEach(brands, id: \.brandId) { brand in block(brand) }
            }
            .padding(.top, roomy ? 26 : 18)
        }
    }

    private func block(_ brand: PollDigestBrand) -> some View {
        VStack(alignment: .leading, spacing: roomy ? 8 : 5) {
            HStack(spacing: 7) {
                Rectangle()
                    .fill(ShareCardPalette(seed: BrandColors.hex(for: brand.brandId)).accent)
                    .frame(width: 4, height: roomy ? 17 : 13)
                Text(brand.label)
                    .font(.system(size: roomy ? 17 : 13, weight: .heavy))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
            ForEach(brand.rows, id: \.entityId) { row in
                HStack(spacing: 7) {
                    Text("\(row.rank)")
                        .font(.system(size: roomy ? 20 : 15, weight: .heavy).width(.compressed).monospacedDigit())
                        .foregroundStyle(row.rank == 1 ? .white : .white.opacity(0.5))
                        .frame(width: roomy ? 18 : 14, alignment: .trailing)
                    Text(items[row.entityId]?.name ?? "")
                        .font(.system(size: roomy ? 15 : 12, weight: row.rank == 1 ? .bold : .semibold))
                        .foregroundStyle(.white.opacity(row.rank == 1 ? 1 : 0.85))
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text("\(row.voteCount)")
                        .font(.system(size: roomy ? 18 : 14, weight: .heavy).width(.compressed).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.7))
                }
            }
        }
    }
}

/// シェアのシートの画像 1 枚。押すと ✓ が付け外しされる。
private struct PollShareTile<Card: View>: View {
    let label: String
    let isSelected: Bool
    let canvas: CGSize
    let onToggle: () -> Void
    @ViewBuilder let card: () -> Card

    var body: some View {
        Button(action: onToggle) {
            VStack(alignment: .leading, spacing: DS.sp2) {
                GeometryReader { geo in
                    card()
                        .frame(width: canvas.width, height: canvas.height)
                        .scaleEffect(geo.size.width / canvas.width, anchor: .topLeading)
                }
                .aspectRatio(canvas.width / canvas.height, contentMode: .fit)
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
        for (id, c) in candidates {
            let wantsImage = imageIds.contains(id)
            switch c.face {
            case let .song(song), let .performance(song, _):
                out[id] = PollResultShareItem(name: c.title, seed: BrandColors.hex(for: song.brandId),
                                              image: wantsImage ? await ShareCardArtwork.load(from: song.artworkUrl) : nil)
            case let .idol(idol):
                out[id] = await idolItem(idol, wantsImage: wantsImage)
            case let .unit(unit, _):
                out[id] = PollResultShareItem(
                    name: c.title, seed: BrandColors.hex(for: unit.brandId),
                    image: wantsImage ? await localImage(unit.id, kind: .unit) : nil)
            case let .pair(a, b):
                // ペアは 2 人を重ねる (表彰台の顔)。
                var item = PollResultShareItem(name: c.title, seed: a.color, image: nil)
                item.partners = [await idolItem(a, wantsImage: wantsImage), await idolItem(b, wantsImage: wantsImage)]
                out[id] = item
            case let .event(_, date):
                var item = PollResultShareItem(name: c.title, seed: c.seed, image: nil)
                item.stubDate = date.flatMap(stub)
                out[id] = item
            case let .show(show):
                var item = PollResultShareItem(name: c.title, seed: c.seed, image: nil)
                item.stubDate = stub(show.date)
                out[id] = item
            }
        }
        return out
    }

    private static func idolItem(_ idol: Idol, wantsImage: Bool) async -> PollResultShareItem {
        PollResultShareItem(name: idol.name, seed: idol.color,
                            image: wantsImage ? await localImage(idol.id, kind: .idol) : nil,
                            monogram: idol.shortName)
    }

    /// `yyyy-MM-dd` の月と日 (半券の日付)。
    private static func stub(_ ymd: String) -> (month: String, day: String)? {
        let parts = ymd.split(separator: "-")
        guard parts.count == 3 else { return nil }
        return (String(parts[1]), String(parts[2]))
    }

    /// 端末に保存したアイドル・ユニットの代表画像 (無ければ nil → 判子か名前の札)。
    @MainActor
    private static func localImage(_ id: String, kind: GalleryKind) -> UIImage? {
        CustomImageService.shared.imageURL(for: id, kind: kind).flatMap { ProducerCardFiles.printImage(at: $0, maxPixels: 600) }
    }
}

/// 画像: 投票結果のポスター。骨格は `PosterShareScaffold`、中身はソートメーカーの画像と同じ組み
/// (1〜3 位の表彰台を 2 位・1 位・3 位の順に、4 位以降を 2 列)。票数は順位の下と行末に刷る。
///
/// ImageRenderer で焼く固定キャンバスなので、色は固定色だけ、文字は固定 pt。
struct PollResultShareCard: View {
    let card: PollResultCard
    let items: [String: PollResultShareItem]
    var size: ShareCard.Size = ShareCard.portrait

    private var palette: ShareCardPalette {
        ShareCardPalette(seed: card.podium.first.flatMap { items[$0.entityId]?.seed })
    }

    var body: some View {
        PosterShareScaffold(
            palette: palette,
            width: size.width, height: size.height,
            kicker: card.kicker,
            trailingKicker: card.imprint,
            title: card.title,
            titleSize: 38,
            subtitle: card.subtitle
        ) {
            VStack(alignment: .leading, spacing: 0) {
                podiumRow
                    .frame(maxWidth: .infinity)
                    .padding(.top, card.comment == nil ? 18 : 12)
                if !card.rest.isEmpty {
                    Rectangle().fill(.white.opacity(0.12)).frame(height: 1)
                        .padding(.top, 16)
                    restGrid.padding(.top, 14)
                }
                if let comment = card.comment {
                    commentBlock(comment).padding(.top, card.rest.isEmpty ? 22 : 16)
                }
            }
        }
    }

    // MARK: コメント

    /// 下に刷るコメント。左に投票先の色の棒、本文、書いた人と投票先。
    /// 本文は残りの高さに収まるだけ刷る (長い題や行の多い結果でも、見出しと足を押し出さない)。
    private func commentBlock(_ comment: PollCardComment) -> some View {
        let voted = comment.entityId.flatMap { items[$0] }
        return VStack(alignment: .leading, spacing: 8) {
            Text(comment.body)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(.white)
                .lineSpacing(3)
                .lineLimit(4)
                .truncationMode(.tail)
            HStack(spacing: 6) {
                Text(comment.authorName)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.7))
                    .lineLimit(1)
                if let voted {
                    Text(String(localized: L10n.Polls.resultShareVotedFor(name: voted.name)))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.5))
                        .lineLimit(1)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.leading, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        // 棒は本文の高さに合わせる (HStack に置くと棒が残りの高さを全部取りに行く)。
        .background(alignment: .leading) {
            Rectangle()
                .fill(voted.map { ShareCardPalette(seed: $0.seed).accent } ?? .white.opacity(0.35))
                .frame(width: 4)
        }
        // 表彰台と 4 位以降を先に置き、コメントは余りの高さで折る。
        .layoutPriority(-1)
    }

    private func name(_ row: PollCardRow) -> String { items[row.entityId]?.name ?? "" }

    // MARK: 表彰台

    private var podiumRow: some View {
        let order = [1, 0, 2].filter { $0 < card.podium.count }
        return HStack(alignment: .bottom, spacing: 14) {
            ForEach(order, id: \.self) { i in
                podiumSlot(card.podium[i], isFirst: i == 0)
            }
        }
    }

    private func podiumSlot(_ row: PollCardRow, isFirst: Bool) -> some View {
        // コメントを載せるときは表彰台の画像を小さくして、コメントの行を空ける。
        let compact = card.comment != nil
        let side: CGFloat = isFirst ? (compact ? 108 : 148) : (compact ? 84 : 112)
        // 名前の幅は小さくしない (縦に増えないし、曲名が余計に折れる)。
        let nameWidth: CGFloat = (isFirst ? 148 : 112) + 12
        return VStack(spacing: 8) {
            Text("\(row.rank)")
                .font(.system(size: isFirst ? (compact ? 36 : 44) : (compact ? 28 : 32), weight: .black).width(.compressed).monospacedDigit())
                .foregroundStyle(row.rank == 1 ? palette.accent : .white.opacity(0.75))
            PollShareVisual(item: items[row.entityId], side: side)
            Text(name(row))
                .font(.system(size: isFirst ? 15 : 12, weight: .bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .frame(width: nameWidth, height: isFirst ? 40 : 32, alignment: .top)
            votes(row.voteCount, size: isFirst ? 26 : 20)
        }
    }

    private func votes(_ count: UInt32, size: CGFloat) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text("\(count)")
                .font(.system(size: size, weight: .heavy).width(.compressed).monospacedDigit())
                .foregroundStyle(.white)
            Text(String(localized: L10n.Polls.unitVotes))
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white.opacity(0.6))
        }
    }

    // MARK: 4 位以降

    private var restGrid: some View {
        // 縦に読めるよう左列に前半 (7 件なら 4 件)、右列に残り。
        let half = (card.rest.count + 1) / 2
        let left = Array(card.rest.prefix(half))
        let right = Array(card.rest.dropFirst(half))
        return HStack(alignment: .top, spacing: 20) {
            column(left)
            column(right)
        }
    }

    private func column(_ rows: [PollCardRow]) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            ForEach(rows, id: \.entityId) { row in
                HStack(spacing: 8) {
                    Text("\(row.rank)")
                        .font(.system(size: 20, weight: .heavy).width(.compressed).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.5))
                        .frame(width: 22, alignment: .trailing)
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(ShareCardPalette(seed: items[row.entityId]?.seed).accent)
                        .frame(width: 3, height: 14)
                    Text(name(row))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.92))
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text("\(row.voteCount)")
                        .font(.system(size: 15, weight: .heavy).width(.compressed).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.7))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 投票の画像の候補 1 つの絵。画像は大きさの決まった枠を先に作り、上寄せで重ねて切る
/// (縦長の写真で顔が切れにくい)。画像の無いアイドルは判子、曲・ユニットは名前の札。
struct PollShareVisual: View {
    let item: PollResultShareItem?
    let side: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: side * 0.08, style: .continuous)
        if let partners = item?.partners, partners.count == 2 {
            // ペア: 2 人を斜めに重ねる。
            ZStack(alignment: .topLeading) {
                PollShareVisual(item: partners[0], side: side * 0.68)
                PollShareVisual(item: partners[1], side: side * 0.68)
                    .offset(x: side * 0.32, y: side * 0.32)
            }
            .frame(width: side, height: side, alignment: .topLeading)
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
