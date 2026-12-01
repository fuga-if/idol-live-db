import CoreGraphics
import Foundation
import ImageIO
import UIKit

/// 投稿する絵を描き直す (写真から選んだ画像 → 送る JPEG 2 枚と見た目の指紋)。
///
/// - 描き直すことで位置情報などのメタデータを落とす (ImageIO で縮めた画素から JPEG を作り直す)。
/// - 大きさ・受け付けない絵・上限のバイト数と画質の段・指紋はコア (`fanartImagePlan` /
///   `fanartUploadLimits` / `fanartDhash`)。ここは OS の画像の部品で縮めて JPEG にするだけ。
enum FanartImagePrep {
    struct Prepared: Sendable {
        let image: Data
        let thumb: Data
        let dhash: String?
        let thumbWidth: Int
        let thumbHeight: Int
    }

    enum Failure: LocalizedError {
        case unreadable
        case rejected(String)
        case tooHeavy

        var errorDescription: String? {
            switch self {
            case .unreadable: "画像を読み込めませんでした。別の画像を選んでください。"
            case .rejected(let message): message
            case .tooHeavy: "画像が大きすぎて送れませんでした。別の画像を選んでください。"
            }
        }
    }

    /// 重いので呼び出し側で Task.detached などに載せる。
    static func prepare(_ data: Data) throws -> Prepared {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let rawW = props[kCGImagePropertyPixelWidth] as? Int,
              let rawH = props[kCGImagePropertyPixelHeight] as? Int else {
            throw Failure.unreadable
        }
        // 向き 5〜8 は縦横が入れ替わる (縮めるときに向きを焼き込むので、焼いた後の大きさで決める)。
        let orientation = props[kCGImagePropertyOrientation] as? UInt32 ?? 1
        let (w, h) = (5...8).contains(orientation) ? (rawH, rawW) : (rawW, rawH)
        let plan = fanartImagePlan(width: UInt32(w), height: UInt32(h))
        if let problem = plan.problem {
            throw Failure.rejected(fanartImageProblemMessage(problem: problem))
        }
        let limits = fanartUploadLimits()
        guard let full = downsample(source, maxPixel: Int(max(plan.fullWidth, plan.fullHeight))),
              let thumb = downsample(source, maxPixel: Int(max(plan.thumbWidth, plan.thumbHeight))) else {
            throw Failure.unreadable
        }
        guard let fullJPEG = jpeg(full, maxBytes: Int(limits.fullMaxBytes), qualities: limits.jpegQualities),
              let thumbJPEG = jpeg(thumb, maxBytes: Int(limits.thumbMaxBytes), qualities: limits.jpegQualities) else {
            throw Failure.tooHeavy
        }
        let gray = grayPixels(thumb, width: Int(limits.dhashWidth), height: Int(limits.dhashHeight))
        return Prepared(
            image: fullJPEG, thumb: thumbJPEG,
            dhash: gray.flatMap { fanartDhash(gray: $0) },
            thumbWidth: thumb.width, thumbHeight: thumb.height)
    }

    /// 向きを焼き込んで長辺 `maxPixel` に縮める (元より大きくはしない)。
    private static func downsample(_ source: CGImageSource, maxPixel: Int) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        // 色の空間を sRGB の 8 ビットに描き直す (HDR・広色域の写真もそのまま JPEG にできるように)。
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return image }
        ctx.setFillColor(UIColor.white.cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: image.width, height: image.height))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return ctx.makeImage() ?? image
    }

    /// 画質を段ごとに下げ、上限に収まった最初の JPEG。
    private static func jpeg(_ image: CGImage, maxBytes: Int, qualities: [Float]) -> Data? {
        let ui = UIImage(cgImage: image)
        for q in qualities {
            if let data = ui.jpegData(compressionQuality: CGFloat(q)), data.count <= maxBytes { return data }
        }
        return nil
    }

    /// 縮小画像を width × height の灰色に縮めた画素 (行ごと・左から)。
    private static func grayPixels(_ image: CGImage, width: Int, height: Int) -> Data? {
        let bytesPerRow = 16
        var buffer = [UInt8](repeating: 0, count: bytesPerRow * height)
        let drawn: Bool = buffer.withUnsafeMutableBytes { raw in
            guard let ctx = CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: bytesPerRow, space: CGColorSpaceCreateDeviceGray(),
                                      bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            ctx.interpolationQuality = .high
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        var out = Data(capacity: width * height)
        for y in 0..<height { out.append(contentsOf: buffer[(y * bytesPerRow)..<(y * bytesPerRow + width)]) }
        return out
    }
}
