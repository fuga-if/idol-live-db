import OSLog
import Photos
import SwiftUI
import UIKit

private let logger = Logger(subsystem: "com.fugaif.ImasLiveDB", category: "daily_poll_images")

/// 「お題の画像」。受付中のお題を並べた画像と投稿の文を、運営が X に手で出すための画面。
/// 「みんなの投票」の右上から開く (運営だけに出す)。
///
/// シェアはセトリ画像 (`SetlistShareImageSheet`) と同じく、選んだ画像と文を OS のシェアシートに渡す。
struct DailyPollImagesView: View {
    @State private var vm: DailyPollImagesViewModel
    @State private var message: String?
    @State private var isSaving = false
    @State private var copyCount = 0

    init(voting: any CommunityVoting = AppContainer.shared.communityVoting) {
        _vm = State(initialValue: DailyPollImagesViewModel(voting: voting))
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(DS.bg.ignoresSafeArea())
            .navigationTitle(String(localized: L10n.Events.pollImageTitle))
            .navigationBarTitleDisplayMode(.inline)
            .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK") {}
            }
            .sensoryFeedback(.success, trigger: copyCount)
            // 画像 1 枚の画面から戻ったときは読み直さない (外した結果をそのまま見せる)。
            // `.task` は画面を離れると書体の取得ごと打ち切るので使わない。
            .onAppear { if vm.post == nil { Task { await vm.load() } } }
            .trackScreen("daily_poll_images")
    }

    @ViewBuilder
    private var content: some View {
        if let loadError = vm.loadError {
            ImasEmptyState(.failed, title: String(localized: L10n.Events.pollImageLoadFailed), message: loadError, actionTitle: String(localized: L10n.Events.pollImageRetry)) {
                Task { await vm.load() }
            }
        } else if let post = vm.post {
            if post.sheets.isEmpty {
                ImasEmptyState(.empty, title: String(localized: L10n.Events.pollImageEmpty))
            } else {
                page(post)
            }
        } else {
            ImasLoadingState()
        }
    }

    private func page(_ post: DailyPollPost) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.sp6) {
                VStack(alignment: .leading, spacing: DS.sp3) {
                    Text(post.takenAtLabel)
                        .font(.imasFootnote)
                        .foregroundStyle(DS.ink2)
                        .padding(.horizontal, DS.sp6)
                    carousel(post.sheets)
                }
                textSection(post.text)
                    .padding(.horizontal, DS.sp5)
            }
            .padding(.vertical, DS.sp3)
        }
        .refreshable { await Task { await vm.load() }.value }
        .safeAreaInset(edge: .bottom) { actions(post) }
    }

    // MARK: - 画像を選ぶ

    private func carousel(_ sheets: [DailyPollSheet]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 14) {
                ForEach(sheets, id: \.key) { sheet in
                    VStack(alignment: .leading, spacing: DS.sp3) {
                        NavigationLink(value: PollRoute.image(DailyPollImageRoute(model: vm, key: sheet.key))) {
                            DailyPollImageThumbnail(image: vm.image(sheet.key), width: 232)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(sheet.title)
                        choice(sheet)
                    }
                }
            }
            .padding(.horizontal, DS.sp5)
        }
    }

    private func choice(_ sheet: DailyPollSheet) -> some View {
        Button {
            AppAnalytics.tap("daily_poll_images.toggle.\(sheet.key)")
            vm.toggle(sheet.key)
        } label: {
            HStack(spacing: DS.sp2) {
                ImasSelectionMark(isSelected: vm.isSelected(sheet.key))
                Text(sheet.title).font(.imasSubhead.weight(.semibold)).foregroundStyle(DS.ink)
            }
            .frame(minHeight: DS.Size.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(String(localized: L10n.Events.pollImageSelectA11y(title: sheet.title)))
        .accessibilityAddTraits(vm.isSelected(sheet.key) ? .isSelected : [])
    }

    // MARK: - 投稿の文

    private func textSection(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: DS.sp3) {
            HStack {
                DailyPollSectionTitle(String(localized: L10n.Events.pollImagePostText))
                Spacer()
                Button {
                    AppAnalytics.tap("daily_poll_images.copy")
                    UIPasteboard.general.string = text
                    copyCount += 1
                } label: {
                    HStack(spacing: DS.sp2) {
                        Image(systemName: "doc.on.doc")
                        Text(String(localized: L10n.Events.pollImageCopy))
                    }
                    .font(.imasSubhead.weight(.semibold))
                    .foregroundStyle(DS.ink)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, DS.sp2)
            ImasCard { postText(text) }
        }
    }

    /// 文は墨、URL の行は灰。
    private func postText(_ text: String) -> some View {
        var styled = AttributedString(text)
        styled.foregroundColor = DS.ink
        for line in text.split(separator: "\n") where line.hasPrefix("https://") {
            if let range = styled.range(of: String(line)) { styled[range].foregroundColor = DS.ink2 }
        }
        return Text(styled)
            .font(.imasCallout)
            .textSelection(.enabled)
    }

    // MARK: - ボタン

    private func actions(_ post: DailyPollPost) -> some View {
        VStack(spacing: DS.sp3) {
            ImasButton(title: String(localized: L10n.Events.shareAction), systemImage: "square.and.arrow.up", role: .primary, size: .large) {
                AppAnalytics.tap("daily_poll_images.share")
                SystemShare.present(items: vm.selectedImages.map { ShareCardImageSource($0) } + [post.text])
            }
            ImasButton(title: String(localized: L10n.Events.shareSaveImage), systemImage: "square.and.arrow.down", role: .secondary, size: .large) {
                AppAnalytics.tap("daily_poll_images.save")
                Task { await saveSelected() }
            }
        }
        .disabled(vm.selectedImages.isEmpty || isSaving)
        .padding(.horizontal, DS.sp5)
        .padding(.vertical, DS.sp3)
        .background(.bar)
    }

    /// 選んだ画像を写真に保存する。
    private func saveSelected() async {
        let images = vm.selectedImages
        guard !images.isEmpty else { return }
        isSaving = true
        defer { isSaving = false }
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            message = String(localized: L10n.Events.sharePhotosDenied)
            return
        }
        do {
            // performChanges はクロージャを別キューで走らせる。MainActor を継がせないよう @Sendable にする。
            try await PHPhotoLibrary.shared().performChanges { @Sendable in
                for image in images { PHAssetChangeRequest.creationRequestForAsset(from: image) }
            }
            message = String(localized: L10n.Events.shareSaved)
        } catch {
            logger.error("daily_poll_images_save_failed: \(error.localizedDescription)")
            message = String(localized: L10n.Events.shareSaveFailed)
        }
    }
}

// MARK: - 画像 1 枚

/// 画像 1 枚を大きく見せ、載せるお題を外せる画面。
struct DailyPollImageDetailView: View {
    let route: DailyPollImageRoute

    @Environment(\.dismiss) private var dismiss
    /// 載せるお題が無くなって画像ごと消えたときも、閉じるまでは題を残す。
    @State private var title: String

    private var vm: DailyPollImagesViewModel { route.model }

    init(route: DailyPollImageRoute) {
        self.route = route
        _title = State(initialValue: route.model.sheet(route.key)?.title ?? "")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.sp7) {
                DailyPollImageThumbnail(image: vm.image(route.key), width: 300)
                    .frame(maxWidth: .infinity)
                    .accessibilityHidden(true)
                if let sheet = vm.sheet(route.key) {
                    VStack(alignment: .leading, spacing: DS.sp3) {
                        DailyPollSectionTitle(String(localized: L10n.Events.pollImageSubjects))
                            .padding(.horizontal, DS.sp2)
                        ImasCardList {
                            ForEach(sheet.rows, id: \.id) { row in
                                if row.id != sheet.rows.first?.id { ImasRowDivider(inset: DS.Space.rowH) }
                                pollRow(row)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, DS.sp5)
            .padding(.vertical, DS.sp4)
        }
        .background(DS.bg.ignoresSafeArea())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: vm.sheet(route.key) == nil) { _, isGone in
            if isGone { dismiss() }
        }
        .trackScreen("daily_poll_image")
    }

    private func pollRow(_ row: DailyPollRow) -> some View {
        HStack(spacing: DS.Space.rowGap) {
            Text(row.title).font(.imasCallout).foregroundStyle(DS.ink).lineLimit(1)
            Spacer(minLength: 0)
            Button {
                AppAnalytics.tap("daily_poll_image.remove")
                Task { await vm.remove(row.id) }
            } label: {
                Text(String(localized: L10n.Events.pollImageRemove))
                    .font(.imasSubhead.weight(.semibold))
                    .foregroundStyle(DS.ink2)
                    .frame(minWidth: DS.Size.touch, minHeight: DS.Size.touch, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: L10n.Events.pollImageRemoveA11y(title: row.title)))
        }
        .padding(.horizontal, DS.Space.rowH)
        .frame(minHeight: 50)
    }
}

// MARK: - 部品

/// 画像の見本。描き終わるまでは同じ大きさの枠を出す。
private struct DailyPollImageThumbnail: View {
    let image: UIImage?
    let width: CGFloat

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: DS.rMD, style: .continuous) }

    var body: some View {
        ZStack {
            shape.fill(DS.ink.opacity(0.06))
            if let image {
                Image(uiImage: image).resizable()
            } else {
                ImasInlineLoading()
            }
        }
        .frame(width: width, height: width * DailyPollImageRenderer.size.height / DailyPollImageRenderer.size.width)
        .clipShape(shape)
        .overlay(shape.strokeBorder(DS.ink.opacity(0.14), lineWidth: 0.5))
        .contentShape(shape)
    }
}

private struct DailyPollSectionTitle: View {
    let title: String

    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title)
            .font(.imasSubhead.weight(.semibold))
            .foregroundStyle(DS.ink)
            .accessibilityAddTraits(.isHeader)
    }
}
