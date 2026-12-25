import SwiftUI
import UIKit

/// この版のままでは開けないときの全画面 (`MinimumVersionGate`)。
///
/// **閉じられない。** ここに来るのは「古い版のまま動かすと共有のデータを壊す」ときだけで、
/// 閉じられると意味が無い。見た目は DB を開けなかったときの画面 (`DatabaseRecoveryView`)
/// と同じ起動画面の地に、DS の空の状態を置く。端末のデータは消えないことを必ず添える
/// (更新を「やり直し」と思って、消すのを恐れて止まらないように)。
struct ForceUpdateView: View {
    /// アイドルライブDB の App Store ページ。国を書かず、開いた人の国のストアで出す。
    private static let storeURL = URL(string: "https://apps.apple.com/app/id6763342297")!

    var body: some View {
        // 文字を大きくしている人でも読み切れるようにスクロールさせ、短いときは縦の中央に置く。
        GeometryReader { proxy in
            ScrollView {
                ImasEmptyState(
                    systemImage: "arrow.down.app",
                    title: String(localized: L10n.AppShell.forceUpdateTitle),
                    message: String(localized: L10n.AppShell.forceUpdateMessage),
                    actionTitle: String(localized: L10n.AppShell.forceUpdateOpenStore),
                    action: { UIApplication.shared.open(Self.storeURL) }
                )
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
        }
        .background(Color("LaunchBackground").ignoresSafeArea())
    }
}

#Preview {
    ForceUpdateView()
}
