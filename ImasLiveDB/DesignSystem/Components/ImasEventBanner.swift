import SwiftUI

// =============================================================================
// ライブのバナー (公式の横長の告知画像、1200×630)
//
// ImasEventBanner       バナー 1 枚。切らずに全体を出す (縦横比 1200:630 の枠に収める)。
// ImasEventBannerCard   ライブ一覧をバナーで並べるときの 1 件。上にバナー、下に題と期間。
//                       バナーの無いライブは、いつもの半券の行 (ImasEventRow) で出す。
// ImasEventBannerRow    みんなの投票の候補 1 件。左に小さくバナー、右に題と期間、下に順位と投票ボタン。
// ImasEventBannerPodium みんなの投票の結果の 1〜3 位。バナーの無いライブは同じ大きさの地に記号。
//
// 画像は利用者が取り込んだ端末内のファイル (EventBannerService)。アプリには同梱しない。
// =============================================================================

/// バナー 1 枚。枠は 1200:630 で、画像は切らずに収める (比率の違う画像は上下か左右に地が出る)。
struct ImasEventBanner: View {
    let url: URL
    /// 画面上の長辺の目安 (pt)。縮めて覚える大きさに使う。
    var maxPointSize: CGFloat = 640
    var cornerRadius: CGFloat = 0

    var body: some View {
        ZStack {
            DS.surface2
            if let image = ImasLocalImage.image(at: url, maxPointSize: maxPointSize) {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            }
        }
        .aspectRatio(1200.0 / 630.0, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .accessibilityLabel(String(localized: L10n.Design.eventBannerA11y))
    }
}

/// ライブ一覧をバナーで並べるときの 1 件。
/// 行の余白・区切り線・地の色は、`List` の行の側 (呼び出し側) で決める。
struct ImasEventBannerCard: View {
    let event: Event
    let banner: URL
    /// 初日 (`yyyy-MM-dd`)。
    var date: String? = nil
    /// 期間 (一覧の行の副題と同じ)。
    var subtitle: String? = nil
    var rainbow: Bool = false

    /// 題の下の 1 行。期間があれば期間、無ければ初日。
    private var metaLine: String? {
        subtitle ?? date?.replacingOccurrences(of: "-", with: ".")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ImasEventBanner(url: banner)
                .frame(maxWidth: .infinity)
            HStack(alignment: .top, spacing: 0) {
                ImasLeadBar(brand: BrandColors.hex(for: event.brandId), rainbow: rainbow)
                    .padding(.vertical, 2)
                VStack(alignment: .leading, spacing: 3) {
                    Text(eventDisplayName(event.name))
                        .font(.imasHeading(14.5, weight: .heavy))
                        .foregroundStyle(DS.ink)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    if let meta = metaLine {
                        Text(meta)
                            .font(.imasMono(11, weight: .medium))
                            .foregroundStyle(DS.ink2)
                            .lineLimit(1)
                    }
                }
                .padding(.leading, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            // 色の縦線は高さをあるだけ取るので、題と日付の高さで止める。
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
        .background(DS.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel([eventDisplayName(event.name), metaLine].compactMap { $0 }.joined(separator: "、"))
    }
}

/// バナーを全画面で見る。暗い地に画面いっぱいで収め、2 本指か 2 回押しで拡大できる。「閉じる」で戻る。
struct ImasEventBannerViewer: View {
    let url: URL
    let onClose: () -> Void

    @State private var scale: CGFloat = 1
    @GestureState private var pinch: CGFloat = 1

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            if let image = ImasLocalImage.image(at: url, maxPointSize: 1400) {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .scaleEffect(min(max(scale * pinch, 1), 4))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .gesture(
                        MagnifyGesture()
                            .updating($pinch) { value, state, _ in state = value.magnification }
                            .onEnded { value in scale = min(max(scale * value.magnification, 1), 4) }
                    )
                    .onTapGesture(count: 2) { withAnimation(.snappy) { scale = scale > 1 ? 1 : 2 } }
                    .accessibilityLabel(String(localized: L10n.Design.eventBannerA11y))
            }
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.imasScaled(15, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: 36, height: 36)
                    .background(Color.white.opacity(0.18), in: Circle())
            }
            .buttonStyle(.plain)
            .padding(16)
            .accessibilityLabel(String(localized: L10n.Common.actionClose))
        }
        .statusBarHidden()
    }
}

// MARK: - 投票の行と表彰台

/// バナーの枠。取り込んであればバナー、無ければ同じ大きさの地にチケットの記号。
/// バナーのあるライブと無いライブを並べても、行の頭がそろう。
struct ImasEventBannerSlot: View {
    let banner: URL?
    let brandId: String?
    var cornerRadius: CGFloat = 0

    /// 高さから幅を決める (一覧の行の先頭に、ほかの行の絵と同じ高さで置くとき)。
    static func width(forHeight height: CGFloat) -> CGFloat { height * 1200 / 630 }

    var body: some View {
        if let banner {
            ImasEventBanner(url: banner, cornerRadius: cornerRadius)
        } else {
            DS.surface2
                .aspectRatio(1200.0 / 630.0, contentMode: .fit)
                .overlay {
                    ImasIconTile(systemImage: "ticket", size: .s44, tone: .themed, seed: nil, brand: BrandColors.hex(for: brandId))
                }
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .accessibilityHidden(true)
        }
    }
}

/// ライブ 1 件の行で、左に小さくバナーを置く形 (みんなの投票の候補)。`detail` は下段 (順位・票数・投票ボタン)。
struct ImasEventBannerRow<Detail: View>: View {
    let event: Event
    let banner: URL?
    /// 期間。
    var subtitle: String? = nil
    @ViewBuilder var detail: Detail

    private static var bannerWidth: CGFloat { 128 }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 12) {
                ImasEventBannerSlot(banner: banner, brandId: event.brandId, cornerRadius: 6)
                    .frame(width: Self.bannerWidth)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(eventDisplayName(event.name))
                        .font(.imasHeading(14.5, weight: .heavy))
                        .foregroundStyle(DS.ink)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                    if let subtitle {
                        Text(subtitle)
                            .font(.imasScaled(11, weight: .medium)).monospacedDigit()
                            .foregroundStyle(DS.ink2)
                            .lineLimit(2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            detail
        }
        .padding(12)
        .background(DS.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .listRowInsets(EdgeInsets(top: 4, leading: DS.Space.screen, bottom: 4, trailing: DS.Space.screen))
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
    }
}

/// ライブの表彰台 (先頭が 1 位)。1 位を幅いっぱい、2・3 位をその下に半分ずつ置く。
struct ImasEventBannerPodium: View {
    struct Entry: Identifiable {
        let id: String
        let rank: Int
        let title: String
        let subtitle: String
        let brandId: String?
        let banner: URL?
        let action: () -> Void
    }

    let entries: [Entry]

    var body: some View {
        VStack(spacing: DS.Space.gap) {
            if let first = entries.first { card(first, large: true) }
            let rest = Array(entries.dropFirst().prefix(2))
            if !rest.isEmpty {
                HStack(alignment: .top, spacing: DS.Space.gap) {
                    ForEach(rest) { card($0, large: false) }
                    if rest.count == 1 { Color.clear.frame(maxWidth: .infinity, maxHeight: 0) }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        // 縦の余りを取り合うと、バナーが縮んで上の掲示板が伸びる。
        .fixedSize(horizontal: false, vertical: true)
    }

    private func card(_ entry: Entry, large: Bool) -> some View {
        Button(action: entry.action) {
            VStack(spacing: 0) {
                ImasEventBannerSlot(banner: entry.banner, brandId: entry.brandId)
                HStack(alignment: .top, spacing: 10) {
                    Text("\(entry.rank)")
                        .font(large ? ImasNumeralSize.large.font : ImasNumeralSize.medium.font)
                        .foregroundStyle(entry.rank == 1 ? DS.ink : DS.ink2)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.title)
                            .font(large ? ImasTextRole.rowTitle.font : ImasTextRole.rowSubtitle.font)
                            .foregroundStyle(DS.ink)
                            .multilineTextAlignment(.leading)
                            .lineLimit(large ? 2 : 3)
                        Text(entry.subtitle).imasText(.meta).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(large ? 14 : 10)
            }
            // 2・3 位は題の行数が違っても同じ高さにそろえる。
            .frame(maxWidth: .infinity, maxHeight: large ? nil : .infinity, alignment: .top)
            .background(DS.surface)
            .clipShape(RoundedRectangle(cornerRadius: DS.rCard, style: .continuous))
            .imasSurfaceEdge(cornerRadius: DS.rCard)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: L10n.Design.podiumA11y(rank: entry.rank, title: entry.title)))
        .accessibilityValue(entry.subtitle)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, entry.action)
    }
}
