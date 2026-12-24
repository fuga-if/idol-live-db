import ImageIO
import SwiftUI

// =============================================================================
// ライブのバナー (公式の横長の告知画像、1200×630)
//
// ImasEventBanner      バナー 1 枚。切らずに全体を出す (縦横比 1200:630 の枠に収める)。
// ImasEventBannerThumb 行の右端の小さいバナー (76 / 68)。
// ImasEventBannerCard  ライブ一覧をバナーで並べるときの 1 件。上にバナー、下はいつもの行 (ImasStubRow)。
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
        .accessibilityLabel("ライブのバナー")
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

/// ライブ一覧をバナーで並べるときの 1 件。離したカードで、上にバナー、下は小さい行とまったく同じ並び。
/// バナーの無いライブは、同じカードでバナーの部分だけがない形。
struct ImasEventBannerCard<Row: View>: View {
    let banner: URL?
    @ViewBuilder var row: Row

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let banner {
                ImasEventBanner(url: banner, maxPointSize: 400).accessibilityHidden(true)
            }
            row
        }
        .background(DS.surface)
        .clipShape(RoundedRectangle(cornerRadius: ImasQuiet.groupRadius, style: .continuous))
        .contentShape(Rectangle())
        .padding(.horizontal, ImasQuiet.groupInset)
        .listRowInsets(EdgeInsets(top: 5, leading: 0, bottom: 5, trailing: 0))
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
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
                    .accessibilityLabel("ライブのバナー")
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
            .accessibilityLabel("閉じる")
        }
        .statusBarHidden()
    }
}
