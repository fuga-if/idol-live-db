import UIKit

/// 複数画像ギャラリーの対象種別。ディレクトリ分離のみが違いで、内部ロジックは共通。
enum GalleryKind {
    case idol
    case unit

    /// `Documents/` 直下のディレクトリ名。
    var directoryName: String {
        switch self {
        case .idol: return "custom_images"
        case .unit: return "custom_images_units"
        }
    }
}

/// アイドル / ユニット / ブランドごとのカスタム画像を Documents/ に保存・管理するサービス。
///
/// アイドル・ユニットは **1 件 = 複数画像のギャラリー** (`GalleryKind` で種別を分ける)。
/// `custom_images{,_units}/{entityId}/` フォルダに `{uuid}.jpg` を並べ、順序と代表(プライマリ)を
/// `manifest.json` (順序付きファイル名配列、先頭=プライマリ) で管理する。アプリ内アバターは
/// 常にプライマリを使う (`imageURL(for:)`)。旧仕様の単一ファイル `custom_images/{idolId}.jpg` は
/// 初回に各フォルダへ自動移行する (アイドルのみ、ユニットは新設のため対象外)。
///
/// ブランドは従来どおり単一画像 (`custom_images_brands/{brandId}.jpg`)。
@Observable @MainActor
final class CustomImageService {
    static let shared = CustomImageService()

    /// 画像を 1 枚以上持つアイドル ID 集合 (アバター有無判定用)。
    private(set) var idolsWithImages: Set<String> = []
    /// 画像を 1 枚以上持つユニット ID 集合。
    private(set) var unitsWithImages: Set<String> = []
    private(set) var brandsWithImages: Set<String> = []
    /// ギャラリーの変更通知用バージョン (View 再描画トリガ、idol/unit 共通)。
    private(set) var galleryVersion: Int = 0

    private let idolDirectory: URL
    private let unitDirectory: URL
    private let brandDirectory: URL

    private init() {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        idolDirectory = documents.appendingPathComponent(GalleryKind.idol.directoryName)
        unitDirectory = documents.appendingPathComponent(GalleryKind.unit.directoryName)
        brandDirectory = documents.appendingPathComponent("custom_images_brands")
        try? FileManager.default.createDirectory(at: idolDirectory, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: unitDirectory, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: brandDirectory, withIntermediateDirectories: true)
        migrateLegacySingleImages()
        idolsWithImages = scanGalleryIds(kind: .idol)
        unitsWithImages = scanGalleryIds(kind: .unit)
        brandsWithImages = Self.scanIds(in: brandDirectory)
    }

    // MARK: - Gallery (multi-image, idol/unit共通)

    private func directory(for kind: GalleryKind) -> URL {
        switch kind {
        case .idol: return idolDirectory
        case .unit: return unitDirectory
        }
    }

    private func idolFolder(_ entityId: String, kind: GalleryKind = .idol) -> URL {
        directory(for: kind).appendingPathComponent(entityId, isDirectory: true)
    }

    private func manifestURL(_ entityId: String, kind: GalleryKind = .idol) -> URL {
        idolFolder(entityId, kind: kind).appendingPathComponent("manifest.json")
    }

    /// プライマリを含む順序付きエントリ (先頭=プライマリ)。フォルダ実体との突き合わせ・
    /// 旧形式の読み替え・重複除去の規則は imas-core (`gallery_manifest`)。
    private func manifest(_ entityId: String, kind: GalleryKind = .idol) -> [GalleryImageMeta] {
        let folder = idolFolder(entityId, kind: kind)
        let onDisk = ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [])
            .filter { Self.isImageFile($0) }
        let saved = (try? Data(contentsOf: manifestURL(entityId, kind: kind))).map { String(decoding: $0, as: UTF8.self) }
        return galleryManifestReconcile(saved: saved, filesOnDisk: onDisk)
    }

    private func writeManifest(_ entries: [GalleryImageMeta], for entityId: String, kind: GalleryKind = .idol) {
        try? Data(galleryManifestEncode(entries: entries).utf8).write(to: manifestURL(entityId, kind: kind))
        primaryCache.removeAll()
    }

    /// 代表画像の URL の覚え (種別 + id → URL)。一覧の行がアイコンを描くたびに引くので、
    /// フォルダの読み出しと manifest の読み込みを毎回しないよう覚えておく。並びを書き換えたら捨てる。
    @ObservationIgnored private var primaryCache: [String: URL?] = [:]

    /// 代表(プライマリ)画像 URL。アプリ内アバター・通知・ゲームはこれを使う (読み取り互換)。
    ///
    /// 一覧の行 (曲の歌唱者・セトリ・アイドル) から 1 行に何人分も呼ばれる。写真の無い人は
    /// ディスクに触らず返し、ある人も一度引いたら覚えておく (主スレッドで毎回フォルダを読むと一覧が重くなる)。
    func imageURL(for idolId: String, kind: GalleryKind = .idol) -> URL? {
        guard idsWithImages(for: kind).contains(idolId) else { return nil }
        let key = "\(kind.directoryName)/\(idolId)"
        if let hit = primaryCache[key] { return hit }
        let url = manifest(idolId, kind: kind).first.map { idolFolder(idolId, kind: kind).appendingPathComponent($0.name) }
        primaryCache[key] = url
        return url
    }

    /// ギャラリー全画像 URL (順序付き、先頭=プライマリ)。
    func imageURLs(for idolId: String, kind: GalleryKind = .idol) -> [URL] {
        let folder = idolFolder(idolId, kind: kind)
        return manifest(idolId, kind: kind).map { folder.appendingPathComponent($0.name) }
    }

    // MARK: - スライドショー対象選択 (ウィジェット)

    /// スライドショー対象 (inSlideshow=true) の画像 URL (順序付き)。
    /// 1 枚も選ばれていなければ全件にフォールバックし、ウィジェットが空にならないようにする。
    func slideshowURLs(for idolId: String) -> [URL] {
        let folder = idolFolder(idolId)
        return gallerySlideshowEntries(entries: manifest(idolId)).map { folder.appendingPathComponent($0.name) }
    }

    /// 指定画像がスライドショー対象か (manifest に無ければ既定 true)。
    func isInSlideshow(_ url: URL, for idolId: String) -> Bool {
        manifest(idolId).first { $0.name == url.lastPathComponent }?.inSlideshow ?? true
    }

    /// 指定画像のスライドショー対象フラグを設定する。
    func setInSlideshow(_ included: Bool, url: URL, for idolId: String) {
        let name = url.lastPathComponent
        var order = manifest(idolId)
        guard let idx = order.firstIndex(where: { $0.name == name }) else { return }
        order[idx].inSlideshow = included
        writeManifest(order, for: idolId)
        galleryVersion &+= 1
    }

    func imageCount(for idolId: String, kind: GalleryKind = .idol) -> Int { manifest(idolId, kind: kind).count }

    func hasCustomImage(for idolId: String, kind: GalleryKind = .idol) -> Bool {
        idsWithImages(for: kind).contains(idolId)
    }

    /// 画像有無セットの読み取り (kind別)。書き込みは各操作メソッド内で個別に行う
    /// (`@Observable` の差分検知のため in-place mutation ではなく直接プロパティを更新する)。
    private func idsWithImages(for kind: GalleryKind) -> Set<String> {
        switch kind {
        case .idol: return idolsWithImages
        case .unit: return unitsWithImages
        }
    }

    private func insertHasImage(_ entityId: String, kind: GalleryKind) {
        switch kind {
        case .idol: idolsWithImages.insert(entityId)
        case .unit: unitsWithImages.insert(entityId)
        }
    }

    private func removeHasImage(_ entityId: String, kind: GalleryKind) {
        switch kind {
        case .idol: idolsWithImages.remove(entityId)
        case .unit: unitsWithImages.remove(entityId)
        }
    }

    /// 一括インポートで入れた画像のファイル名の頭。利用者が自分で入れた画像と見分けるための印
    /// (Android `CustomImageStore.IMPORTED_PREFIX` と同じ)。印を付ける前の版で取り込んだ画像は
    /// 見分けられないので、自分で入れた画像として扱う (消してしまわない側に倒す)。
    nonisolated static let importedPrefix = "import-"

    /// 利用者が自分で入れた画像を 1 枚以上持つか。
    func hasOwnImage(for idolId: String, kind: GalleryKind = .idol) -> Bool {
        hasCustomImage(for: idolId, kind: kind)
            && manifest(idolId, kind: kind).contains { !$0.name.hasPrefix(Self.importedPrefix) }
    }

    /// ギャラリーに 1 枚追加する (末尾に追加)。返り値は追加した画像 URL。
    /// `imported` は一括インポートで入れる画像のとき (ファイル名に印を付ける)。
    @discardableResult
    func addImage(_ image: UIImage, for idolId: String, kind: GalleryKind = .idol, imported: Bool = false) async throws -> URL {
        let folder = idolFolder(idolId, kind: kind)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let name = "\(imported ? Self.importedPrefix : "")\(UUID().uuidString).\(Self.fileExtension(for: image))"
        let url = folder.appendingPathComponent(name)
        // manifest を「書き込み前」に読む。先に書くと manifest() の reconcile が
        // 新ファイルを拾い、続く append と二重登録になる (同じ画像が2枚並ぶ不具合)。
        var order = manifest(idolId, kind: kind)
        order.append(GalleryImageMeta(name: name))
        try await Self.write(image, to: url)
        writeManifest(order, for: idolId, kind: kind)
        insertHasImage(idolId, kind: kind)
        galleryVersion &+= 1
        return url
    }

    /// 単一画像として設定する (既存を全消去して 1 枚に)。一括インポートの「アイコンを設定」用途。
    func saveImage(_ image: UIImage, for idolId: String, kind: GalleryKind = .idol) async throws {
        await deleteAllImages(for: idolId, kind: kind)
        try await addImage(image, for: idolId, kind: kind, imported: true)
    }

    /// 指定 URL の 1 枚を削除する。
    func deleteImage(at url: URL, for idolId: String, kind: GalleryKind = .idol) async throws {
        try await Self.delete(at: url)
        let order = manifest(idolId, kind: kind).filter { $0.name != url.lastPathComponent }
        writeManifest(order, for: idolId, kind: kind)
        if order.isEmpty { removeHasImage(idolId, kind: kind) }
        galleryVersion &+= 1
    }

    /// 指定 URL をプライマリ(先頭)にする。
    func setPrimary(_ url: URL, for idolId: String, kind: GalleryKind = .idol) {
        let name = url.lastPathComponent
        var order = manifest(idolId, kind: kind)
        guard let idx = order.firstIndex(where: { $0.name == name }), idx != 0 else { return }
        let entry = order.remove(at: idx)
        order.insert(entry, at: 0)
        writeManifest(order, for: idolId, kind: kind)
        galleryVersion &+= 1
    }

    /// このアイドル/ユニットの全画像を削除する。
    func deleteAllImages(for idolId: String, kind: GalleryKind = .idol) async {
        let folder = idolFolder(idolId, kind: kind)
        await Task.detached(priority: .utility) {
            try? FileManager.default.removeItem(at: folder)
        }.value
        removeHasImage(idolId, kind: kind)
        galleryVersion &+= 1
    }

    // MARK: - Brand (single image)

    /// ブランドは 1 ブランド 1 ファイル。 拡張子は中身次第 (透過ロゴ=png / 写真=jpg) なので、
    /// 決め打ちせず実在するものを探す。
    private func brandFileURL(for brandId: String) -> URL? {
        for ext in Self.imageExtensions {
            let url = brandDirectory.appendingPathComponent("\(brandId).\(ext)")
            if FileManager.default.fileExists(atPath: url.path) { return url }
        }
        return nil
    }

    func brandImageURL(for brandId: String) -> URL? {
        guard brandsWithImages.contains(brandId) else { return nil }
        return brandFileURL(for: brandId)
    }

    func saveBrandImage(_ image: UIImage, for brandId: String) async throws {
        // 形式が変わると別名になるので、 先に旧ファイルを消さないと jpg と png が併存し、
        // brandFileURL が古い方を拾い続ける。
        for ext in Self.imageExtensions {
            try? await Self.delete(at: brandDirectory.appendingPathComponent("\(brandId).\(ext)"))
        }
        let ext = Self.fileExtension(for: image)
        try await Self.write(image, to: brandDirectory.appendingPathComponent("\(brandId).\(ext)"))
        brandsWithImages.insert(brandId)
    }

    func deleteBrandImage(for brandId: String) async throws {
        for ext in Self.imageExtensions {
            try? await Self.delete(at: brandDirectory.appendingPathComponent("\(brandId).\(ext)"))
        }
        brandsWithImages.remove(brandId)
    }

    func hasBrandImage(for brandId: String) -> Bool {
        brandsWithImages.contains(brandId)
    }

    // MARK: - Bulk reset

    /// アイドルカスタム画像を全削除する (フォルダごと)。
    func clearAllIdolImages() async throws {
        let dir = idolDirectory
        await Task.detached(priority: .utility) {
            let fm = FileManager.default
            for f in (try? fm.contentsOfDirectory(atPath: dir.path)) ?? [] {
                try? fm.removeItem(atPath: dir.appendingPathComponent(f).path)
            }
        }.value
        idolsWithImages = []
        galleryVersion &+= 1
    }

    /// ユニットカスタム画像を全削除する (フォルダごと)。
    func clearAllUnitImages() async throws {
        let dir = unitDirectory
        await Task.detached(priority: .utility) {
            let fm = FileManager.default
            for f in (try? fm.contentsOfDirectory(atPath: dir.path)) ?? [] {
                try? fm.removeItem(atPath: dir.appendingPathComponent(f).path)
            }
        }.value
        unitsWithImages = []
        galleryVersion &+= 1
    }

    func clearAllBrandImages() async throws {
        let dir = brandDirectory
        await Task.detached(priority: .utility) {
            let fm = FileManager.default
            let files = (try? fm.contentsOfDirectory(atPath: dir.path)) ?? []
            for f in files where Self.isImageFile(f) {
                try? fm.removeItem(atPath: dir.appendingPathComponent(f).path)
            }
        }.value
        brandsWithImages = []
    }

    // MARK: - Migration & scan

    /// 旧仕様の単一ファイル `custom_images/{idolId}.jpg` を `custom_images/{idolId}/{uuid}.jpg`
    /// (+ manifest) へ移行する。初回起動 1 回だけ実体が動く (以降は対象ファイルが無いので no-op)。
    private func migrateLegacySingleImages() {
        let fm = FileManager.default
        let entries = (try? fm.contentsOfDirectory(atPath: idolDirectory.path)) ?? []
        for entry in entries where Self.isImageFile(entry) {
            let idolId = Self.stem(entry)
            let legacy = idolDirectory.appendingPathComponent(entry)
            let folder = idolFolder(idolId)
            try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
            let name = "\(UUID().uuidString).\((entry as NSString).pathExtension)"
            try? fm.moveItem(at: legacy, to: folder.appendingPathComponent(name))
            writeManifest([GalleryImageMeta(name: name)], for: idolId)
        }
    }

    /// 画像を 1 枚以上持つエンティティ ID (= manifest が空でないフォルダ)。idol/unit 共通。
    private func scanGalleryIds(kind: GalleryKind) -> Set<String> {
        let fm = FileManager.default
        let dir = directory(for: kind)
        var result: Set<String> = []
        for entry in (try? fm.contentsOfDirectory(atPath: dir.path)) ?? [] {
            let path = dir.appendingPathComponent(entry)
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: path.path, isDirectory: &isDir), isDir.boolValue else { continue }
            if !manifest(entry, kind: kind).isEmpty { result.insert(entry) }
        }
        return result
    }

    private static func scanIds(in directory: URL) -> Set<String> {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        return Set(files.compactMap { isImageFile($0) ? stem($0) : nil })
    }

    // MARK: - File IO (off main)

    /// 保存に使う拡張子。 透過ロゴは PNG、写真は JPEG なので両方を読み書きの対象にする。
    /// detached な FS 走査からも使うので nonisolated。
    nonisolated static let imageExtensions = ["jpg", "png"]

    nonisolated static func isImageFile(_ name: String) -> Bool {
        imageExtensions.contains { name.hasSuffix("." + $0) }
    }

    /// 拡張子を除いたファイル名。 `isImageFile` を通ったものにだけ使う。
    nonisolated static func stem(_ name: String) -> String {
        (name as NSString).deletingPathExtension
    }

    private static func write(_ image: UIImage, to url: URL) async throws {
        try await Task.detached(priority: .utility) {
            // ギャラリー/ウィジェット用に元のアスペクトを保ったまま最大 1024px へ縮小する
            // (アバターは円内 aspectFill で正方クロップされるので元データを正方化しない)。
            guard let data = downsampledNonisolated(image, maxPixels: 1024, quality: 0.82)?.data else {
                throw ImageError.compressionFailed
            }
            try data.write(to: url)
        }.value
    }

    /// この画像を保存するときの拡張子 (透過があれば png)。 ファイル名を決める側で使う。
    private static func fileExtension(for image: UIImage) -> String {
        hasAlphaChannel(image) ? "png" : "jpg"
    }

    private static func delete(at url: URL) async throws {
        try await Task.detached(priority: .utility) {
            try FileManager.default.removeItem(at: url)
        }.value
    }

    enum ImageError: Error {
        case compressionFailed
    }
}

/// 透過を持つ画像か。 ロゴ (透過 PNG) と写真 (不透明 JPEG) を保存形式で振り分けるのに使う。
func hasAlphaChannel(_ image: UIImage) -> Bool {
    guard let info = image.cgImage?.alphaInfo else { return false }
    switch info {
    case .first, .last, .premultipliedFirst, .premultipliedLast, .alphaOnly:
        return true
    case .none, .noneSkipFirst, .noneSkipLast:
        return false
    @unknown default:
        return false
    }
}

/// MainActor 外で安全に呼べるダウンサンプリング + エンコード。元のアスペクト比を保つ。
///
/// **透過があれば PNG、無ければ JPEG。** ここを JPEG 固定にしていたため、インポートした
/// 透過ロゴ (ユニット/ブランド) の背景が黒く潰れていた。 JPEG はアルファチャンネルを持てない。
/// 写真まで PNG にすると 1024px で数 MB になるので、 形式は画像ごとに選ぶ。
private func downsampledNonisolated(
    _ image: UIImage, maxPixels: CGFloat, quality: CGFloat
) -> (data: Data, ext: String)? {
    let alpha = hasAlphaChannel(image)

    func encode(_ img: UIImage) -> (data: Data, ext: String)? {
        if alpha {
            return img.pngData().map { ($0, "png") }
        }
        return img.jpegData(compressionQuality: quality).map { ($0, "jpg") }
    }

    guard let cg = image.cgImage else { return encode(image) }
    let w = CGFloat(cg.width)
    let h = CGFloat(cg.height)
    let longSide = max(w, h)
    guard longSide > maxPixels else { return encode(image) }

    let scale = maxPixels / longSide
    let tw = max(1, Int((w * scale).rounded()))
    let th = max(1, Int((h * scale).rounded()))
    guard let ctx = CGContext(
        data: nil,
        width: tw,
        height: th,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        return encode(image)
    }
    ctx.interpolationQuality = .high
    ctx.draw(cg, in: CGRect(x: 0, y: 0, width: tw, height: th))
    guard let scaled = ctx.makeImage() else { return encode(image) }
    return encode(UIImage(cgImage: scaled))
}
