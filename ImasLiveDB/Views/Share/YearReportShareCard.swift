import SwiftUI
import UIKit

// =============================================================================
// P 活動報告の SNS に貼る画像 (1 枚に 1 テーマ、4:5 = 1080×1350px)。
//
// 暗い地に紙のチケット。上にその年に参加したブランドの色の帯、見出しと大きな数の下に左右の切り欠きと
// 点線、その下に短い一覧。地の下に「♪ #アイドルライブDB / IDOL LIVE DATABASE」。
// 見出し・数・行はコア (`yearReport` の `shareCards` と各一覧)。ここは並べるだけ。
//
// ImageRenderer で焼く固定キャンバスなので、色は固定色・文字は固定 pt。画像は読み込み済みの UIImage を
// `YearReportShareAssets` で渡す (カードの中で読み込まない)。グラデ・ぼかし・光りものは使わない。
// =============================================================================

/// 画像に焼く絵と色 (表示の前に読み込んでおく)。
struct YearReportShareAssets {
    /// ブランド id → 色。
    var brandColors: [String: Color] = [:]
    /// 曲 id → ジャケット。
    var artworks: [String: UIImage] = [:]
    /// アイドル id → 設定した写真。
    var idolPhotos: [String: UIImage] = [:]

    func brandColor(_ id: String?) -> Color {
        id.flatMap { brandColors[$0] } ?? YearShareInk.sub
    }

    /// 画像に要る絵を読む (ジャケットと写真。ImageRenderer は読み込みを待たないので UIImage にしておく)。
    @MainActor
    static func load(for report: YearReport) async -> YearReportShareAssets {
        var assets = YearReportShareAssets()
        var brandIds = Set(report.brandIds)
        report.songs.forEach { if let b = $0.brandId { brandIds.insert(b) } }
        report.glowstickSongs.forEach { if let b = $0.brandId { brandIds.insert(b) } }
        report.cardShows.forEach { if let b = $0.brandId { brandIds.insert(b) } }
        report.idols.forEach { if let b = $0.brandId { brandIds.insert(b) } }
        report.collectedSongs.forEach { if let b = $0.brandId { brandIds.insert(b) } }
        report.showRows.forEach { if let b = $0.brandId { brandIds.insert(b) } }
        for id in brandIds {
            if let hex = BrandColors.hex(for: id) { assets.brandColors[id] = Color(hexString: hex) }
        }
        var jackets: [(String, String?)] = report.collectedJackets.map { ($0.songId, $0.artworkUrl) }
        if let top = report.topSong { jackets.append((top.songId, top.artworkUrl)) }
        await withTaskGroup(of: (String, UIImage?).self) { group in
            for (id, url) in jackets {
                group.addTask { (id, await ShareCardArtwork.load(from: url)) }
            }
            for await (id, image) in group {
                if let image { assets.artworks[id] = image }
            }
        }
        // 写真を焼くのは画像に載る 1 位と 2 位から下だけ。
        for idol in Array(report.idols.prefix(1)) + report.idolRunnersUp {
            if let url = CustomImageService.shared.imageURL(for: idol.idolId, kind: .idol),
               let image = ProducerCardFiles.printImage(at: url, maxPixels: 600) {
                assets.idolPhotos[idol.idolId] = image
            }
        }
        return assets
    }
}

/// 画像の固定色 (紙・墨・地)。
enum YearShareInk {
    static let ground = ShareInk.nearBlack
    static let paper = Color(.sRGB, red: 0xF4 / 255, green: 0xF0 / 255, blue: 0xE6 / 255)
    static let ink = Color(.sRGB, red: 0x1B / 255, green: 0x18 / 255, blue: 0x22 / 255)
    static let sub = Color(.sRGB, red: 0x6B / 255, green: 0x64 / 255, blue: 0x78 / 255)
    static let rule = Color(.sRGB, red: 0xDF / 255, green: 0xD8 / 255, blue: 0xCB / 255)
    static let dash = Color(.sRGB, red: 0xCE / 255, green: 0xC3 / 255, blue: 0xB0 / 255)
    static let tile = Color(.sRGB, red: 0xDF / 255, green: 0xD7 / 255, blue: 0xC7 / 255)
    static let footer = Color(.sRGB, red: 0xA7 / 255, green: 0xA1 / 255, blue: 0xB5 / 255)
    /// UO の色 (コアのサイリウムの定義と同じ値)。
    static let uo = Color(.sRGB, red: 0xFF / 255, green: 0x6A / 255, blue: 0x00 / 255)
}

/// P 活動報告の画像 1 枚。
struct YearReportShareCard: View {
    let report: YearReport
    let card: YearShareCard
    let assets: YearReportShareAssets
    var size: ShareCard.Size = ShareCard.portrait

    /// 紙の端から中身までの余白。
    private let inset: CGFloat = 24

    var body: some View {
        YearShareTicket(
            brandColors: report.brandIds.map { assets.brandColor($0) },
            cut: cutFromTop,
            size: size
        ) {
            ZStack(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    Text(card.title)
                        .font(.system(size: 32, weight: .heavy))
                        .foregroundStyle(YearShareInk.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .padding(.top, 14)
                    hero
                        .frame(height: heroHeight, alignment: .topLeading)
                        .padding(.top, 16)
                }
                .padding(.top, 26)
                // 一覧は切り取り線の下から (帯の 8pt を引いた位置)。
                list.padding(.top, cutFromTop - 8 + 18)
            }
            .padding(.horizontal, inset)
        }
    }

    // MARK: 頭

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(report.imprint)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .tracking(2.6)
                .foregroundStyle(YearShareInk.sub)
            Spacer(minLength: 8)
            if let name = report.name {
                Text(name)
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(1.6)
                    .foregroundStyle(YearShareInk.sub)
                    .lineLimit(1)
            }
        }
    }

    // MARK: 大きな数 / 1 位

    private var isRanking: Bool { card.kind == .songs || card.kind == .idols }

    /// 見出しの下から切り取り線までの高さ。
    private var heroHeight: CGFloat { isRanking ? 165 : 120 }

    /// 紙の上端から切り取り線まで (帯・頭・見出し・数の高さの合計に揃える)。
    private var cutFromTop: CGFloat { isRanking ? 320 : 250 }

    @ViewBuilder
    private var hero: some View {
        switch card.kind {
        case .songs:
            if let song = report.topSong {
                rankHero(
                    visual: AnyView(jacket(song.songId, title: song.title, side: 165)),
                    name: song.title, isOshi: false)
            }
        case .idols:
            if let idol = report.idols.first {
                rankHero(visual: AnyView(idolVisual(idol, side: 165, square: true)), name: idol.name,
                         isOshi: idol.isOshi)
            }
        default:
            bigNumber(size: card.value.count >= 6 ? 92 : 104)
        }
    }

    private func bigNumber(size: CGFloat) -> some View {
        HStack(alignment: .lastTextBaseline, spacing: 4) {
            Text(card.value)
                .font(.system(size: size, weight: .black))
                .tracking(-2)
                .foregroundStyle(YearShareInk.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(card.unit)
                .font(.system(size: 18, weight: .regular))
                .foregroundStyle(YearShareInk.sub)
        }
    }

    private func rankHero(visual: AnyView, name: String, isOshi: Bool) -> some View {
        HStack(alignment: .center, spacing: 18) {
            visual
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text(String(localized: L10n.Events.shareRankFirst))
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundStyle(YearShareInk.paper)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(YearShareInk.ink, in: RoundedRectangle(cornerRadius: 2))
                    if isOshi {
                        Text(String(localized: L10n.Common.myPick))
                            .font(.system(size: 11, weight: .heavy))
                            .foregroundStyle(YearShareInk.ink)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .overlay(RoundedRectangle(cornerRadius: 2).stroke(YearShareInk.ink, lineWidth: 1.2))
                    }
                }
                Text(name)
                    .font(.system(size: 28, weight: .heavy))
                    .foregroundStyle(YearShareInk.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(alignment: .lastTextBaseline, spacing: 3) {
                    Text(card.value)
                        .font(.system(size: 46, weight: .black))
                        .foregroundStyle(YearShareInk.ink)
                    Text(card.unit)
                        .font(.system(size: 14))
                        .foregroundStyle(YearShareInk.sub)
                }
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: 下の一覧

    @ViewBuilder
    private var list: some View {
        switch card.kind {
        case .shows:
            rows(report.recentShowRows.map { show in
                Row(lead: .date(show.dateLabel), bar: assets.brandColor(show.brandId), title: show.title, count: nil)
            }, height: 35, titleSize: 14.5)
        case .songs:
            rows(report.songRunnersUp.map { song in
                Row(lead: .rank(song.rank), bar: assets.brandColor(song.brandId), title: song.title, count: song.count)
            }, height: 44, titleSize: 16)
        case .idols:
            VStack(spacing: 0) {
                ForEach(Array(report.idolRunnersUp.enumerated()), id: \.offset) { i, idol in
                    HStack(spacing: 10) {
                        rankText(idol.rank)
                        idolVisual(idol, side: 24, square: false)
                        Text(idol.name)
                            .font(.system(size: 16))
                            .foregroundStyle(YearShareInk.ink)
                            .lineLimit(1)
                        Spacer(minLength: 8)
                        countText(idol.count)
                    }
                    .frame(height: 44)
                    .overlay(alignment: .bottom) { if i < report.idolRunnersUp.count - 1 { ruleLine } }
                }
            }
        case .collected:
            jacketGrid
        case .money:
            let lines = report.expenses
            rows(lines.map { Row(lead: nil, bar: nil, title: $0.label, count: nil, trailing: $0.amountLabel) },
                 height: lines.count > 5 ? 300 / CGFloat(lines.count) : 53, titleSize: 16)
        case .travel:
            tileMap
        case .glowsticks:
            rows(report.glowstickCardSongs.map { song in
                Row(lead: .rank(song.rank), bar: YearShareInk.uo, title: song.title, count: song.count)
            }, height: 53, titleSize: 16)
        case .cards:
            rows(report.cardShowsCard.map { show in
                Row(lead: nil, bar: nil, title: show.title, count: show.count)
            }, height: 53, titleSize: 16)
        }
    }

    private struct Row {
        enum Lead { case rank(UInt32), date(String) }
        let lead: Lead?
        let bar: Color?
        let title: String
        let count: UInt32?
        var trailing: String? = nil
    }

    private func rows(_ rows: [Row], height: CGFloat, titleSize: CGFloat) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
                HStack(spacing: 10) {
                    switch row.lead {
                    case .rank(let r): rankText(r)
                    case .date(let d):
                        Text(d)
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .foregroundStyle(YearShareInk.sub)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(width: 66, alignment: .leading)
                    case nil: EmptyView()
                    }
                    if let bar = row.bar {
                        Rectangle().fill(bar).frame(width: 3.5, height: 16)
                    }
                    Text(row.title)
                        .font(.system(size: titleSize))
                        .foregroundStyle(YearShareInk.ink)
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    if let count = row.count { countText(count) }
                    if let trailing = row.trailing {
                        Text(trailing)
                            .font(.system(size: 18, weight: .black))
                            .foregroundStyle(YearShareInk.ink)
                            .lineLimit(1)
                    }
                }
                .frame(height: height)
                .overlay(alignment: .bottom) { if i < rows.count - 1 { ruleLine } }
            }
        }
    }

    private var ruleLine: some View {
        Rectangle().fill(YearShareInk.rule).frame(height: 0.75)
    }

    private func rankText(_ rank: UInt32) -> some View {
        Text("\(rank)")
            .font(.system(size: 18, weight: .heavy))
            .foregroundStyle(YearShareInk.sub)
            .frame(width: 26, alignment: .trailing)
    }

    private func countText(_ count: UInt32) -> some View {
        Text("\(count)")
            .font(.system(size: 18, weight: .black))
            .foregroundStyle(YearShareInk.ink)
    }

    // MARK: 絵

    private func jacket(_ songId: String, title: String, side: CGFloat) -> some View {
        Group {
            if let image = assets.artworks[songId] {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                ZStack {
                    YearShareInk.tile
                    Text(title)
                        .font(.system(size: max(9, side * 0.09), weight: .bold))
                        .foregroundStyle(YearShareInk.sub)
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                        .padding(side * 0.08)
                }
            }
        }
        .frame(width: side, height: side)
        .clipShape(RoundedRectangle(cornerRadius: side > 100 ? 4 : 2))
    }

    /// アイドルの写真 (設定していれば)。無ければ判子 (紙の白の丸に担当色の輪と短い名前)。
    @ViewBuilder
    private func idolVisual(_ idol: YearReportIdol, side: CGFloat, square: Bool) -> some View {
        let color = Color(hexString: idol.color ?? BrandColors.hex(for: idol.brandId), default: YearShareInk.sub)
        if let photo = assets.idolPhotos[idol.idolId] {
            Color.clear
                .frame(width: side, height: side)
                .overlay(alignment: .top) { Image(uiImage: photo).resizable().scaledToFill() }
                .clipShape(square ? AnyShape(RoundedRectangle(cornerRadius: 4)) : AnyShape(Circle()))
        } else {
            let ring = max(1.25, side * 0.022)
            ZStack {
                Circle().fill(Color.white)
                Circle().strokeBorder(color, lineWidth: ring)
                if idol.isOshi && square {
                    Circle().strokeBorder(color, lineWidth: ring).padding(ring * 3)
                }
                Text(idol.shortName)
                    .font(.system(size: side * 0.3, weight: .bold))
                    .foregroundStyle(color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .padding(.horizontal, side * 0.12)
            }
            .frame(width: side, height: side)
        }
    }

    private var jacketGrid: some View {
        let columns = 5, gap: CGFloat = 9
        let side = (size.width - 28 * 2 - inset * 2 - gap * CGFloat(columns - 1)) / CGFloat(columns)
        let items = report.collectedJackets
        return VStack(alignment: .leading, spacing: gap) {
            ForEach(0..<Int((items.count + columns - 1) / columns), id: \.self) { r in
                HStack(spacing: gap) {
                    ForEach(r * columns..<min(items.count, (r + 1) * columns), id: \.self) { i in
                        jacket(items[i].songId, title: items[i].title, side: side)
                    }
                }
            }
        }
    }

    /// 都道府県の升の地図 (行った所を墨で塗る)。升の位置は `ImasJapanTileMap.tiles`。
    private var tileMap: some View {
        let lit = Set(report.prefectures.map { Int($0.code) })
        let cell: CGFloat = 22
        return ZStack(alignment: .topLeading) {
            ForEach(Array(ImasJapanTileMap.tiles.keys).sorted(), id: \.self) { code in
                let (c, r) = ImasJapanTileMap.tiles[code]!
                Rectangle()
                    .fill(lit.contains(code) ? YearShareInk.ink : YearShareInk.tile)
                    .frame(width: cell - 2, height: cell - 2)
                    .offset(x: CGFloat(c) * cell, y: CGFloat(r) * cell)
            }
        }
        .frame(width: cell * 13, height: cell * 13, alignment: .topLeading)
        .frame(maxWidth: .infinity)
    }
}

/// 画像の骨格: 暗い地に紙のチケット (上にブランドの色の帯、`cut` の高さに切り欠きと点線)、下に流入の印字。
struct YearShareTicket<Content: View>: View {
    let brandColors: [Color]
    /// 紙の上端から切り取り線までの高さ。
    let cut: CGFloat
    var size: ShareCard.Size = ShareCard.portrait
    @ViewBuilder var content: Content

    private let margin: CGFloat = 28
    private let footerHeight: CGFloat = 78

    var body: some View {
        let paperWidth = size.width - margin * 2
        let paperHeight = size.height - margin - footerHeight
        let shape = ImasTicketShape(cornerRadius: 9, cut: .horizontal(fromTop: cut), notchRadius: 11)
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                YearShareInk.paper
                VStack(spacing: 0) {
                    band.frame(height: 8)
                    content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
                ImasPerforation(color: YearShareInk.dash, lineWidth: 1)
                    .padding(.horizontal, 12)
                    .offset(y: cut)
            }
            .frame(width: paperWidth, height: paperHeight)
            .clipShape(shape)
            .padding(.top, margin)
            footer
                .frame(width: paperWidth - 8, height: footerHeight)
        }
        .frame(width: size.width, height: size.height)
        .background(YearShareInk.ground)
    }

    private var band: some View {
        HStack(spacing: 0) {
            if brandColors.isEmpty {
                YearShareInk.ink
            } else {
                ForEach(Array(brandColors.enumerated()), id: \.offset) { _, color in color }
            }
        }
    }

    private var footer: some View {
        HStack {
            Text("♪ #アイドルライブDB")
                .font(.system(size: 16, weight: .bold))
            Spacer()
            Text("IDOL LIVE DATABASE")
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .tracking(4)
        }
        .foregroundStyle(YearShareInk.footer)
    }
}
