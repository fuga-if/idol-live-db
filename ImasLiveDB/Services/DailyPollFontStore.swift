import CryptoKit
import Foundation

/// 「お題の画像」の書体 (LINE Seed JP、SIL OFL 1.1) のファイル。
struct DailyPollFontFiles: Equatable, Sendable {
    let regular: URL
    let bold: URL
    let extraBold: URL
}

/// 「お題の画像」の書体を端末に用意する。
///
/// 3 つで 11MB あり、使うのは運営だけなので、アプリには入れない。初めて使うときに公開リポジトリの
/// 決まったコミットから取り、中身のハッシュを確かめてキャッシュに置く。OS に消されたら取り直す。
enum DailyPollFontStore {
    struct Font: Sendable {
        let name: String
        let sha256: String
    }

    static let regular = Font(name: "LINESeedJP-Regular.ttf",
                              sha256: "5bd423688e032442b377e14687a629e7b2429998c10b9b06936537e7263493a5")
    static let bold = Font(name: "LINESeedJP-Bold.ttf",
                           sha256: "53490f437af892d2ae7cf3bdc5ebef9db33ded119d2a53a6d447ac451d61fbd7")
    static let extraBold = Font(name: "LINESeedJP-ExtraBold.ttf",
                                sha256: "649849e9e6881be25ac7bf5b02e9ea8d98e1dbfdffc5416784319731969e48ab")

    /// コミットで決め打ちにする (枝の名前だと、後でファイルが動いたときに取れなくなる)。
    private static let source = "https://raw.githubusercontent.com/fuga-if/idol-live-db/"
        + "fcff2b7557265485c7044dcdcabf5da4f9b09fab/fonts/line-seed-jp/"

    static func prepare() async throws -> DailyPollFontFiles {
        async let regular = file(for: Self.regular)
        async let bold = file(for: Self.bold)
        async let extraBold = file(for: Self.extraBold)
        return try await DailyPollFontFiles(regular: regular, bold: bold, extraBold: extraBold)
    }

    private static func file(for font: Font) async throws -> URL {
        let folder = try FileManager.default
            .url(for: .cachesDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appending(path: "daily_poll_fonts", directoryHint: .isDirectory)
        let file = folder.appending(path: font.name)
        // 置くときに中身を確かめてから一度に書くので、あればそのまま使える。
        if FileManager.default.fileExists(atPath: file.path) { return file }

        guard let url = URL(string: source + font.name) else { throw URLError(.badURL) }
        let (data, _) = try await URLSession.shared.data(from: url)
        guard matches(data, sha256: font.sha256) else { throw URLError(.cannotDecodeContentData) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
        return file
    }

    static func matches(_ data: Data, sha256: String) -> Bool {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() == sha256
    }
}
