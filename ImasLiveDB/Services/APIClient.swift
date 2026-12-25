import Foundation
import OSLog

private let logger = Logger(subsystem: "com.fugaif.ImasLiveDB", category: "api_client")

// MARK: - APIClientError

enum APIClientError: LocalizedError, Sendable {
    case notAuthorized
    case rateLimited(retryAfter: Int?)
    case conflict(message: String?)
    case notFound
    case server(status: Int, body: String?)
    case decoding(Error)
    case transport(Error)

    var errorDescription: String? {
        switch self {
        case .notAuthorized:
            return String(localized: L10n.Errors.apiUnauthorized)
        case .rateLimited:
            return String(localized: L10n.Errors.apiRateLimited)
        case .conflict(let m):
            return m ?? String(localized: L10n.Errors.apiConflict)
        case .notFound:
            return String(localized: L10n.Errors.apiNotFound)
        case .server(let s, let body):
            // Workers の catch ハンドラは {"error": "..."} 形式で詳細を返すので、本文を抽出して見せる
            let detail = (body?.data(using: .utf8))
                .flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
                .flatMap { $0["error"] as? String }
                ?? body?.prefix(120).description
            if let detail, !detail.isEmpty {
                return String(localized: L10n.Errors.apiServerDetail(status: s, detail: detail))
            }
            return String(localized: L10n.Errors.apiServerStatus(status: s))
        case .decoding:
            return String(localized: L10n.Errors.apiDecoding)
        case .transport:
            return String(localized: L10n.Errors.apiTransport)
        }
    }
}

/// 断りの本文を読む口 (`requestKeepingRejection`) で、2xx 以外が返ったとき。
/// 本文の `code` で出し分ける API (お題のひとこと) のため、番号と本文をそのまま渡す。
struct APIRejection: Error, Sendable {
    let status: Int
    let body: String
}

// MARK: - APIClient

actor APIClient {
    static let shared = APIClient()

    /// **歌詞を含むレスポンス専用**のクライアント。ディスクにも共有メモリキャッシュにも残さない。
    ///
    /// ⚠️ JASRAC 許諾の条件 (ユーザが一括ダウンロードできない形式での配信) により、歌詞は
    /// プロセス内メモリ以外のどこにも置けない。`shared` は `URLSession.shared` を使っており、
    /// これは**ディスク上の `URLCache`** を持つので、歌詞を含む応答をそこで叩くと本文が
    /// Caches ディレクトリに書き出されてしまう。歌詞が混ざる経路
    /// (`LyricsAPI` / `SongDetailAPI`) は必ずこちらを通すこと。
    ///
    /// `.ephemeral` は元よりディスクを使わないが、意図が読めるようキャッシュ類は明示的に潰す。
    /// 認証・401 自動リフレッシュ・エラー分類は `shared` と同じ実装を共有する
    /// (差し替えているのは `URLSession` だけ)。
    static let noDiskCache: APIClient = {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        return APIClient(session: URLSession(configuration: config))
    }()

    private let session: URLSession
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    init(session: URLSession = .shared) {
        self.session = session

        let dec = JSONDecoder()
        dec.keyDecodingStrategy = .convertFromSnakeCase
        dec.dateDecodingStrategy = .secondsSince1970
        self.decoder = dec

        let enc = JSONEncoder()
        enc.keyEncodingStrategy = .convertToSnakeCase
        enc.dateEncodingStrategy = .secondsSince1970
        self.encoder = enc
    }

    // MARK: - Request with Decodable response

    /// - Parameter treatConflictAsSuccess: 409 を成功扱いし、本文を T としてデコードして返す。
    ///   名前で一意なリソース (タグ等) の冪等作成に使う (サーバは 409 で既存リソースを返す)。
    func request<T: Decodable>(
        _ method: String,
        path: String,
        body: (any Encodable)? = nil,
        query: [String: String]? = nil,
        authorized: Bool = false,
        deviceIdHeader: Bool = true,
        treatConflictAsSuccess: Bool = false
    ) async throws -> T {
        let data = try await performRequest(
            method,
            path: path,
            body: body,
            queryItems: query.map { $0.map { URLQueryItem(name: $0.key, value: $0.value) } },
            authorized: authorized,
            deviceIdHeader: deviceIdHeader,
            treatConflictAsSuccess: treatConflictAsSuccess
        )
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw APIClientError.decoding(error)
        }
    }

    /// Multi-value query params (e.g. repeated `type=` keys).
    func request<T: Decodable>(
        _ method: String,
        path: String,
        body: (any Encodable)? = nil,
        queryItems: [URLQueryItem],
        authorized: Bool = false,
        deviceIdHeader: Bool = true
    ) async throws -> T {
        let data = try await performRequest(
            method,
            path: path,
            body: body,
            queryItems: queryItems,
            authorized: authorized,
            deviceIdHeader: deviceIdHeader
        )
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw APIClientError.decoding(error)
        }
    }

    // MARK: - Void request

    func requestVoid(
        _ method: String,
        path: String,
        body: (any Encodable)? = nil,
        query: [String: String]? = nil,
        authorized: Bool = false,
        deviceIdHeader: Bool = true
    ) async throws {
        _ = try await performRequest(
            method,
            path: path,
            body: body,
            queryItems: query.map { $0.map { URLQueryItem(name: $0.key, value: $0.value) } },
            authorized: authorized,
            deviceIdHeader: deviceIdHeader
        )
    }

    // MARK: - Raw data (for custom deserialization)

    func requestData(
        _ method: String,
        path: String,
        body: (any Encodable)? = nil,
        query: [String: String]? = nil,
        authorized: Bool = false,
        deviceIdHeader: Bool = true
    ) async throws -> Data {
        try await performRequest(
            method,
            path: path,
            body: body,
            queryItems: query.map { $0.map { URLQueryItem(name: $0.key, value: $0.value) } },
            authorized: authorized,
            deviceIdHeader: deviceIdHeader
        )
    }

    /// 組み立て済みの JSON 本文をそのまま送る (本文の形をコアが決めるもの。再生回数の送信)。
    func requestRawJSON(
        _ method: String,
        path: String,
        jsonBody: String,
        authorized: Bool = false
    ) async throws {
        _ = try await performRequest(
            method, path: path, body: nil, queryItems: nil,
            authorized: authorized, deviceIdHeader: true,
            rawBody: Data(jsonBody.utf8)
        )
    }

    /// 明示した Bearer トークンでリクエストする (sliding refresh 専用)。
    /// 通常の authorized 経路 (AuthService.bearerToken) とは独立し、401 でも再 refresh しない。
    func requestWithBearer<T: Decodable>(
        _ method: String,
        path: String,
        bearer: String,
        body: (any Encodable)? = nil
    ) async throws -> T {
        let data = try await performRequest(
            method, path: path, body: body, queryItems: nil,
            authorized: false, deviceIdHeader: true,
            bearerOverride: bearer, allowRefresh: false
        )
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw APIClientError.decoding(error)
        }
    }

    /// 組み立て済みの要求 (メソッド・パス・問い合わせ・JSON 本文) を送り、本文をそのまま返す。
    /// 401 の取り直し・403 (止められたアカウント) はほかと同じ。それ以外の 2xx でない応答は
    /// `APIRejection` (番号と本文) で投げる (断りの code を読むのは呼んだ側)。
    func requestKeepingRejection(
        _ method: String,
        path: String,
        queryItems: [URLQueryItem]?,
        jsonBody: String?,
        authorized: Bool
    ) async throws -> Data {
        try await performRequest(
            method, path: path, body: nil, queryItems: queryItems,
            authorized: authorized, deviceIdHeader: true,
            rawBody: jsonBody.map { Data($0.utf8) },
            keepsRejection: true
        )
    }

    /// バイト列をそのまま送る (ノートの画像など)。断りの本文は `APIRejection` で返す。
    /// `progress` には送った割合 (0〜1) を流す。
    func uploadKeepingRejection(
        _ method: String,
        path: String,
        data: Data,
        contentType: String,
        progress: (@Sendable (Double) -> Void)? = nil
    ) async throws -> Data {
        try await performRequest(
            method, path: path, body: nil, queryItems: nil,
            authorized: true, deviceIdHeader: true,
            rawBody: data, keepsRejection: true,
            contentType: contentType, progress: progress
        )
    }

    // MARK: - Core

    private func performRequest(
        _ method: String,
        path: String,
        body: (any Encodable)?,
        queryItems: [URLQueryItem]?,
        authorized: Bool,
        deviceIdHeader: Bool,
        treatConflictAsSuccess: Bool = false,
        bearerOverride: String? = nil,
        allowRefresh: Bool = true,
        rawBody: Data? = nil,
        keepsRejection: Bool = false,
        contentType: String = "application/json",
        progress: (@Sendable (Double) -> Void)? = nil
    ) async throws -> Data {
        #if PERF_MEASURE
        // 計測用のビルドは本番へ何も書き込まない (電波が無いときと同じ失敗にする)。
        if method != "GET" { throw APIClientError.transport(URLError(.notConnectedToInternet)) }
        #endif
        var components = URLComponents(
            url: APIEndpoints.baseURL.appendingPathComponent(path),
            resolvingAgainstBaseURL: false
        )!
        if let queryItems {
            components.queryItems = queryItems
        }
        guard let url = components.url else {
            throw APIClientError.transport(URLError(.badURL))
        }

        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue(contentType, forHTTPHeaderField: "Content-Type")

        if deviceIdHeader {
            req.setValue(DeviceIdentity.shared, forHTTPHeaderField: "X-Device-Id")
        }

        if let bearerOverride {
            req.setValue("Bearer \(bearerOverride)", forHTTPHeaderField: "Authorization")
        } else if authorized, let token = await AuthService.shared.bearerToken {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        // 正規アプリ証明 (クローンただ乗り対策)。取得済みなら毎リクエストに載せる。
        if let appToken = await AppAttestService.shared.token() {
            req.setValue(appToken, forHTTPHeaderField: "X-App-Token")
        }

        if let rawBody, progress == nil {
            req.httpBody = rawBody
        } else if rawBody == nil, let body {
            do {
                req.httpBody = try encoder.encode(body)
            } catch {
                throw APIClientError.transport(error)
            }
        }

        let (data, response): (Data, URLResponse)
        do {
            if let rawBody, let progress {
                (data, response) = try await session.upload(for: req, from: rawBody, delegate: UploadProgress(progress))
            } else {
                (data, response) = try await session.data(for: req)
            }
        } catch {
            throw APIClientError.transport(error)
        }

        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            let bodyString = String(data: data, encoding: .utf8)
            let status = http.statusCode
            logger.warning("HTTP \(status) \(method) \(path)")
            switch status {
            case 401, 403:
                // 401 は「アプリ実体トークンが通らなかった」場合もある (保存しておいた token が
                // 無効になっていた等)。捨てておけば、次のリクエストで取り直す。
                if status == 401 { await AppAttestService.shared.invalidate() }
                // 401 (期限切れ等) は Apple 再認証なしの sliding refresh を 1 回試み、
                // 成功したら同じリクエストをリトライする (自動再ログイン)。
                // 403 (BAN) や refresh 経路自身 (bearerOverride) は対象外。
                if status == 401, authorized, allowRefresh, bearerOverride == nil,
                   await AuthService.shared.refreshSession() {
                    return try await performRequest(
                        method, path: path, body: body, queryItems: queryItems,
                        authorized: authorized, deviceIdHeader: deviceIdHeader,
                        treatConflictAsSuccess: treatConflictAsSuccess,
                        allowRefresh: false,
                        rawBody: rawBody,
                        keepsRejection: keepsRejection,
                        contentType: contentType,
                        progress: progress
                    )
                }
                if authorized {
                    // 401 = セッション失効 (リフレッシュ不可) → ログイン導線を出すため isSignedIn も落とす。
                    // 403 = BAN 等でトークンは有効なので従来どおりトークンだけ破棄。
                    if status == 401 {
                        await AuthService.shared.handleSessionExpired()
                    } else {
                        await AuthService.shared.invalidateToken()
                    }
                }
                throw APIClientError.notAuthorized
            case _ where keepsRejection:
                throw APIRejection(status: status, body: bodyString ?? "")
            case 404:
                throw APIClientError.notFound
            case 409:
                // 名前で一意なリソースの冪等作成: サーバは 409 で既存リソースを本文に返すので成功扱い。
                if treatConflictAsSuccess { return data }
                let message = extractErrorMessage(from: data)
                throw APIClientError.conflict(message: message)
            case 429:
                let retryAfter = (response as? HTTPURLResponse)?
                    .value(forHTTPHeaderField: "Retry-After")
                    .flatMap { Int($0) }
                throw APIClientError.rateLimited(retryAfter: retryAfter)
            default:
                throw APIClientError.server(status: status, body: bodyString)
            }
        }

        return data
    }

    private func extractErrorMessage(from data: Data) -> String? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return json["error"] as? String
    }
}

/// 送った割合を流す (`uploadKeepingRejection` の進み具合)。
private final class UploadProgress: NSObject, URLSessionTaskDelegate, Sendable {
    private let report: @Sendable (Double) -> Void

    init(_ report: @escaping @Sendable (Double) -> Void) {
        self.report = report
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didSendBodyData bytesSent: Int64,
                    totalBytesSent: Int64, totalBytesExpectedToSend: Int64) {
        guard totalBytesExpectedToSend > 0 else { return }
        report(Double(totalBytesSent) / Double(totalBytesExpectedToSend))
    }
}
