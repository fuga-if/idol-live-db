import Foundation

/// ノート (ブログ) の読み書き (`imas-live-api/src/routes/notes.ts`)。
/// 書き方の規則・断られたときの言い方はコア (`notes.rs`)。ここは通信だけ。
@MainActor
enum NoteService {
    /// 一覧の 1 行 (公開したノート)。
    struct Item: Decodable, Identifiable, Hashable, Sendable {
        struct Author: Decodable, Hashable, Sendable {
            let name: String
            let handle: String?
        }
        let id: String
        let kind: String
        let title: String
        let preview: String?
        let charCount: Int?
        let showId: String?
        let likeCount: Int?
        let publishedAt: String
        let updatedAt: String?
        let author: Author
        /// 自分のノートだけ (`published` / `hidden`)。
        let status: String?
    }

    /// 1 本 (本文つき)。
    struct Full: Decodable, Sendable {
        let id: String
        let kind: String
        let title: String
        let showId: String?
        let markdown: String
    }

    /// 下書きの一覧の 1 行。
    struct DraftItem: Decodable, Identifiable, Hashable, Sendable {
        let id: String
        let noteId: String?
        let kind: String
        let title: String
        let head: String
        let showId: String?
        let updatedAt: String
    }

    /// 下書き 1 本。
    struct Draft: Decodable, Sendable {
        let id: String
        let noteId: String?
        let kind: String
        let title: String
        let markdown: String
        let showId: String?
    }

    /// 送る中身。
    struct Payload: Sendable, Equatable {
        var kind: String
        var title: String
        var markdown: String
        var showId: String?
        /// 書き直しの元のノート (新しく書くなら nil)。
        var noteId: String?
    }

    /// 断られた (画面に出す 1 行はコアが決めたもの)。
    struct Failure: Error {
        let message: String
    }

    // MARK: - 読む

    static func latest() async throws -> [Item] {
        struct R: Decodable { let notes: [Item] }
        let r: R = try await decode(send("GET", "/notes", query: [URLQueryItem(name: "sort", value: "latest")], authorized: false))
        return r.notes
    }

    static func mine() async throws -> [Item] {
        struct R: Decodable { let notes: [Item] }
        let r: R = try await decode(send("GET", "/me/notes"))
        return r.notes
    }

    static func drafts() async throws -> [DraftItem] {
        struct R: Decodable { let drafts: [DraftItem] }
        let r: R = try await decode(send("GET", "/me/note-drafts"))
        return r.drafts
    }

    static func note(id: String) async throws -> Full {
        struct R: Decodable { let note: Full }
        let r: R = try await decode(send("GET", "/notes/\(id)", authorized: false))
        return r.note
    }

    static func draft(id: String) async throws -> Draft {
        struct R: Decodable { let draft: Draft }
        let r: R = try await decode(send("GET", "/me/note-drafts/\(id)"))
        return r.draft
    }

    // MARK: - 書く

    /// 下書きを残す。`draftId` が nil なら作り、作った id を返す。
    static func saveDraft(_ p: Payload, draftId: String?) async throws -> String {
        struct R: Decodable { let draft: Ref?; let id: String? }
        struct Ref: Decodable { let id: String }
        var body: [String: Any] = ["kind": p.kind, "title": p.title, "markdown": p.markdown]
        if let s = p.showId { body["showId"] = s }
        if let n = p.noteId { body["noteId"] = n }
        let data = try await send(draftId == nil ? "POST" : "PUT",
                                  draftId.map { "/me/note-drafts/\($0)" } ?? "/me/note-drafts", json: body)
        if let draftId { return draftId }
        let r: R = try decode(data)
        guard let id = r.draft?.id ?? r.id else { throw Failure(message: noteRejectionMessage(status: 500, responseJson: "")) }
        return id
    }

    static func deleteDraft(id: String) async {
        _ = try? await send("DELETE", "/me/note-drafts/\(id)")
    }

    /// 公開する (`noteId` があれば書き直し)。公開したノートの id を返す。
    static func publish(_ p: Payload, draftId: String?) async throws -> String {
        struct R: Decodable { let note: Full? }
        var body: [String: Any] = ["kind": p.kind, "title": p.title, "markdown": p.markdown]
        body["showId"] = p.showId ?? NSNull()
        if let draftId { body["draftId"] = draftId }
        let data = try await send(p.noteId == nil ? "POST" : "PUT",
                                  p.noteId.map { "/notes/\($0)" } ?? "/notes", json: body)
        let r: R = try decode(data)
        guard let id = r.note?.id ?? p.noteId else { throw Failure(message: noteRejectionMessage(status: 500, responseJson: "")) }
        return id
    }

    /// 取り下げる (本人)。
    static func withdraw(id: String) async throws {
        _ = try await send("DELETE", "/notes/\(id)")
    }

    // MARK: - 通信

    private static func send(_ method: String, _ path: String, query: [URLQueryItem]? = nil,
                             json: [String: Any]? = nil, authorized: Bool = true) async throws -> Data {
        let body = try json.map { String(decoding: try JSONSerialization.data(withJSONObject: $0), as: UTF8.self) }
        do {
            return try await APIClient.shared.requestKeepingRejection(
                method, path: path, queryItems: query, jsonBody: body, authorized: authorized)
        } catch let r as APIRejection {
            throw Failure(message: noteRejectionMessage(status: UInt16(clamping: r.status), responseJson: r.body))
        } catch APIClientError.notAuthorized {
            throw Failure(message: noteRejectionMessage(status: 401, responseJson: ""))
        } catch let f as Failure {
            throw f
        } catch {
            throw Failure(message: noteRejectionMessage(status: 0, responseJson: ""))
        }
    }

    private static func decode<T: Decodable>(_ data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw Failure(message: noteRejectionMessage(status: 500, responseJson: ""))
        }
    }
}
