import Foundation
import ImageIO
import UIKit

/// 自分のプロフィール画像の上げ下ろし (`imas-live-api/src/routes/avatars.ts`)。
/// 切り抜きの計算・大きさ・断られたときの言い方はコア (`user_avatar.rs`)。ここは画像の加工と通信だけ。
@MainActor
enum UserAvatarService {
    struct Failure: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    /// 選んだ写真を、切り抜く画面に出す画像にする (向きを焼き込み、長辺 2048px まで)。
    nonisolated static func loadForCropping(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 2048,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    /// 切り抜いた正方形を一辺 `userAvatarEdge()` の JPEG にする (元の付帯情報は持ち越さない)。
    nonisolated static func squareJPEG(_ image: CGImage, crop: UserAvatarCropRect) -> Data? {
        let rect = CGRect(x: crop.x, y: crop.y, width: crop.side, height: crop.side).integral
        guard let cropped = image.cropping(to: rect) else { return nil }
        let edge = CGFloat(userAvatarEdge())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let out = UIGraphicsImageRenderer(size: CGSize(width: edge, height: edge), format: format).image { _ in
            UIImage(cgImage: cropped).draw(in: CGRect(x: 0, y: 0, width: edge, height: edge))
        }
        return out.jpegData(compressionQuality: userAvatarJpegQuality())
    }

    /// 上げる。返った URL を AuthService に写す。
    static func upload(_ jpeg: Data) async throws {
        struct R: Decodable { let avatarUrl: String? }
        #if DEBUG
        if MePreviewHarness.isActive {
            try? await Task.sleep(for: .milliseconds(400))
            return
        }
        #endif
        do {
            let data = try await APIClient.shared.uploadKeepingRejection(
                "PUT", path: "/me/avatar", data: jpeg, contentType: "image/jpeg")
            let r = try JSONDecoder().decode(R.self, from: data)
            AuthService.shared.adoptAvatarURL(r.avatarUrl)
        } catch let r as APIRejection {
            throw Failure(message: userAvatarRejectionMessage(status: UInt16(clamping: r.status), responseJson: r.body))
        } catch APIClientError.notAuthorized {
            throw Failure(message: userAvatarRejectionMessage(status: 401, responseJson: ""))
        } catch {
            throw Failure(message: userAvatarRejectionMessage(status: 0, responseJson: ""))
        }
    }

    /// 外す。上げた画像を外すと Google の写真 (あれば) に、Google の写真を外すと頭文字に戻る (サーバが決める)。
    static func remove() async throws {
        struct R: Decodable { let avatarUrl: String? }
        #if DEBUG
        if MePreviewHarness.isActive {
            AuthService.shared.adoptAvatarURL(nil)
            return
        }
        #endif
        do {
            let data = try await APIClient.shared.requestKeepingRejection(
                "DELETE", path: "/me/avatar", queryItems: nil, jsonBody: nil, authorized: true)
            AuthService.shared.adoptAvatarURL((try? JSONDecoder().decode(R.self, from: data))?.avatarUrl)
        } catch let r as APIRejection {
            throw Failure(message: userAvatarRejectionMessage(status: UInt16(clamping: r.status), responseJson: r.body))
        } catch APIClientError.notAuthorized {
            throw Failure(message: userAvatarRejectionMessage(status: 401, responseJson: ""))
        } catch {
            throw Failure(message: userAvatarRejectionMessage(status: 0, responseJson: ""))
        }
    }
}
