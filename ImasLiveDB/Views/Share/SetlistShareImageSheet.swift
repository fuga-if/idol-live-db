import OSLog
import Photos
import SwiftUI
import UIKit

private let logger = Logger(subsystem: "com.fugaif.ImasLiveDB", category: "setlist_share_image")

/// 公演画面の共有ボタンから開く「セトリ画像」のシート。
///
/// セトリ (横長 2 段組) と歌唱メンバー表の 2 枚から選び、X にポスト / 写真に保存 / その他でシェア。
/// 名前の出し方 (アイドル名・CV 名) と地の色 (白・黒) を選べる。
///
/// X の投稿画面には画像を直接渡せない (投稿の URL は本文しか運べない) ので、「X にポスト」は
/// 画像を写真に保存してから、本文入りの投稿画面を開く (投稿画面の写真の列から付けられる)。
struct SetlistShareImageSheet: View {
    let showId: String
    /// 画面が解決した会場名 (当時名)。
    let venue: String?

    @Environment(\.dismiss) private var dismiss
    @AppStorage("setlist_share_image_theme") private var themeRaw = SetlistShareTheme.light.rawValue

    @State private var nameMode: PerformerNameMode
    @State private var record: SetlistShareImageRecord?
    @State private var loadFailed = false
    @State private var artwork = SetlistShareArtworkLoader()
    @State private var wideImage: UIImage?
    @State private var matrixImage: UIImage?
    @State private var includesWide = true
    @State private var includesMatrix = true
    @State private var message: String?
    /// 写真に保存したあと X を開く前の案内。
    @State private var showXGuide = false
    @State private var isSaving = false

    init(showId: String, venue: String?) {
        self.showId = showId
        self.venue = venue
        // 名前の出し方はマイページの設定から始める (併記は 1 行に収まらないのでアイドル名)。
        let current = PerformerNamePref.mode(
            UserDefaults.standard.string(forKey: PerformerNamePref.storageKey) ?? PerformerNamePref.defaultRaw)
        _nameMode = State(initialValue: current == .both ? .idolOnly : current)
    }

    private var theme: SetlistShareTheme { SetlistShareTheme(rawValue: themeRaw) ?? .light }

    /// 画像で選べる名前の出し方 (併記は 1 行に収まらないので出さない)。
    private static let nameOptions: [PerformerNameOption] =
        PerformerNamePref.options.filter { $0.mode != .both }

    private var selectedImages: [UIImage] {
        [includesWide ? wideImage : nil, includesMatrix ? matrixImage : nil].compactMap { $0 }
    }

    private var isReady: Bool { wideImage != nil && matrixImage != nil }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.sp5) {
                    if let record {
                        Text(([record.dayLabel].compactMap { $0 } + [record.dateVenue]).joined(separator: "・"))
                            .font(.imasCaption)
                            .foregroundStyle(DS.ink3)
                    }
                    if loadFailed {
                        ImasNote("画像の中身を読み込めませんでした。少し待ってから開き直してください。")
                    } else {
                        choices
                        options
                    }
                }
                .padding(DS.sp5)
            }
            .background(DS.bg)
            .safeAreaInset(edge: .bottom) { actions }
            .navigationTitle("セトリ画像")
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.read(onClose: { dismiss() }))
            .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK") {}
            }
            .alert("写真に保存しました", isPresented: $showXGuide) {
                Button("X を開く") {
                    AppAnalytics.tap("setlist_share_image.x.open")
                    if let record { XPost.open(record.share) }
                }
                Button("閉じる", role: .cancel) {}
            } message: {
                Text("X の投稿画面で、写真から \(selectedImages.count) 枚を選んで付けてください。")
            }
            .task(id: nameMode) { await loadAndRender() }
            .onChange(of: themeRaw) { _, _ in render() }
            .trackScreen("setlist_share_image")
        }
    }

    // MARK: - 2 枚から選ぶ

    private var choices: some View {
        HStack(alignment: .top, spacing: DS.sp4) {
            choice(title: "セットリスト", image: wideImage, isOn: $includesWide, key: "wide")
            choice(title: "歌唱メンバー", image: matrixImage, isOn: $includesMatrix, key: "matrix")
        }
    }

    private func choice(title: String, image: UIImage?, isOn: Binding<Bool>, key: String) -> some View {
        Button {
            AppAnalytics.tap("setlist_share_image.toggle.\(key)")
            isOn.wrappedValue.toggle()
        } label: {
            VStack(alignment: .leading, spacing: DS.sp3) {
                ZStack {
                    RoundedRectangle(cornerRadius: DS.rMD, style: .continuous).fill(DS.ink.opacity(0.06))
                    if let image {
                        Image(uiImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: DS.rSM, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: DS.rSM, style: .continuous)
                                    .strokeBorder(DS.ink.opacity(0.14), lineWidth: 0.5)
                            )
                            .padding(DS.sp2)
                    } else {
                        ImasInlineLoading()
                    }
                }
                .frame(height: 220)
                .opacity(isOn.wrappedValue ? 1 : 0.4)
                HStack(spacing: DS.sp2) {
                    Image(systemName: isOn.wrappedValue ? "checkmark.circle.fill" : "circle")
                        .font(.imasScaled(20, weight: .semibold))
                        .foregroundStyle(isOn.wrappedValue ? DS.ink : DS.ink3)
                    Text(title).font(.imasBody.weight(.semibold)).foregroundStyle(DS.ink)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isOn.wrappedValue ? .isSelected : [])
    }

    // MARK: - 名前・背景

    private var options: some View {
        VStack(spacing: 0) {
            optionRow(key: "名前", value: Self.nameOptions.first { $0.mode == nameMode }?.label ?? "") {
                Picker("名前", selection: $nameMode) {
                    ForEach(Self.nameOptions, id: \.raw) { option in
                        Text(option.label).tag(option.mode)
                    }
                }
            }
            Divider().padding(.leading, DS.sp4)
            optionRow(key: "背景", value: theme.label) {
                Picker("背景", selection: $themeRaw) {
                    ForEach(SetlistShareTheme.allCases) { theme in
                        Text(theme.label).tag(theme.rawValue)
                    }
                }
            }
        }
        .background(DS.ink.opacity(0.05), in: RoundedRectangle(cornerRadius: DS.rMD, style: .continuous))
    }

    private func optionRow<Choices: View>(key: String, value: String, @ViewBuilder choices: () -> Choices) -> some View {
        Menu {
            choices()
        } label: {
            HStack {
                Text(key).font(.imasBody).foregroundStyle(DS.ink)
                Spacer()
                Text(value).font(.imasBody).foregroundStyle(DS.ink3)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.imasScaled(12, weight: .semibold))
                    .foregroundStyle(DS.ink3)
            }
            .padding(.horizontal, DS.sp4)
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - ボタン

    private var actions: some View {
        VStack(spacing: DS.sp3) {
            ImasButton(title: "X にポスト", role: .primary, size: .large) {
                AppAnalytics.tap("setlist_share_image.x")
                Task {
                    if await saveSelected(announce: false) { showXGuide = true }
                }
            }
            HStack(spacing: DS.sp3) {
                ImasButton(title: "画像を保存", systemImage: "square.and.arrow.down", role: .secondary, size: .large) {
                    AppAnalytics.tap("setlist_share_image.save")
                    Task { await saveSelected(announce: true) }
                }
                ImasButton(title: "その他でシェア", systemImage: "square.and.arrow.up", role: .secondary, size: .large) {
                    AppAnalytics.tap("setlist_share_image.share")
                    var items: [Any] = selectedImages.map { ShareCardImageSource($0) }
                    if let record { items.append(sharePayloadPlainText(payload: record.share)) }
                    SystemShare.present(items: items)
                }
            }
        }
        .disabled(!isReady || selectedImages.isEmpty || isSaving)
        .padding(.horizontal, DS.sp5)
        .padding(.vertical, DS.sp3)
        .background(.bar)
    }

    // MARK: - 読み込みと焼き込み

    private func loadAndRender() async {
        do {
            record = try await AppContainer.shared.showReading.setlistShareImage(
                showId: showId, nameMode: nameMode, venue: venue)
            loadFailed = record == nil
        } catch {
            logger.error("setlist_share_image_load_failed: \(error.localizedDescription)")
            loadFailed = true
        }
        guard let record else { return }
        if !artwork.isFinished { await artwork.load(rows: record.rows) }
        render()
    }

    private func render() {
        guard let record else { return }
        // 横長は幅 1200px ちょうどで焼く (等倍)。表は縦長なので 2 倍 (横 1080px) で焼く。
        wideImage = ShareCardRenderer.renderTall(
            SetlistWideImage(record: record, theme: theme, artworks: artwork.images),
            width: SetlistWideImage.width, maxPixelHeight: SetlistWideImage.maxPixelHeight, maxScale: 1)
        let matrixWidth = SetlistMatrixImage.width(memberCount: record.members.count)
        matrixImage = ShareCardRenderer.renderTall(
            SetlistMatrixImage(record: record, theme: theme),
            width: matrixWidth, maxPixelHeight: SetlistMatrixImage.maxPixelHeight)
        #if DEBUG
        if let wideImage, let matrixImage {
            ShowPagePreviewHarness.dumpShareImages(["wide_\(theme.rawValue)": wideImage, "matrix_\(theme.rawValue)": matrixImage])
        }
        #endif
        if wideImage == nil || matrixImage == nil {
            logger.error("setlist_share_image_render_failed")
            message = "画像を作れませんでした。もう一度開き直してください。"
        }
    }

    /// 選んだ画像を写真に保存する。成功したら true。
    @discardableResult
    private func saveSelected(announce: Bool) async -> Bool {
        let images = selectedImages
        guard !images.isEmpty else { return false }
        isSaving = true
        defer { isSaving = false }
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            message = "写真への保存が許可されていません。設定アプリの「写真」から許可してください。"
            return false
        }
        do {
            // performChanges はクロージャを別キューで走らせる。MainActor を継がせないよう @Sendable にする。
            try await PHPhotoLibrary.shared().performChanges { @Sendable in
                for image in images { PHAssetChangeRequest.creationRequestForAsset(from: image) }
            }
            if announce { message = "写真に保存しました" }
            return true
        } catch {
            logger.error("setlist_share_image_save_failed: \(error.localizedDescription)")
            message = "保存できませんでした。もう一度試してください。"
            return false
        }
    }
}
