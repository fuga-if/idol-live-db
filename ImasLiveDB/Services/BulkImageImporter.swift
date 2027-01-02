import Foundation
import Observation
import UIKit

@Observable @MainActor
final class BulkImageImporter {
    var isImporting = false
    var progress: Double = 0
    var statusMessage = ""
    var importedCount = 0
    var failedCount = 0
    /// 自分で入れた画像があるので、取り込まずに残した件数。
    var keptCount = 0
    /// 失敗内訳 (キー名, 理由)。最後のインポートのみ保持。
    var failures: [Failure] = []

    struct Failure: Identifiable, Equatable {
        var id: String { key }
        let key: String
        let reason: String
    }

    /// 「キャラクター画像をインポート」の欄にはじめから入れておく URL (CONTRIBUTING §2)。
    /// 利用者が「インポート」を押すまでは読みに行かない。Android `ImageImportTarget.IDOL` と同じ値。
    nonisolated static let defaultIdolSourceURL =
        "https://gist.githubusercontent.com/fuga-if/671b1c838f8f1e2fa6697d1852d6cca3/raw/idol_square_images.json"

    private let imageService = CustomImageService.shared

    /// ブランド画像 JSON を取得し、各ブランドの画像を Documents/custom_images_brands/{brandId}.jpg に保存。
    /// JSON 形式: { "ブランド名 or short_name or brand_id": "https://画像URL" }
    func importBrandImagesFromURL(_ urlString: String, database: AppDatabase) async {
        await runImport(
            urlString: urlString,
            label: String(localized: L10n.Models.imageImportBrand),
            run: { _ in
                let brands = try database.fetchBrands()
                var nameToId: [String: String] = [:]
                func register(_ key: String, _ id: String) {
                    nameToId[key] = id
                    nameToId[Self.normalizeName(key)] = id
                }
                for brand in brands {
                    register(brand.id, brand.id)
                    register(brand.name, brand.id)
                    register(brand.shortName, brand.id)
                    // 画面に出さない通称 (「デレマス」等) のキーも当てる。規則はコア。
                    for nickname in brandNicknames(brandId: brand.id) { register(nickname, brand.id) }
                }
                return (nameToId, { id, image in
                    try await self.imageService.saveBrandImage(image, for: id)
                })
            }
        )
    }

    /// ユニット画像 JSON を取得し、各ユニットのアイコンを custom_images_units/{unitId}/ に保存。
    /// JSON 形式: { "ユニット名 or name_alt or unit_id": "https://画像URL" }
    ///
    /// 同名ユニットが複数ある (315 STARS / Café Parade の表記ゆれ等) 場合、名前で引くと
    /// どちらに入るか不定になる。 常設ユニット (is_permanent) を優先して登録し、
    /// 非常設の重複エントリで上書きされないようにする。
    func importUnitImagesFromURL(_ urlString: String, database: AppDatabase) async {
        await runImport(
            urlString: urlString,
            label: String(localized: L10n.Models.imageImportUnit),
            run: { _ in
                let units = try database.fetchAllUnits()
                var nameToId: [String: String] = [:]
                func register(_ key: String, _ id: String, overwrite: Bool) {
                    for k in [key, Self.normalizeName(key)] {
                        if overwrite || nameToId[k] == nil { nameToId[k] = id }
                    }
                }
                // 非常設 → 常設 の順に入れ、常設が最後に勝つようにする。
                for unit in units where !unit.isPermanent {
                    register(unit.id, unit.id, overwrite: false)
                    register(unit.name, unit.id, overwrite: false)
                    if let alt = unit.nameAlt { register(alt, unit.id, overwrite: false) }
                }
                for unit in units where unit.isPermanent {
                    register(unit.id, unit.id, overwrite: true)
                    register(unit.name, unit.id, overwrite: true)
                    if let alt = unit.nameAlt { register(alt, unit.id, overwrite: true) }
                }
                return (nameToId, { id, image in
                    // ユニットはギャラリー方式。 一括インポートは「アイコンを設定」なので
                    // 既存を消して 1 枚にする (再実行で同じ絵が積み上がらない)。
                    try await self.imageService.saveImage(image, for: id, kind: .unit)
                })
            }
        )
    }

    /// アイドル画像 JSON を取得して一括ダウンロード。前に取り込んだ画像は新しくし、
    /// 利用者が自分で入れた画像があるアイドルには触らない (オーナー 2027-01-02)。
    func importFromURL(_ urlString: String, database: AppDatabase) async {
        await runImport(
            urlString: urlString,
            label: String(localized: L10n.Models.imageImportIdol),
            run: { _ in
                let idols = try database.fetchIdols()
                var nameToId: [String: String] = [:]
                func register(_ key: String, _ id: String) {
                    nameToId[key] = id
                    nameToId[Self.normalizeName(key)] = id
                }
                for idol in idols {
                    register(idol.name, idol.id)
                    if let kana = idol.nameKana { register(kana, idol.id) }
                    if let nick = idol.nickname { register(nick, idol.id) }
                    for alias in idol.aliasList {
                        register(alias, idol.id)
                    }
                }
                return (nameToId, { id, image in
                    try await self.imageService.saveImage(image, for: id)
                })
            },
            keepsExisting: { self.imageService.hasOwnImage(for: $0) }
        )
    }

    /// アイドル/ユニット/ブランドのカスタム画像とライブのバナーをすべて削除。
    func clearAllImages() async {
        do {
            try await imageService.clearAllIdolImages()
            try await imageService.clearAllUnitImages()
            try await imageService.clearAllBrandImages()
            // ライブのバナーも消し、取り込み元の URL も外す (残すと次に開いたときに取り直す)。
            EventBannerService.shared.clearAll()
            statusMessage = String(localized: L10n.Models.imageImportCleared)
            failures = []
            importedCount = 0
            failedCount = 0
        } catch {
            statusMessage = String(localized: L10n.Errors.imageImportClearFailed(reason: error.localizedDescription))
        }
    }

    /// 名前マッチングのゆらぎ吸収:
    /// - NFKC 正規化 (全角/半角・互換等価字 ＝→= Ⅱ→II 等)
    /// - 空白 (ASCII / 全角) と一般的な区切り (・ ／ /) を除去
    /// - 小文字化
    nonisolated private static func normalizeName(_ s: String) -> String {
        let nfkc = s.precomposedStringWithCompatibilityMapping
        let stripped = nfkc.unicodeScalars.filter { sc in
            // 区切り類は落とす
            if sc == " " || sc == "　" || sc == "・" || sc == "/" || sc == "／" || sc == "=" || sc == "＝" {
                return false
            }
            return true
        }
        return String(String.UnicodeScalarView(stripped)).lowercased()
    }

    // MARK: - Private

    private func runImport(
        urlString: String,
        label: String,
        run: @escaping ([String: String]) async throws -> (nameToId: [String: String], save: @MainActor (String, UIImage) async throws -> Void),
        keepsExisting: @MainActor (String) -> Bool = { _ in false }
    ) async {
        guard let url = URL(string: urlString) else {
            statusMessage = String(localized: L10n.Errors.imageImportBadUrl)
            return
        }

        isImporting = true
        progress = 0
        importedCount = 0
        failedCount = 0
        keptCount = 0
        failures = []
        statusMessage = String(localized: L10n.Models.imageImportFetching)

        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            guard let mapping = try? JSONDecoder().decode([String: String].self, from: data) else {
                statusMessage = String(localized: L10n.Errors.imageImportBadJson)
                isImporting = false
                return
            }

            let (nameToId, save) = try await run(mapping)

            let total = mapping.count
            var current = 0
            for (key, imageURLString) in mapping {
                current += 1
                progress = Double(current) / Double(total)

                let trimmed = imageURLString.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else {
                    // 空 URL はスキップ (型紙そのまま埋めずアップしたケース) — failure 扱いにしない
                    continue
                }

                let normalizedKey = Self.normalizeName(key)
                guard let id = nameToId[key] ?? nameToId[normalizedKey] else {
                    failedCount += 1
                    failures.append(Failure(key: key, reason: String(localized: L10n.Errors.imageImportIdMissing(kind: label))))
                    continue
                }

                if keepsExisting(id) {
                    keptCount += 1
                    continue
                }

                guard let imageURL = URL(string: trimmed) else {
                    failedCount += 1
                    failures.append(Failure(key: key, reason: String(localized: L10n.Errors.imageImportItemBadUrl)))
                    continue
                }

                do {
                    let (imageData, response) = try await URLSession.shared.data(from: imageURL)
                    if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                        failedCount += 1
                        failures.append(Failure(key: key, reason: "HTTP \(http.statusCode)"))
                        continue
                    }
                    guard let image = UIImage(data: imageData) else {
                        failedCount += 1
                        failures.append(Failure(key: key, reason: String(localized: L10n.Errors.imageImportDecodeFailed)))
                        continue
                    }
                    try await save(id, image)
                    importedCount += 1
                    statusMessage = String(localized: L10n.Models.imageImportProgress(imported: importedCount, total: total))
                } catch {
                    failedCount += 1
                    failures.append(Failure(key: key, reason: error.localizedDescription))
                }

                try? await Task.sleep(for: .milliseconds(100))
            }

            statusMessage = keptCount > 0
                ? String(localized: L10n.Models.imageImportFinishedKept(imported: importedCount, failed: failedCount, kept: keptCount))
                : String(localized: L10n.Models.imageImportFinished(imported: importedCount, failed: failedCount))
        } catch {
            statusMessage = String(localized: L10n.Errors.generic(reason: error.localizedDescription))
        }

        isImporting = false
    }
}
