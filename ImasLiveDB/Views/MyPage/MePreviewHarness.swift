#if DEBUG
import SwiftUI
import UIKit

/// 右上の自分のアイコンと「自分」の画面をサンプルのアカウントで撮る DEBUG 専用 (本番 API には触らない)。
///
///     SIMCTL_CHILD_SCREENSHOT_MODE=1 SIMCTL_CHILD_INITIAL_TAB=produce SIMCTL_CHILD_ME_PREVIEW=photo \
///     xcrun simctl launch <udid> com.fugaif.ImasLiveDB
///
/// mode: signedIn (写真なし = 頭文字) / photo (写真あり) / crop (切り抜く画面)
enum MePreviewHarness {
    enum Mode: String {
        case signedIn, photo, crop
        /// 「自分」の画面・プロフィールを編集 を直に開く (写真あり)。
        case me, edit
    }

    static var envMode: Mode? {
        ProcessInfo.processInfo.environment["ME_PREVIEW"].flatMap(Mode.init(rawValue:))
    }

    static var isActive: Bool { envMode != nil }

    /// サンプルのアカウントで入っている状態にする (Keychain には書かない)。
    @MainActor
    static func applyIfNeeded() {
        guard let mode = envMode else { return }
        let auth = AuthService.shared
        auth.isSignedIn = true
        auth.userName = "しおりP"
        auth.writerHandle = "shiori_p"
        auth.avatarURL = (mode == .photo || mode == .me || mode == .edit) ? sampleImageURL() : nil
    }

    /// 写真の代わりの絵 (ファイルに書いて URL で渡す。アイコンは URL から読む)。
    static func sampleImageURL() -> URL? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("me_preview_avatar.jpg")
        guard let data = sampleImage().jpegData(compressionQuality: 0.9) else { return nil }
        try? data.write(to: url)
        return url
    }

    /// 見本の絵 (写真の代わり。画面の色ではないので DS の色は使わない)。
    static func sampleImage() -> UIImage {
        let size = CGSize(width: 900, height: 1200)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            UIColor(hue: 0.11, saturation: 0.2, brightness: 0.93, alpha: 1).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            UIColor(hue: 0.97, saturation: 0.7, brightness: 0.85, alpha: 1).setFill()
            ctx.cgContext.fillEllipse(in: CGRect(x: 220, y: 330, width: 460, height: 460))
            UIColor(hue: 0.72, saturation: 0.35, brightness: 0.22, alpha: 1).setFill()
            ctx.fill(CGRect(x: 0, y: 900, width: 900, height: 300))
            UIColor(hue: 0.13, saturation: 0.75, brightness: 0.98, alpha: 1).setFill()
            ctx.cgContext.fillEllipse(in: CGRect(x: 640, y: 120, width: 140, height: 140))
        }
    }

    /// 切り抜く画面。
    struct CropScreen: View {
        var body: some View {
            NavigationStack {
                if let img = sampleImage().cgImage {
                    ImasAvatarCropper(image: img, hint: userAvatarTexts().cropHint,
                                      guideline: userAvatarTexts().guideline, onCancel: {}, onDone: { _ in })
                        .navigationTitle(userAvatarTexts().cropTitle)
                        .navigationBarTitleDisplayMode(.inline)
                }
            }
        }
    }
}
#endif
