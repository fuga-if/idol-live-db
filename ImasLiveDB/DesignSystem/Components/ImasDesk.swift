import NukeUI
import SwiftUI

// =============================================================================
// Pデスク (プロデュースタブ) の部品
//
// 日ごとの見出し (`ImasDeskDayHeader`) の下に、面 1 枚 (`ImasCardList`) で行 (`ImasDeskRow`) を
// 新しい順に並べる。行は 頭 (40) + 種類の行 (短い色の棒 + 11pt 灰) + 題 (15pt 太字) + 詳細 (13pt 灰)。
// 色は種類の行の棒と頭の記号だけに出す (地は敷かない)。光・ぼかし・グラデーションは無し。
// =============================================================================

/// Pデスクの 1 行。押すと `action` (行き先は呼び手が決める)。
struct ImasDeskRow<Leading: View>: View {
    let kicker: String
    /// 種類の行の棒の色 (ブランド・実体の色)。無ければ墨。
    var accentHex: String?
    let title: String
    var detail: String?
    /// 上に区切り線を引くか (面の中の 2 行目から)。
    var showsDivider: Bool = false
    /// 未読 (行頭に小さな墨の点)。既読の行は地を一段沈め (`DS.sunk`)、文字も一段薄くする (墨→灰、灰→薄灰)。
    var isUnread: Bool = false
    let action: () -> Void
    @ViewBuilder let leading: () -> Leading

    static var leadingSize: CGFloat { 40 }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                if showsDivider { ImasRowDivider(inset: DS.Space.rowH + Self.leadingSize + 12) }
                HStack(alignment: .top, spacing: 12) {
                    leading()
                        .frame(width: Self.leadingSize, height: Self.leadingSize)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Rectangle()
                                .fill(accentHex.map { Color(hexString: $0, default: DS.ink) } ?? DS.ink)
                                .frame(width: 3, height: 10)
                                .accessibilityHidden(true)
                            Text(kicker).imasText(.meta, color: isUnread ? DS.ink2 : DS.ink3).lineLimit(1)
                        }
                        Text(title)
                            .font(.imasScaled(15, weight: .bold))
                            .foregroundStyle(isUnread ? DS.ink : DS.ink2)
                            .lineLimit(3)
                            .multilineTextAlignment(.leading)
                        if let detail, !detail.isEmpty {
                            Text(detail).imasText(.rowSubtitle, color: isUnread ? DS.ink2 : DS.ink3).lineLimit(2).multilineTextAlignment(.leading)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, DS.Space.rowH)
                .overlay(alignment: .topLeading) {
                    if isUnread {
                        Circle().fill(DS.ink).frame(width: 6, height: 6)
                            .padding(.leading, 5).padding(.top, 28)
                            .accessibilityHidden(true)
                    }
                }
                .padding(.vertical, 12)
            }
            // 地は角の無い四角で敷く。`.background(色)` だけだと iOS 26 は入れ物 (面) の角丸の形で塗り、
            // 既読の行が 1 行ずつ角丸の札に見えた (2026-12-13)。
            .background { Rectangle().fill(isUnread ? Color.clear : DS.sunk) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.imasRow)
        .accessibilityElement(children: .combine)
        .accessibilityValue(isUnread ? String(localized: L10n.Design.unreadA11y) : "")
    }
}

/// Pデスクの動画の行。16:9 のサムネを左に大きめに、右に 種類の行 (チャンネル・何時間前)・題 (2 行まで)。
/// 再生の記号や影は重ねない (押せば YouTube が開くのは行全体で分かる)。
struct ImasDeskVideoRow: View {
    let kicker: String
    let title: String
    let thumbnailURL: URL?
    var showsDivider: Bool = false
    var isUnread: Bool = false
    let action: () -> Void

    static var thumbWidth: CGFloat { 128 }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                if showsDivider { ImasRowDivider(inset: DS.Space.rowH + Self.thumbWidth + 12) }
                HStack(alignment: .top, spacing: 12) {
                    LazyImage(url: thumbnailURL) { state in
                        if let image = state.image {
                            image.resizable().aspectRatio(contentMode: .fill)
                        } else {
                            Rectangle().fill(DS.surface2)
                        }
                    }
                    .frame(width: Self.thumbWidth, height: Self.thumbWidth * 9 / 16)
                    .clipShape(RoundedRectangle(cornerRadius: DS.rXS, style: .continuous))
                    .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(kicker).imasText(.meta, color: isUnread ? DS.ink2 : DS.ink3).lineLimit(2)
                        Text(title)
                            .font(.imasScaled(15, weight: .bold))
                            .foregroundStyle(isUnread ? DS.ink : DS.ink2)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, DS.Space.rowH)
                .overlay(alignment: .topLeading) {
                    if isUnread {
                        Circle().fill(DS.ink).frame(width: 6, height: 6)
                            .padding(.leading, 5).padding(.top, 30)
                            .accessibilityHidden(true)
                    }
                }
                .padding(.vertical, 12)
            }
            // 地は角の無い四角で敷く。`.background(色)` だけだと iOS 26 は入れ物 (面) の角丸の形で塗り、
            // 既読の行が 1 行ずつ角丸の札に見えた (2026-12-13)。
            .background { Rectangle().fill(isUnread ? Color.clear : DS.sunk) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.imasRow)
        .accessibilityElement(children: .combine)
        .accessibilityValue(isUnread ? String(localized: L10n.Design.unreadA11y) : "")
    }
}

/// 既読の区切り (前に Pデスクを見たときより古い最初の行の上)。文字は置かず、墨の細い線 1 本だけ。
/// 線より下が読んだもの、と行の沈んだ地と薄い文字で伝える。読み上げだけ「ここから既読」。
struct ImasReadMarker: View {
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        Rectangle().fill(DS.ink3).frame(height: 1 / displayScale)
            .padding(.horizontal, DS.Space.rowH)
            .padding(.vertical, 6)
            .accessibilityElement()
            .accessibilityLabel(String(localized: L10n.Design.readDividerA11y))
    }
}

/// 公式ニュースの札 (墨の四角に NEWS)。
struct ImasNewsPlate: View {
    var size: CGFloat = 40

    var body: some View {
        Text("NEWS")
            .font(.imasScaled(10, weight: .bold))
            .tracking(0.4)
            .foregroundStyle(DS.bg)
            .frame(width: size, height: size)
            .background(DS.ink, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// 日ごとの見出し (`今日 12/3` / `12月1日 (月)`)。
struct ImasDeskDayHeader: View {
    let title: String
    let sub: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title).font(.imasHeading(18, weight: .bold)).foregroundStyle(DS.ink)
            Text(sub).imasText(.meta, color: DS.ink2)
        }
        .padding(.horizontal, 4)
        .padding(.top, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Pデスクのブランドの絞り込みの見出し (絞りの記号・選んでいるブランドの色の棒と短い名前)。
/// 押すと選ぶメニューは画面側 (`Menu` の label に置く)。何も選んでいなければ「すべてのブランド」。
struct ImasDeskBrandFilterLabel: View {
    struct Brand: Identifiable {
        let id: String
        let label: String
        let hex: String?
    }

    let brands: [Brand]

    var body: some View {
        HStack(spacing: DS.sp4) {
            Image(systemName: "line.3.horizontal.decrease").font(.imasScaled(13, weight: .semibold)).foregroundStyle(DS.ink2)
            if brands.isEmpty {
                Text(String(localized: L10n.Design.allBrands)).imasText(.meta, color: DS.ink2)
            } else {
                ForEach(brands) { b in
                    HStack(spacing: DS.sp2) {
                        Rectangle().fill(Color(hexString: b.hex, default: DS.ink)).frame(width: 3, height: 11)
                        Text(b.label).imasText(.meta, color: DS.ink)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .lineLimit(1)
        .padding(.horizontal, DS.sp2)
        .contentShape(Rectangle())
    }
}
