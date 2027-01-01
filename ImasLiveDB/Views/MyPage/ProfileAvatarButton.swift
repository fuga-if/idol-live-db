import PhotosUI
import SwiftUI

/// 自分のプロフィール画像。押すと「画像を選ぶ」「画像を外す」。選んだ写真は丸に収めて切り抜いてから上げる。
/// 「自分」の画面の頭と「プロフィールを編集」の両方で同じものを使う。
struct ProfileAvatarButton: View {
    var size: CGFloat = 80

    private static var texts: UserAvatarTexts { textsByLanguage.value }
    private static let textsByLanguage = PerLanguage { userAvatarTexts() }
    @State private var showPicker = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var crop: AvatarCropTarget?
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var showRemoveConfirm = false
    private var auth: AuthService { AuthService.shared }

    var body: some View {
        Menu {
            Button {
                AppAnalytics.tap("my_page.avatar_choose")
                showPicker = true
            } label: {
                Label(Self.texts.choose, systemImage: "photo")
            }
            if auth.avatarURL != nil {
                Button(role: .destructive) {
                    AppAnalytics.tap("my_page.avatar_remove")
                    showRemoveConfirm = true
                } label: {
                    Label(Self.texts.remove, systemImage: "trash")
                }
            }
        } label: {
            ImasMeAvatar(monogram: auth.avatarMonogram, imageURL: auth.avatarURL, size: size)
                .overlay(alignment: .bottomTrailing) {
                    ImasIconBadge(systemImage: "camera.fill").offset(x: 2, y: 2)
                }
                .overlay {
                    if isSaving { ImasInlineSpinner() }
                }
        }
        .disabled(isSaving)
        .accessibilityLabel(String(localized: L10n.Mypage.profileChangeImageA11y))
        .photosPicker(isPresented: $showPicker, selection: $pickerItem, matching: .images)
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            pickerItem = nil
            Task { await openCropper(item) }
        }
        .sheet(item: $crop) { target in
            NavigationStack {
                ImasAvatarCropper(
                    image: target.image,
                    hint: Self.texts.cropHint,
                    guideline: Self.texts.guideline,
                    isSubmitting: isSaving,
                    onCancel: { crop = nil },
                    onDone: { rect in Task { await save(target.image, crop: rect) } }
                )
                .navigationTitle(Self.texts.cropTitle)
                .navigationBarTitleDisplayMode(.inline)
            }
            .interactiveDismissDisabled(isSaving)
        }
        .imasConfirmDestructive(
            userAvatarRemoveConfirm(currentUrl: auth.avatarURL?.absoluteString ?? ""),
            isPresented: $showRemoveConfirm,
            actionTitle: Self.texts.remove
        ) {
            Task { await remove() }
        }
        .imasErrorAlert(Self.texts.failedTitle, message: $errorMessage)
    }

    private func openCropper(_ item: PhotosPickerItem) async {
        guard let data = try? await item.loadTransferable(type: Data.self),
              let image = await Task.detached(priority: .userInitiated, operation: {
                  UserAvatarService.loadForCropping(data)
              }).value
        else {
            errorMessage = userAvatarRejectionMessage(status: 400, responseJson: "")
            return
        }
        crop = AvatarCropTarget(image: image)
    }

    private func save(_ image: CGImage, crop rect: UserAvatarCropRect) async {
        guard !isSaving else { return }
        isSaving = true
        defer { isSaving = false }
        guard let jpeg = await Task.detached(priority: .userInitiated, operation: {
            UserAvatarService.squareJPEG(image, crop: rect)
        }).value else {
            errorMessage = userAvatarRejectionMessage(status: 400, responseJson: "")
            return
        }
        do {
            try await UserAvatarService.upload(jpeg)
            crop = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func remove() async {
        isSaving = true
        defer { isSaving = false }
        do {
            try await UserAvatarService.remove()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// 切り抜く画面に渡す写真 (`.sheet(item:)` 用)。
struct AvatarCropTarget: Identifiable {
    let id = UUID()
    let image: CGImage
}
