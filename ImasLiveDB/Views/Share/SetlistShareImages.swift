import Nuke
import OSLog
import SwiftUI
import UIKit

private let logger = Logger(subsystem: "com.fugaif.ImasLiveDB", category: "setlist_share_image")

// =============================================================================
// セトリの共有画像 2 種 (X 向け)
//
// - `SetlistWideImage` … 横長 2 段組のセトリ (幅 1200)。曲順・ジャケット・曲名と歌唱者・
//   右端に「初披露」か「N か月ぶり」と「N 回目」。
// - `SetlistMatrixImage` … 歌唱メンバー表 (行 = 曲、列 = 出演者、歌った所にアイドル色の丸、
//   最後に人ごとの曲数)。
//
// 中身 (名義・いつぶり・オリメン・色・白地/黒地で読める文字色) は imas-core
// (`domain/setlist_share_image.rs`) が決める。ここは並べて描くだけ。
//
// ImageRenderer で焼く固定キャンバスなので、色は固定色、文字は固定 pt
// (アプリの文字サイズ倍率がかかると枠からあふれる。共有カードと同じ扱い)。
// =============================================================================

/// 画像の地の色 (白地が既定、黒地も選べる)。
enum SetlistShareTheme: String, CaseIterable, Identifiable {
    case light
    case dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .light: String(localized: L10n.Events.shareSetlistLight)
        case .dark: String(localized: L10n.Events.shareSetlistDark)
        }
    }

    var background: Color { self == .light ? ShareInk.offWhite : ShareInk.nearBlack }
    var ink: Color {
        self == .light
            ? Color(.sRGB, red: 0x14 / 255, green: 0x14 / 255, blue: 0x16 / 255)
            : Color(.sRGB, red: 0xF2 / 255, green: 0xF1 / 255, blue: 0xEE / 255)
    }
    var ink2: Color { ink.opacity(self == .light ? 0.74 : 0.68) }
    var ink3: Color { ink.opacity(self == .light ? 0.56 : 0.46) }
    var line: Color { ink.opacity(self == .light ? 0.10 : 0.09) }
    var zebra: Color { ink.opacity(0.035) }
    /// 差し色 (頭の罫線・初披露)。白地で 4.5:1 を満たす橙、黒地は明るい橙。
    var accent: Color {
        self == .light
            ? Color(.sRGB, red: 0xB9 / 255, green: 0x65 / 255, blue: 0x0A / 255)
            : Color(.sRGB, red: 0xF0 / 255, green: 0xA0 / 255, blue: 0x46 / 255)
    }
    /// 歌唱メンバー表の丸の縁 (白っぽい色の丸を白地で見失わないため)。
    var dotRing: Color { self == .light ? ink.opacity(0.28) : .clear }

    /// その地で文字に使う色 (コアが地ごとに読める濃さにしてある)。
    func text(_ color: ShareInkColor?) -> Color {
        guard let color else { return ink2 }
        return Color(hexString: self == .light ? color.onLight : color.onDark, default: ink2)
    }

    var colorScheme: ColorScheme { self == .light ? .light : .dark }
}

/// 共有画像の和文フォント。固定 pt (アプリの文字サイズに引きずられない)。
private func shareFont(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
    .system(size: size, weight: weight)
}

// MARK: - 横長 2 段組のセトリ

struct SetlistWideImage: View {
    let record: SetlistShareImageRecord
    let theme: SetlistShareTheme
    /// song_id → ジャケット。ImageRenderer は非同期ロードを待たないので、読み終えたものを渡す。
    let artworks: [String: UIImage]

    /// 画像の幅 (pt)。等倍で焼くので px も同じ。
    static let width: CGFloat = 1200
    /// 書き出す画像の縦の上限 (px)。曲が極端に多い公演でも描ける大きさに収める。
    static let maxPixelHeight: CGFloat = 8000

    private var columns: [[SetlistShareRow]] {
        let half = (record.rows.count + 1) / 2
        return [Array(record.rows.prefix(half)), Array(record.rows.dropFirst(half))]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Rectangle().fill(theme.accent).frame(height: 1).padding(.top, 18)
            HStack(alignment: .top, spacing: 48) {
                ForEach(Array(columns.enumerated()), id: \.offset) { _, rows in
                    VStack(spacing: 0) {
                        ForEach(Array(rows.enumerated()), id: \.element.itemId) { index, row in
                            if index > 0 { Rectangle().fill(theme.line).frame(height: 1) }
                            SetlistWideRow(row: row, theme: theme, artwork: artworks[row.songId])
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .top)
                }
            }
            .padding(.top, 4)
            footer.padding(.top, 20)
        }
        .padding(.horizontal, 44)
        .padding(.top, 38)
        .padding(.bottom, 28)
        .frame(width: Self.width, alignment: .topLeading)
        .background(theme.background)
        .environment(\.colorScheme, theme.colorScheme)
    }

    private var header: some View {
        HStack(alignment: .bottom, spacing: 32) {
            Text(record.title)
                .font(shareFont(24, weight: .bold))
                .foregroundStyle(theme.ink)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 0) {
                if let day = record.dayLabel {
                    Text(day).font(shareFont(18, weight: .bold)).foregroundStyle(theme.ink)
                }
                Text(record.dateVenue)
                    .font(shareFont(13).monospacedDigit())
                    .foregroundStyle(theme.ink2)
                    .lineLimit(1)
            }
        }
    }

    private var footer: some View {
        HStack {
            Spacer()
            Text("#アイドルライブDB")
                .font(shareFont(11, weight: .semibold))
                .foregroundStyle(theme.ink3)
        }
    }
}

/// セトリの 1 行: 曲順 / ジャケット 40pt 角 / 曲名と歌唱者 / 右端にいつぶりと何回目。
private struct SetlistWideRow: View {
    let row: SetlistShareRow
    let theme: SetlistShareTheme
    let artwork: UIImage?

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Text(row.numberLabel)
                .font(shareFont(12, weight: .bold).monospacedDigit())
                .foregroundStyle(theme.ink3)
                .frame(width: 22, alignment: .trailing)
                .frame(maxHeight: .infinity, alignment: .top)
                .padding(.top, 2)
            jacket
            VStack(alignment: .leading, spacing: 0) {
                titleLine
                singerLine
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            history
                .frame(width: 84, alignment: .trailing)
                .frame(maxHeight: .infinity, alignment: .top)
        }
        .padding(.vertical, 4)
        .fixedSize(horizontal: false, vertical: true)
    }

    /// ジャケット 40pt 角。ジャケットの無い曲は何も描かない (色の四角で埋めると、ジャケットがあるように見える)。
    /// 列が揃うよう、場所だけは空けておく。
    @ViewBuilder
    private var jacket: some View {
        let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
        if let artwork {
            Image(uiImage: artwork).resizable().scaledToFill()
                .frame(width: 40, height: 40)
                .clipShape(shape)
                .overlay(shape.strokeBorder(Color.black.opacity(0.10), lineWidth: 0.5))
        } else {
            Color.clear.frame(width: 40, height: 40)
        }
    }

    private var titleLine: some View {
        var text = Text(row.title).font(shareFont(15, weight: .bold)).foregroundStyle(theme.ink)
        if let note = row.titleNote {
            text = text + Text(" \(note)").font(shareFont(11)).foregroundStyle(theme.ink3)
        }
        return text.lineLimit(1).truncationMode(.tail)
    }

    private var singerLine: some View {
        var text = Text("")
        if let singerText = row.singerText {
            // ユニット名はユニットの色 (DB に色が無いうちは地の文字色)。
            text = Text(singerText).foregroundStyle(row.unitName != nil && row.unitColor != nil ? theme.text(row.unitColor) : theme.ink2)
        } else {
            for (index, singer) in row.singers.enumerated() {
                if index > 0 { text = text + Text("、").foregroundStyle(theme.ink2) }
                text = text + Text(singer.name).foregroundStyle(theme.text(singer.color))
            }
        }
        if let mark = row.lineupMark {
            text = text + Text("・\(mark)").foregroundStyle(theme.ink3)
        }
        return text
            .font(shareFont(11.5))
            .lineLimit(1)
            .truncationMode(.tail)
    }

    private var history: some View {
        VStack(alignment: .trailing, spacing: 0) {
            if let label = row.historyLabel {
                // リリイベでしか歌っていなかった曲は「初披露」の横に小さく灰色で添える (文言はコア)。
                (Text(label)
                    .font(shareFont(11.5, weight: row.isFirstPerformance || row.isLongGap ? .bold : .regular).monospacedDigit())
                    .foregroundStyle(row.isFirstPerformance ? theme.accent : (row.isLongGap ? theme.ink : theme.ink2))
                    + Text(row.historyNote ?? "")
                    .font(shareFont(9.5))
                    .foregroundStyle(theme.ink3))
                    .lineLimit(1)
                    .frame(height: 20)
            }
            if let ordinal = row.ordinalLabel {
                Text(ordinal)
                    .font(shareFont(11.5).monospacedDigit())
                    .foregroundStyle(theme.ink3)
                    .lineLimit(1)
                    .frame(height: 16)
            }
        }
        .minimumScaleFactor(0.8)
    }
}

// MARK: - 歌唱メンバー表

struct SetlistMatrixImage: View {
    let record: SetlistShareImageRecord
    let theme: SetlistShareTheme

    static let baseWidth: CGFloat = 540
    static let maxPixelHeight: CGFloat = 8000
    private static let songColumn: CGFloat = 176
    private static let memberColumn: CGFloat = 24
    private static let horizontalPadding: CGFloat = 28

    /// 出演者が多い公演は列が潰れないよう横に広げる。
    static func width(memberCount: Int) -> CGFloat {
        max(baseWidth, horizontalPadding * 2 + songColumn + CGFloat(memberCount) * memberColumn)
    }

    private var width: CGFloat { Self.width(memberCount: record.members.count) }
    private var memberWidth: CGFloat {
        guard !record.members.isEmpty else { return Self.memberColumn }
        return (width - Self.horizontalPadding * 2 - Self.songColumn) / CGFloat(record.members.count)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(record.title)
                .font(shareFont(18, weight: .bold))
                .foregroundStyle(theme.ink)
                .lineLimit(2)
            HStack(spacing: 14) {
                if let day = record.dayLabel {
                    Text(day).font(shareFont(13, weight: .bold)).foregroundStyle(theme.ink)
                }
                Text(record.dateVenue).font(shareFont(13).monospacedDigit()).foregroundStyle(theme.ink2).lineLimit(1)
            }
            .padding(.top, 8)
            table.padding(.top, 18)
            HStack {
                Spacer()
                Text("#アイドルライブDB").font(shareFont(10, weight: .semibold)).foregroundStyle(theme.ink3)
            }
            .padding(.top, 14)
        }
        .padding(.horizontal, Self.horizontalPadding)
        .padding(.top, 34)
        .padding(.bottom, 26)
        .frame(width: width, alignment: .topLeading)
        .background(theme.background)
        .environment(\.colorScheme, theme.colorScheme)
    }

    private var table: some View {
        VStack(spacing: 0) {
            headerRow
            Rectangle().fill(theme.line).frame(height: 1)
            ForEach(Array(record.rows.enumerated()), id: \.element.itemId) { index, row in
                songRow(row)
                    .background(index.isMultiple(of: 2) ? theme.zebra : .clear)
            }
            Rectangle().fill(theme.line).frame(height: 1)
            totalRow.padding(.top, 7)
        }
    }

    private var headerRow: some View {
        HStack(alignment: .bottom, spacing: 0) {
            Text(record.matrixSongHeading)
                .font(shareFont(11))
                .foregroundStyle(theme.ink3)
                .frame(width: Self.songColumn, alignment: .leading)
            ForEach(record.members, id: \.idolId) { member in
                VStack(spacing: 5) {
                    VerticalText(text: member.name, font: shareFont(10.5, weight: .bold))
                        .foregroundStyle(theme.text(member.color))
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(Color(hexString: member.color?.base, default: theme.ink3))
                        .frame(width: 12, height: 3)
                }
                .frame(width: memberWidth)
            }
        }
        .padding(.bottom, 6)
    }

    private func songRow(_ row: SetlistShareRow) -> some View {
        HStack(spacing: 0) {
            HStack(spacing: 8) {
                Text(row.numberLabel)
                    .font(shareFont(11.5, weight: .bold).monospacedDigit())
                    .foregroundStyle(theme.ink3)
                    .frame(width: 18, alignment: .trailing)
                Text(row.title)
                    .font(shareFont(11.5))
                    .foregroundStyle(theme.ink)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(width: Self.songColumn, alignment: .leading)
            ForEach(Array(row.memberMarks.enumerated()), id: \.offset) { _, mark in
                ZStack {
                    if let mark {
                        Circle()
                            .fill(Color(hexString: mark.isEmpty ? nil : mark, default: theme.ink3))
                            .overlay(Circle().strokeBorder(theme.dotRing, lineWidth: 0.75))
                            .frame(width: 8, height: 8)
                    }
                }
                .frame(width: memberWidth)
            }
        }
        .frame(height: 19)
    }

    private var totalRow: some View {
        HStack(spacing: 0) {
            Text(record.matrixTotalLabel)
                .font(shareFont(11))
                .foregroundStyle(theme.ink3)
                .frame(width: Self.songColumn, alignment: .leading)
            ForEach(record.members, id: \.idolId) { member in
                Text("\(member.songCount)")
                    .font(shareFont(11, weight: .bold).monospacedDigit())
                    .foregroundStyle(theme.ink2)
                    .frame(width: memberWidth)
            }
        }
    }
}

/// 縦書きの名前 (1 字ずつ縦に積む。長音は縦向きに回す)。
private struct VerticalText: View {
    let text: String
    let font: Font

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(text.enumerated()), id: \.offset) { _, char in
                let rotates = "ー〜～-—–‐(（)）「」[]【】…".contains(char)
                Text(String(char))
                    .font(font)
                    .rotationEffect(rotates ? .degrees(90) : .zero)
                    .frame(height: 12)
            }
        }
        .fixedSize()
    }
}

// MARK: - ジャケットの読み込み

/// セトリ全曲のジャケットを先に読んでおく (ImageRenderer は非同期ロードを待たない)。
/// 40pt 角にしか使わないので小さく縮めて持つ (全曲を 600px で持つと重い)。
@MainActor @Observable
final class SetlistShareArtworkLoader {
    private(set) var images: [String: UIImage] = [:]
    private(set) var isFinished = false

    func load(rows: [SetlistShareRow]) async {
        let targets = Dictionary(rows.compactMap { row in
            row.artworkUrl.flatMap { URL.safeHTTP(string: ShareCardArtwork.highResolution($0)) }.map { (row.songId, $0) }
        }, uniquingKeysWith: { first, _ in first })
        let loaded = await withTaskGroup(of: (String, UIImage?).self) { group in
            for (songId, url) in targets {
                group.addTask {
                    let request = ImageRequest(url: url, processors: [.resize(size: CGSize(width: 120, height: 120), unit: .pixels)])
                    do {
                        return (songId, try await ImagePipeline.shared.image(for: request))
                    } catch {
                        logger.error("setlist_share_artwork_failed: \(error.localizedDescription)")
                        return (songId, nil)
                    }
                }
            }
            var result: [String: UIImage] = [:]
            for await (songId, image) in group {
                if let image { result[songId] = image }
            }
            return result
        }
        // 途中で取り消されたら (名前の出し方を替えた等) 読み終えた扱いにしない。次の読み込みでやり直す。
        guard !Task.isCancelled else { return }
        images = loaded
        isFinished = true
    }
}
