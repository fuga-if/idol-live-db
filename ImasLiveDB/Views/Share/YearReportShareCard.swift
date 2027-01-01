import SwiftUI
import UIKit

// =============================================================================
// P 活動報告の SNS に貼る画像 (4:5 = 1080×1350px)。
//
// 「〈年〉 年のぜんぶ」と曲の 3 枚 (回収・初披露・久しぶり) は、紙いっぱいに公演と曲名を並べる
// (YearReportListCards.swift)。ここにあるのは遠征・折った UO・使った金額の 1 枚: 暗い地に紙のチケット、
// 上にその年に参加したブランドの色の帯、見出しと大きな数の下に切り欠きと点線、その下に短い一覧。
// 見出し・数・行はコア (`yearReport` の `shareCards` と各一覧)。ここは並べるだけ。
//
// ImageRenderer で焼く固定キャンバスなので、色は固定色・文字は固定 pt。グラデ・ぼかし・光りものは使わない。
// =============================================================================

/// 画像と「ぜんぶ」の画面に使うブランドの色。
struct YearReportShareAssets {
    /// ブランド id → 色。
    private var brandColors: [String: Color] = [:]

    @MainActor
    init(report: YearReport) {
        var ids = Set(report.brandIds)
        ids.formUnion(report.songs.compactMap(\.brandId))
        ids.formUnion(report.cardShows.compactMap(\.brandId))
        ids.formUnion(report.collectedSongs.compactMap(\.brandId))
        ids.formUnion(report.overview.debuts.compactMap(\.brandId))
        ids.formUnion(report.comebacks.compactMap(\.brandId))
        for id in ids {
            if let hex = BrandColors.hex(for: id) { brandColors[id] = Color(hexString: hex) }
        }
    }

    func brandColor(_ id: String?) -> Color {
        id.flatMap { brandColors[$0] } ?? YearShareInk.sub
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
    /// 名前だけの画像の、ライブ名から右へ伸びる線。
    static let leader = Color(.sRGB, red: 0xBD / 255, green: 0xB4 / 255, blue: 0xA4 / 255)
    /// 名前だけの画像の、下の帯の右の文字。
    static let footerSub = Color(.sRGB, red: 0xCF / 255, green: 0xC8 / 255, blue: 0xD8 / 255)
    /// UO の色 (コアのサイリウムの定義と同じ値)。
    static let uo = Color(.sRGB, red: 0xFF / 255, green: 0x6A / 255, blue: 0x00 / 255)
}

/// P 活動報告の画像 1 枚。
struct YearReportShareCard: View {
    let report: YearReport
    let card: YearShareCard
    let assets: YearReportShareAssets
    var size: ShareCard.Size = ShareCard.portrait

    var body: some View {
        switch card.kind {
        case .overview: YearOverviewCard(report: report, assets: assets)
        case .collected:
            YearSongNamesCard(report: report, card: card, groups: report.collectedGroups, assets: assets)
        case .debuts:
            YearSongNamesCard(report: report, card: card, groups: report.debutGroups, assets: assets)
        case .comebacks: YearComebackCard(report: report, card: card, assets: assets)
        case .travel, .glowsticks, .money:
            YearNumberCard(report: report, card: card, assets: assets, size: size)
        }
    }
}

/// 大きな数と短い一覧の 1 枚 (遠征・折った UO・使った金額)。
private struct YearNumberCard: View {
    let report: YearReport
    let card: YearShareCard
    let assets: YearReportShareAssets
    let size: ShareCard.Size

    /// 紙の端から中身までの余白。
    private let inset: CGFloat = 24
    /// 紙の上端から切り取り線まで (帯・頭・見出し・数の高さの合計に揃える)。
    private let cutFromTop: CGFloat = 250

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
                    bigNumber(size: card.value.count >= 6 ? 92 : 104)
                        .frame(height: 120, alignment: .topLeading)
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

    // MARK: 下の一覧

    @ViewBuilder
    private var list: some View {
        switch card.kind {
        case .glowsticks:
            rows(report.glowstickCardSongs.map { song in
                Row(rank: song.rank, bar: YearShareInk.uo, title: song.title, trailing: "\(song.count)")
            }, height: 53)
        case .money:
            let lines = report.expenses
            rows(lines.map { Row(rank: nil, bar: nil, title: $0.label, trailing: $0.amountLabel) },
                 height: lines.count > 5 ? 300 / CGFloat(lines.count) : 53)
        case .travel:
            tileMap
        case .overview, .collected, .debuts, .comebacks:
            EmptyView()
        }
    }

    private struct Row {
        let rank: UInt32?
        let bar: Color?
        let title: String
        let trailing: String
    }

    private func rows(_ rows: [Row], height: CGFloat) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
                HStack(spacing: 10) {
                    if let rank = row.rank {
                        Text("\(rank)")
                            .font(.system(size: 18, weight: .heavy))
                            .foregroundStyle(YearShareInk.sub)
                            .frame(width: 26, alignment: .trailing)
                    }
                    if let bar = row.bar {
                        Rectangle().fill(bar).frame(width: 3.5, height: 16)
                    }
                    Text(row.title)
                        .font(.system(size: 16))
                        .foregroundStyle(YearShareInk.ink)
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    Text(row.trailing)
                        .font(.system(size: 18, weight: .black))
                        .foregroundStyle(YearShareInk.ink)
                        .lineLimit(1)
                }
                .frame(height: height)
                .overlay(alignment: .bottom) {
                    if i < rows.count - 1 {
                        Rectangle().fill(YearShareInk.rule).frame(height: 0.75)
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

extension YearShareCardKind {
    /// 焼く倍率。曲名を小さい字で全部並べる 2 枚 (回収・初披露) だけ、広げて読めるよう 4 倍 (2160×2700px)。
    var imageScale: CGFloat { self == .collected || self == .debuts ? 4 : 2 }
}
