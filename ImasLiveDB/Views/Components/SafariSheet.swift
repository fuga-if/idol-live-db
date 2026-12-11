import SafariServices
import SwiftUI

/// シートで開くページ (`sheet(item:)` 用)。
struct WebFallbackPage: Identifiable {
    let url: URL
    var id: URL { url }
}

/// アプリ内のブラウザ (SFSafariViewController)。自前のホストのページを開いても
/// Universal Links でアプリに戻されない (アプリと行き来し続けない) のでこちらを使う。
struct SafariSheet: UIViewControllerRepresentable {
    let url: URL
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let controller = SFSafariViewController(url: url)
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {
        context.coordinator.onFinish = { dismiss() }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onFinish: { dismiss() })
    }

    @MainActor
    final class Coordinator: NSObject, @preconcurrency SFSafariViewControllerDelegate {
        var onFinish: () -> Void

        init(onFinish: @escaping () -> Void) {
            self.onFinish = onFinish
        }

        /// 「完了」で閉じる (シートの中では自前で閉じないと何も起きない)。
        func safariViewControllerDidFinish(_ controller: SFSafariViewController) {
            onFinish()
        }
    }
}
