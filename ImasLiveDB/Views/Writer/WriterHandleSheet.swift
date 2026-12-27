import SwiftUI
import UIKit

/// 書き手の @ID を決める・変える画面。
///
/// 出る場面は 3 つ (`Mode`):
/// - ログイン直後のチュートリアル (`/auth/login` が @ID を返さなかったとき)。あとで、もできる。
/// - ブログを初めて公開するとき (`WriterHandleService.ensureBeforePublish`)。決めないと公開しない。
/// - 設定の「書き手の ID」から変える。決めたあと 1 回目はすぐ、以後 30 日に 1 回。
///
/// 打っている @ID を入場証 (`ImasPass`) にそのまま刷って見せ、下の 1 行で使えるかを返す。
/// 形・言い方・日付の規則はコア (`writer_handle.rs`)。
struct WriterHandleSheet: View {
    enum Mode {
        case welcome
        case beforePublish
        case change(changeableAt: String?)
    }

    let mode: Mode
    /// 決まった @ID (閉じたら nil)。
    let onFinish: (String?) -> Void

    @State private var handle = ""
    @State private var check: HandleCheck = .empty
    @State private var isSaving = false
    @State private var saveError: String?
    @FocusState private var isFocused: Bool

    private var current: String? { AuthService.shared.writerHandle }
    /// 打った文字を受けたその場で形をそろえる (大文字・全角・使えない文字・20 字。規則はコア)。
    /// `onChange` で書き戻すと、速く打ったときに続きの字を取りこぼす。
    private var clampedHandle: Binding<String> {
        Binding(get: { handle }, set: { handle = writerHandleClampInput(raw: $0) })
    }
    private var changeNote: HandleChangeNote? {
        guard case let .change(changeableAt) = mode else { return nil }
        return writerHandleChangeNote(changeableAt: changeableAt, nowEpochSeconds: Int64(Date().timeIntervalSince1970))
    }
    private var isLocked: Bool { changeNote.map { !$0.canChangeNow } ?? false }
    private var note: HandleCheckNote { writerHandleCheckNote(check: check, handle: handle) }
    private var canDecide: Bool { note.canSubmit && !isLocked && !isSaving }

    var body: some View {
        NavigationStack {
            ImasFormPage {
                ImasSetupHeader(systemImage: "at", title: title, message: message)
                pass
                field
                ImasPointList(points: points)
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(toolbar)
            .imasErrorAlert(String(localized: L10n.Songs.writerFailed), message: $saveError)
            .trackScreen("writer_handle")
            .task(id: handle) { await recheck() }
            .onAppear {
                if case .change = mode { handle = current ?? "" }
                if !isLocked { isFocused = true }
            }
        }
        .interactiveDismissDisabled(isSaving)
    }

    // MARK: - 中身

    private var title: String {
        switch mode {
        case .welcome: String(localized: L10n.Songs.writerTitle)
        case .beforePublish: String(localized: L10n.Songs.writerTitlePublish)
        case .change: String(localized: L10n.Songs.writerTitleChange)
        }
    }

    private var message: String {
        switch mode {
        case .welcome: String(localized: L10n.Songs.writerMessage)
        case .beforePublish: String(localized: L10n.Songs.writerMessagePublish)
        case .change: changeNote?.text ?? ""
        }
    }

    /// 打っている @ID をそのまま刷った入場証。
    private var pass: some View {
        let shown = handle.isEmpty ? (current ?? "") : handle
        return ImasPass(
            leftImprint: "WRITER PASS",
            rightImprint: String(localized: L10n.Songs.writerBlog),
            title: shown.isEmpty ? "@" : "@\(shown)",
            subtitle: shown.isEmpty ? nil : writerHandlePageUrl(handle: shown).replacingOccurrences(of: "https://", with: "")
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(shown.isEmpty ? String(localized: L10n.Songs.writerNoneA11y) : String(localized: L10n.Songs.writerCurrentA11y(id: shown)))
    }

    private var field: some View {
        VStack(alignment: .leading, spacing: DS.Space.note) {
            ImasFormCard {
                ImasFormField(label: String(localized: L10n.Songs.writerId), imprint: "ID") {
                    HStack(spacing: 0) {
                        Text("@").foregroundStyle(DS.ink2).accessibilityHidden(true)
                        TextField("p_haruka", text: clampedHandle)
                            .keyboardType(.asciiCapable)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .textContentType(.none)
                            .submitLabel(.done)
                            .focused($isFocused)
                            .disabled(isLocked)
                            .onSubmit { if canDecide { Task { await decide() } } }
                    }
                }
            }
            if !isLocked {
                Text(note.text)
                    .font(.imasFootnote.weight(.semibold))
                    .foregroundStyle(note.isProblem ? DS.danger : note.isOk ? DS.successInk : DS.ink2)
                    .padding(.horizontal, DS.Space.rowH)
                    .accessibilityAddTraits(.updatesFrequently)
                    .animation(nil, value: note.text)
            }
        }
        .sensoryFeedback(.success, trigger: check) { _, new in new == .available }
    }

    private var points: [ImasPointList.Point] {
        var points: [ImasPointList.Point] = [
            .init("link", String(localized: L10n.Songs.writerPointUrl)),
        ]
        switch mode {
        case .welcome:
            points.append(.init("arrow.triangle.2.circlepath", String(localized: L10n.Songs.writerPointChange)))
            points.append(.init("clock", String(localized: L10n.Songs.writerPointLater)))
        case .beforePublish:
            points.append(.init("arrow.triangle.2.circlepath", String(localized: L10n.Songs.writerPointChange)))
        case .change:
            points.append(.init("arrow.uturn.right", writerHandleChangeCaution()))
        }
        return points
    }

    private var toolbar: ImasSheetToolbarKind {
        switch mode {
        case .welcome:
            .decide(canDecide: canDecide, isDeciding: isSaving,
                    onLater: { AppAnalytics.tap("writer_handle.later"); onFinish(nil) },
                    onDecide: { Task { await decide() } })
        case .beforePublish, .change:
            .submit(canSubmit: canDecide, isSubmitting: isSaving,
                    onCancel: { onFinish(nil) },
                    onSubmit: { Task { await decide() } })
        }
    }

    // MARK: - 動き

    /// 打つたびに確かめる。打ち終わるのを少し待ってからサーバに聞く (`task(id:)` が前の問い合わせを取り消す)。
    private func recheck() async {
        if let local = writerHandleLocalCheck(handle: handle) {
            check = local
            return
        }
        if handle == current {
            check = .current
            return
        }
        check = .checking
        try? await Task.sleep(for: .milliseconds(350))
        guard !Task.isCancelled else { return }
        let answer = await WriterHandleService.check(handle)
        guard !Task.isCancelled else { return }
        check = answer
    }

    private func decide() async {
        guard canDecide else { return }
        AppAnalytics.tap("writer_handle.decide")
        isSaving = true
        defer { isSaving = false }
        do {
            let mine = try await WriterHandleService.save(handle)
            onFinish(mine.handle)
        } catch let failure as WriterHandleService.SaveFailure {
            saveError = failure.message
            // 先に取られた・伏せていた → 入力の下の行も合わせる。
            check = await WriterHandleService.check(handle)
        } catch {
            saveError = error.localizedDescription
        }
    }
}

// MARK: - どの画面の上にも出す

/// 書き手の @ID の画面を、アプリの画面とは別の最前面のウィンドウに出す。
///
/// ログイン直後は、ログインを促したシートが閉じて元の編集シートが開き直る最中なので、
/// SwiftUI の `.sheet` を付けた View が覆われていて出せない (`LocalWriteFailureAlert` と同じ理由)。
/// 出ている間に重ねて呼ばれたら、同じ画面の答えを待つ。
@MainActor
enum WriterHandlePrompt {
    private static var window: UIWindow?
    private static var waiters: [CheckedContinuation<String?, Never>] = []

    /// 画面を出し、決まった @ID (閉じたら nil) を返す。
    static func present(_ mode: WriterHandleSheet.Mode) async -> String? {
        await withCheckedContinuation { continuation in
            waiters.append(continuation)
            guard window == nil else { return }
            guard let scene = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .first(where: { $0.activationState == .foregroundActive })
            else {
                finish(nil)
                return
            }
            let previousKey = scene.keyWindow
            let host = UIViewController()
            host.view.backgroundColor = .clear
            let overlay = UIWindow(windowScene: scene)
            overlay.windowLevel = .normal + 1
            overlay.backgroundColor = .clear
            overlay.rootViewController = host
            overlay.makeKeyAndVisible()
            window = overlay

            // アプリの画面と別の木なので、ルート (ContentView) が配る文字の大きさと既定の書体をここでも配る。
            let textScale = UserDefaults.standard.object(forKey: "text_scale") as? Double ?? 1.0
            let root = WriterHandleSheet(mode: mode) { handle in
                host.dismiss(animated: true) {
                    MainActor.assumeIsolated {
                        previousKey?.makeKey()
                        finish(handle)
                    }
                }
            }
            .environment(\.imasTextScale, textScale)
            .environment(\.font, .imasBody)
            let sheet = UIHostingController(rootView: root)
            // 下へ引いて閉じたとき (あとで、と同じ)。
            sheet.presentationController?.delegate = DismissWatcher.shared
            DismissWatcher.shared.onDismiss = {
                previousKey?.makeKey()
                finish(nil)
            }
            host.present(sheet, animated: true)
        }
    }

    private static func finish(_ handle: String?) {
        window?.isHidden = true
        window = nil
        let pending = waiters
        waiters = []
        pending.forEach { $0.resume(returning: handle) }
    }

    private final class DismissWatcher: NSObject, UIAdaptivePresentationControllerDelegate {
        static let shared = DismissWatcher()
        var onDismiss: (() -> Void)?

        func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
            MainActor.assumeIsolated {
                AppAnalytics.tap("writer_handle.swipe_dismiss")
                onDismiss?()
                onDismiss = nil
            }
        }
    }
}
