import SwiftUI

// =============================================================================
// ライブのバナー (公式の横長の告知画像、1200×630)
//
// ImasEventBanner      バナー 1 枚。切らずに全体を出す (縦横比 1200:630 の枠に収める)。
// ImasEventBannerCard  ライブ一覧をバナーで並べるときの 1 件。上にバナー、下に題と期間。
//                      バナーの無いライブは、いつもの半券の行 (ImasEventRow) で出す。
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
