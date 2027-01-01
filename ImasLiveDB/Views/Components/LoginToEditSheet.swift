import SwiftUI

/// 未ログインユーザーが編集 / 新規作成導線を押した時に出すログイン誘導 sheet。
///
/// 確定モデルでは「ログイン済み全ユーザーがオープン編集可能」。未ログインでも導線は見えるが、
/// 押下時にここへ誘導する。ログイン完了 (`AuthService.shared.isSignedIn` が true) を監視して
/// 自動で dismiss し、呼び出し側が保持していた編集対象を再 present できるようにする。
struct LoginToEditSheet: View {
    /// ログイン完了時に呼ばれる。呼び出し側はここで元の編集対象を再 present する。
    var onSignedIn: () -> Void = {}

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ImasFormPage {
                ImasSetupHeader(
                    systemImage: "square.and.pencil",
                    title: String(localized: L10n.Components.loginToEditTitle),
                    message: String(localized: L10n.Components.loginToEditMessage)
                )

                // 手順ではなく特徴の列挙なので、番号 (ImasStepList) でなく記号の箇条書きにする。
                ImasPointList(points: [
                    .init("bolt.fill", String(localized: L10n.Components.loginToEditInstant)),
                    .init("clock.arrow.circlepath", String(localized: L10n.Components.loginToEditHistory)),
                    .init("eye", String(localized: L10n.Components.loginToEditViewFree)),
                ])

                AppleSignInButton()
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .trackScreen("login_sheet")
            .imasSheetToolbar(.read(onClose: { dismiss() }))
            // ログイン完了を監視。サインインすると即 dismiss → 呼び出し側が編集対象を再 present。
            .onChange(of: AuthService.shared.isSignedIn) { _, signedIn in
                if signedIn {
                    onSignedIn()
                    dismiss()
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
