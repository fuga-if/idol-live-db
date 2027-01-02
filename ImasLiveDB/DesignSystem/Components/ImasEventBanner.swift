import ImageIO
import SwiftUI

// =============================================================================
// ライブのバナー (公式の横長の告知画像、1200×630)
//
// ImasEventBanner       バナー 1 枚。切らずに全体を出す (縦横比 1200:630 の枠に収める)。
// ImasEventBannerThumb  行の右端の小さいバナー (76 / 68)。
// ImasEventBannerCard   ライブ一覧をバナーで並べるときの 1 件。上にバナー (あれば)、下に題と期間。
// ImasEventBannerRow    みんなの投票の候補 1 件。左に小さくバナー、右に題と期間、下に順位と投票ボタン。
// ImasEventPickCard     ライブを選ぶ 1 件 (披露の投票・候補の公演)。左に小さくバナー、下に公演ごとの行。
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

/// 行の右端の小さいバナー (一覧 76・スケジュール 68)。縦横比 1200:630 のまま切らない。
///
/// 一覧を速く送っても引っかからないよう、縮めて読むのは裏で行い、読めたものを覚えておく。
/// 読み上げは行にまとめるので、これだけは読ませない。
struct ImasEventBannerThumb: View {
    let url: URL
    /// 幅。nil なら置かれた幅いっぱい (見た公演の 2 列のます)。
    let width: CGFloat?
    var cornerRadius: CGFloat = 5

    /// 縮めて読む大きさ (幅いっぱいのますは、2 列に割った幅の上限)。
    private var decodeWidth: CGFloat { width ?? 200 }

    @State private var image: UIImage?

    var body: some View {
        ZStack {
            DS.surface2
            if let image = image ?? ImasBannerThumbCache.cached(url, width: decodeWidth) {
                Image(uiImage: image).resizable().aspectRatio(contentMode: .fit)
            }
        }
        .aspectRatio(1200.0 / 630.0, contentMode: .fit)
        .frame(width: width)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .accessibilityHidden(true)
        .task(id: url) {
            guard ImasBannerThumbCache.cached(url, width: decodeWidth) == nil else { return }
            image = await ImasBannerThumbCache.load(url, width: decodeWidth)
        }
    }
}

/// 小さいバナーの置き場。大きい画像の置き場 (`ImasLocalImage`、64 枚) を一覧の行で溢れさせない。
@MainActor
enum ImasBannerThumbCache {
    private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 400
        return cache
    }()

    /// 取り直したバナーは別のファイル名とは限らないので、更新日時も鍵に入れる。
    private static func key(_ url: URL, _ width: CGFloat) -> NSString {
        let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?
            .contentModificationDate?.timeIntervalSince1970 ?? 0
        return "\(url.lastPathComponent)|\(modified)|\(Int(width))" as NSString
    }

    static func cached(_ url: URL, width: CGFloat) -> UIImage? {
        cache.object(forKey: key(url, width))
    }

    static func load(_ url: URL, width: CGFloat) async -> UIImage? {
        let pixels = Int((width * UIScreen.main.scale).rounded(.up))
        let image = await Task.detached(priority: .userInitiated) { () -> UIImage? in
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceThumbnailMaxPixelSize: pixels,
            ]
            return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary).map(UIImage.init(cgImage:))
        }.value
        if let image { cache.setObject(image, forKey: key(url, width)) }
        return image
    }
}

/// ライブ一覧をバナーで並べるときの 1 件。バナーの有無で形を変えない (無ければバナーの部分だけが無い)。
/// 行の余白・区切り線・地の色は、`List` の行の側 (呼び出し側) で決める。
struct ImasEventBannerCard: View {
    let title: String
    /// 無ければ、同じカードでバナーの部分だけがない形になる。
    let banner: URL?
    /// 期間 (無ければ出さない)。
    var period: String? = nil
    var brand: String? = nil
    var rainbow: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let banner {
                ImasEventBanner(url: banner, maxPointSize: 400)
                    .frame(maxWidth: .infinity)
            }
            HStack(alignment: .top, spacing: 0) {
                ImasLeadBar(brand: brand, rainbow: rainbow)
                    .padding(.vertical, 2)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.imasHeading(14.5, weight: .heavy))
                        .foregroundStyle(DS.ink)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    if let period {
                        Text(period)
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
        .clipShape(RoundedRectangle(cornerRadius: ImasQuiet.groupRadius, style: .continuous))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel([title, period].compactMap { $0 }.joined(separator: "、"))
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

/// まとまりの選び具合 (ライブの公演を全部・一部・選んでいない)。
enum ImasPickState {
    case off, partial, on

    init(picked: Int, total: Int) {
        self = picked == 0 ? .off : picked < total ? .partial : .on
    }
}

/// ライブを選ぶ 1 件。左に小さくバナー (無ければチケットの記号)、右に題・期間・補足 (「2公演 · 59曲」)。
///
/// - 用途: 披露の投票でライブから選ぶ一覧、お題の「候補の公演」、お題を作る画面の公演選び。
/// - 構成: [バナー][題 / 期間 / 補足][末尾]。`days` を渡すと下に公演ごとの行を足す。
/// - 使わない: 票数と順位のあるライブの候補 (`ImasEventBannerRow`)。
struct ImasEventPickCard: View {
    enum Trailing {
        /// 押すとセトリへ進む。
        case chevron
        /// まるごと選ぶ印。カードを押すと切り替わる。
        case check(ImasPickState)
        /// 候補から外す −。カードのほかの所は `onTap`。
        case remove(label: String, action: () -> Void)
    }

    /// 公演 1 つの行。
    struct Day: Identifiable {
        let id: String
        let label: String
        let date: String
        /// 曲数。
        let value: String
        let state: ImasPickState
        let action: () -> Void
    }

    let title: String
    let brandId: String?
    let banner: URL?
    var period: String? = nil
    let detail: String
    var trailing: Trailing = .chevron
    var days: [Day] = []
    let onTap: () -> Void

    private static var bannerWidth: CGFloat { 108 }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                Button(action: onTap) {
                    HStack(spacing: 12) {
                        slot
                        VStack(alignment: .leading, spacing: 3) {
                            Text(title)
                                .font(.imasHeading(14.5, weight: .heavy))
                                .foregroundStyle(DS.ink)
                                .lineLimit(3)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            if let period {
                                Text(period)
                                    .font(.imasScaled(11, weight: .medium)).monospacedDigit()
                                    .foregroundStyle(DS.ink2)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                            }
                            Text(detail)
                                .font(.imasScaled(11, weight: .bold)).monospacedDigit()
                                .foregroundStyle(DS.ink)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        mark
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel([title, period, detail].compactMap { $0 }.joined(separator: "、"))
                .accessibilityAddTraits(cardTraits)
                if case let .remove(label, action) = trailing {
                    ImasIconButton(systemImage: "minus.circle.fill", label: label, size: .small, style: .plain, action: action)
                }
            }
            .padding(12)
            ForEach(days) { day in
                ImasRowDivider(inset: 12)
                dayRow(day)
            }
        }
        .background(DS.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .listRowInsets(EdgeInsets(top: 4, leading: DS.Space.screen, bottom: 4, trailing: DS.Space.screen))
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
    }

    /// 何百本も並ぶので、バナーは裏で縮めて読む小さい方 (`ImasEventBannerThumb`) を使う。
    @ViewBuilder private var slot: some View {
        if let banner {
            ImasEventBannerThumb(url: banner, width: Self.bannerWidth, cornerRadius: 6)
        } else {
            ImasEventBannerSlot(banner: nil, brandId: brandId, cornerRadius: 6)
                .frame(width: Self.bannerWidth)
        }
    }

    @ViewBuilder private var mark: some View {
        switch trailing {
        case .chevron:
            Image(systemName: "chevron.right")
                .font(.imasScaled(12, weight: .semibold))
                .foregroundStyle(DS.ink3)
                .accessibilityHidden(true)
        case let .check(state):
            ImasSelectionMark(isSelected: state == .on, size: 22, isPartial: state == .partial)
        case .remove:
            EmptyView()
        }
    }

    private var cardTraits: AccessibilityTraits {
        if case .check(.on) = trailing { return [.isButton, .isSelected] }
        return .isButton
    }

    private func dayRow(_ day: Day) -> some View {
        Button(action: day.action) {
            HStack(spacing: 10) {
                Text(day.label).imasText(.rowLabel).lineLimit(1)
                Text(day.date).imasText(.meta).lineLimit(1)
                Spacer(minLength: 8)
                Text(day.value).imasText(.meta).lineLimit(1)
                ImasSelectionMark(isSelected: day.state == .on, size: 22, isPartial: day.state == .partial)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: DS.Size.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([day.label, day.date, day.value].filter { !$0.isEmpty }.joined(separator: "、"))
        .accessibilityAddTraits(day.state == .on ? [.isButton, .isSelected] : .isButton)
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
