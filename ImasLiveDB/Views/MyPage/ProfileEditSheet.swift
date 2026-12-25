import SwiftUI

/// 「プロフィールを編集」。画像・表示名・書き手の @ID を 1 つの画面で変える。
struct ProfileEditSheet: View {
    @Environment(\.dismiss) private var dismiss
    /// メールの形の表示名 (古いログインで入ったもの) は空にして、名前を決めてもらう。
    @State private var name: String = {
        let n = AuthService.shared.userName ?? ""
        return userDisplayNameIsEmail(name: n) ? "" : n
    }()
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var handleChangeableAt: String?
    @State private var handleEditor: HandleEditor?
    private var auth: AuthService { AuthService.shared }

    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canSave: Bool {
        !isSaving && InputLimits.isAcceptable(.displayName, name) && !trimmed.isEmpty && trimmed != auth.userName
    }

    var body: some View {
        NavigationStack {
            List {
                ImasListSection {
                    ProfileAvatarButton(size: 96)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, DS.Space.gapLoose)
                        .listRowBackground(Color.clear)
                }
                ImasListSection(String(localized: L10n.Mypage.profileName), footer: String(localized: L10n.Mypage.profileNameNote(max: InputLimits.max(.displayName)))) {
                    TextField(String(localized: L10n.Mypage.profileName), text: $name)
                        .textInputAutocapitalization(.never)
                        .onChange(of: name) { _, new in
                            // 上限と数え方 (コードポイント) はコア。
                            let clamped = InputLimits.clamp(.displayName, new)
                            if clamped != new { name = clamped }
                        }
                        .padding(.horizontal, DS.Space.rowH)
                        .frame(minHeight: DS.Size.touch)
                }
                ImasListSection(String(localized: L10n.Mypage.profileHandle)) {
                    handleRow
                }
            }
            .listStyle(.insetGrouped)
            .imasForm()
            .navigationTitle(String(localized: L10n.Mypage.profileEdit))
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.edit(canSave: canSave, onCancel: { dismiss() }, onSave: { Task { await save() } }))
            .sheet(item: $handleEditor) { editor in
                WriterHandleSheet(mode: editor.mode) { _ in
                    handleEditor = nil
                    Task { await loadHandle() }
                }
            }
            .imasErrorAlert(String(localized: L10n.Mypage.profileNameFailed), message: $errorMessage)
            .task { await loadHandle() }
        }
    }

    /// 書き手の @ID。決めていれば「次に変えられる日」を添えて変える画面へ、まだなら決める画面へ。
    private var handleRow: some View {
        let handle = auth.writerHandle
        let note = writerHandleChangeNote(
            changeableAt: handleChangeableAt, nowEpochSeconds: Int64(Date().timeIntervalSince1970))
        return Button {
            AppAnalytics.tap("my_page.writer_handle")
            handleEditor = HandleEditor(mode: handle == nil ? .welcome : .change(changeableAt: handleChangeableAt))
        } label: {
            ImasNavRow(
                title: handle.map { "@\($0)" } ?? String(localized: L10n.Mypage.profileChooseHandle),
                subtitle: handle == nil ? String(localized: L10n.Mypage.profileHandleNote) : note.text,
                systemImage: "at",
                subtitleLineLimit: 2
            )
        }
        .buttonStyle(.plain)
    }

    private func loadHandle() async {
        guard auth.isSignedIn, let mine = try? await WriterHandleService.loadMine() else { return }
        handleChangeableAt = mine.changeableAt
    }

    private func save() async {
        // サーバ側は JS String.trim() で正規化するので、こちらも空白と改行を落としてから送る。
        guard canSave else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            try await auth.updateDisplayName(trimmed)
            dismiss()
        } catch {
            // レート制限 (429) は日次上限なので、表示名専用の文言に差し替える。
            if case APIClientError.rateLimited = error {
                errorMessage = String(localized: L10n.Mypage.profileNameLimit)
            } else {
                errorMessage = error.localizedDescription
            }
        }
    }

    private struct HandleEditor: Identifiable {
        let id = UUID()
        let mode: WriterHandleSheet.Mode
    }
}
